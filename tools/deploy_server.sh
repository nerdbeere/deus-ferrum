#!/bin/bash
# Installs or updates the internet server on a Linux computer that you reach with SSH:
# tools/deploy_server.sh ubuntu@203.0.113.7 [most rooms at a time]
# Needs Docker here to build it, and sudo and systemd there. Running matches end.
set -euo pipefail
cd "$(dirname "$0")/.."
target="${1:?Usage: tools/deploy_server.sh user@computer [rooms]}"
rooms="${2:-}"
[[ "$rooms" =~ ^[0-9]*$ ]] || { echo "The number of rooms has to be a number."; exit 1; }

case "$(ssh "$target" uname -m)" in
	aarch64) platform=linux/arm64 ;;
	x86_64) platform=linux/amd64 ;;
	*) echo "Only for ARM and x86 with 64 bits."; exit 1 ;;
esac
echo "Building for $platform ..."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
docker build --quiet --platform "$platform" --output "$work" . > /dev/null

cat > "$work/deus-ferrum.service" <<UNIT
[Unit]
Description=Deus Ferrum server
After=network-online.target
Wants=network-online.target

[Service]
ExecStart=/usr/local/bin/deus-ferrum-server${rooms:+ --rooms $rooms}
Restart=always
RestartSec=2
# It needs nothing but the network.
DynamicUser=yes
ProtectSystem=strict
ProtectHome=yes
PrivateDevices=yes
NoNewPrivileges=yes
CapabilityBoundingSet=
MemoryMax=85%

[Install]
WantedBy=multi-user.target
UNIT

echo "Installing ..."
scp -q "$work/deus-ferrum-server" "$work/deus-ferrum.service" "$target:/tmp/"
ssh "$target" 'bash -s' <<'REMOTE'
set -euo pipefail
sudo install -m 755 /tmp/deus-ferrum-server /usr/local/bin/deus-ferrum-server
sudo install -m 644 /tmp/deus-ferrum.service /etc/systemd/system/deus-ferrum.service
rm /tmp/deus-ferrum-server /tmp/deus-ferrum.service
# Copes better with lost packets than the usual way.
if sudo modprobe tcp_bbr 2> /dev/null; then
	echo tcp_bbr | sudo tee /etc/modules-load.d/deus-ferrum.conf > /dev/null
	printf 'net.core.default_qdisc=fq\nnet.ipv4.tcp_congestion_control=bbr\n' \
		| sudo tee /etc/sysctl.d/90-deus-ferrum.conf > /dev/null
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
sudo systemctl enable --quiet deus-ferrum
sudo systemctl restart deus-ferrum
sleep 1
systemctl --no-pager --lines 3 status deus-ferrum
REMOTE

host="${target#*@}"
if nc -z -w 5 "$host" 47810; then
	echo "Ready: $host"
else
	echo "The server runs, but port 47810 is not reachable. Open it (TCP) in your hoster's firewall."
	exit 1
fi
