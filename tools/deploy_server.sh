#!/bin/bash
# Sets up the internet server on a Linux computer that you reach with SSH:
# tools/deploy_server.sh ubuntu@203.0.113.7 [most rooms at a time]
# Needs sudo, systemd and Python there. Once is enough: from then on, the server installs
# every release by itself. Again only after changes to this file or to server_update.py.
set -euo pipefail
cd "$(dirname "$0")"
target="${1:?Usage: tools/deploy_server.sh user@computer [rooms]}"
rooms="${2:-}"
[[ "$rooms" =~ ^[0-9]*$ ]] || { echo "The number of rooms has to be a number."; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

# One for each version, so that an old one can finish its matches next to the new one.
cat > "$work/deus-ferrum@.service" <<UNIT
[Unit]
Description=Deus Ferrum server %i
After=network-online.target
Wants=network-online.target

[Service]
ExecStart=/usr/local/lib/deus-ferrum/%i --admin 47811 --handover /run/deus-ferrum${rooms:+ --rooms $rooms}
# An old version ends by itself after its last match.
Restart=on-failure
RestartSec=2
# It needs nothing but the network, and the folder where versions meet. All have the same
# user, because the folder belongs to it.
DynamicUser=yes
User=deus-ferrum
RuntimeDirectory=deus-ferrum
RuntimeDirectoryMode=0700
RuntimeDirectoryPreserve=yes
# For the performance data that players share, see docs/server.md.
StateDirectory=deus-ferrum
StateDirectoryMode=0700
ProtectSystem=strict
ProtectHome=yes
PrivateDevices=yes
NoNewPrivileges=yes
CapabilityBoundingSet=
MemoryMax=85%

[Install]
WantedBy=multi-user.target
UNIT

cat > "$work/deus-ferrum-update.service" <<UNIT
[Unit]
Description=Install the newest version of the Deus Ferrum server
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/bin/python3 /usr/local/lib/deus-ferrum/update.py
TimeoutStartSec=300
UNIT

cat > "$work/deus-ferrum-update.timer" <<UNIT
[Unit]
Description=Look for a new version of the Deus Ferrum server

[Timer]
OnBootSec=30
OnUnitInactiveSec=60
AccuracySec=5

[Install]
WantedBy=timers.target
UNIT
cp server_update.py "$work/update.py"

echo "Installing ..."
tar -C "$work" -cf - . | ssh "$target" 'rm -rf /tmp/deus-ferrum && mkdir /tmp/deus-ferrum && tar -C /tmp/deus-ferrum -xf -'
ssh "$target" 'bash -s' <<'REMOTE'
set -euo pipefail
cd /tmp/deus-ferrum
sudo install -d /usr/local/lib/deus-ferrum
sudo install -m 644 update.py /usr/local/lib/deus-ferrum/
sudo install -m 644 ./*.service ./*.timer /etc/systemd/system/
cd / && rm -r /tmp/deus-ferrum
# Copes better with lost packets than the usual way. The system also waits only 50 ms and not
# 200 ms before it sends a lost packet again. Linux before 6.11 does not know that setting.
if sudo modprobe tcp_bbr 2> /dev/null; then
	echo tcp_bbr | sudo tee /etc/modules-load.d/deus-ferrum.conf > /dev/null
	printf 'net.core.default_qdisc=fq\nnet.ipv4.tcp_congestion_control=bbr\n' \
		| sudo tee /etc/sysctl.d/90-deus-ferrum.conf > /dev/null
	if sysctl net.ipv4.tcp_rto_min_us > /dev/null 2>&1; then
		echo 'net.ipv4.tcp_rto_min_us=50000' | sudo tee -a /etc/sysctl.d/90-deus-ferrum.conf > /dev/null
	fi
	sudo sysctl -q -p /etc/sysctl.d/90-deus-ferrum.conf
fi
# The images of some hosters block everything but SSH, on top of the hoster's own firewall.
if command -v ufw > /dev/null && sudo ufw status | grep -q "Status: active"; then
	sudo ufw allow 47810/tcp > /dev/null
elif sudo iptables -S INPUT 2> /dev/null | grep -qE 'REJECT|DROP'; then
	rule=(INPUT -p tcp --dport 47810 -j ACCEPT)
	sudo iptables -C "${rule[@]}" 2> /dev/null || sudo iptables -I "${rule[@]}"
	if command -v netfilter-persistent > /dev/null; then
		sudo netfilter-persistent save > /dev/null 2>&1
	fi
fi
sudo systemctl daemon-reload
sudo systemctl enable --quiet --now deus-ferrum-update.timer
sudo systemctl start deus-ferrum-update.service
sudo journalctl --no-pager --output cat -n 5 -u deus-ferrum-update.service
systemctl --no-pager list-units 'deus-ferrum*'
REMOTE

# It may be a short name from the SSH settings.
host="$(ssh -G "$target" | awk '$1 == "hostname" { print $2 }')"
if nc -z -w 5 "$host" 47810; then
	echo "Ready: $host"
else
	echo "The server runs, but port 47810 is not reachable. Open it (TCP) in your hoster's firewall."
	exit 1
fi
