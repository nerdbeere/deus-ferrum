#!/bin/bash
# Installs or updates the internet server on a Linux computer that you reach with SSH:
# tools/deploy_server.sh ubuntu@203.0.113.7 [most rooms at a time]
# Needs sudo and systemd there. Running matches end. Builds with Docker here, or without it
# on the server, which takes some minutes the first time and 1 GB of its disk.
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
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
echo "Building for $platform ..."
if ! docker build --quiet --platform "$platform" --output "$work" . > /dev/null 2>&1; then
	echo "Docker does not work here, so the server builds it itself ..."
	tar -C rust --exclude target -czf "$work/source.tgz" .
	scp -q "$work/source.tgz" "$target:/tmp/deus-ferrum-source.tgz"
	ssh "$target" 'bash -s' <<'REMOTE'
set -euo pipefail
# Everything in one folder that can be deleted at any time.
place="$HOME/.deus-ferrum-build"
export CARGO_HOME="$place/cargo" RUSTUP_HOME="$place/rustup"
mkdir -p "$place"
if ! command -v cc > /dev/null; then
	sudo apt-get update -qq
	sudo DEBIAN_FRONTEND=noninteractive apt-get install -qq -y gcc libc6-dev > /dev/null
fi
if [ ! -x "$CARGO_HOME/bin/cargo" ]; then
	curl -fsSL https://sh.rustup.rs |
		sh -s -- -y -q --no-modify-path --profile minimal --default-toolchain 1.93.0 > /dev/null 2>&1
fi
rm -rf "$place/source"
mkdir "$place/source"
tar -xzf /tmp/deus-ferrum-source.tgz -C "$place/source" 2> /dev/null
rm /tmp/deus-ferrum-source.tgz
cd "$place/source"
# One at a time: small servers have little memory. The lowest priority, for running matches.
CARGO_TARGET_DIR="$place/target" nice -n 19 "$CARGO_HOME/bin/cargo" build \
	--quiet --release --locked --jobs 1 -p hb-server > /dev/null
REMOTE
	scp -q "$target:.deus-ferrum-build/target/release/deus-ferrum-server" "$work/"
fi

cat > "$work/deus-ferrum.service" <<UNIT
[Unit]
Description=Deus Ferrum server
After=network-online.target
Wants=network-online.target

[Service]
ExecStart=/usr/local/bin/deus-ferrum-server --admin 47811${rooms:+ --rooms $rooms}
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

# It may be a short name from the SSH settings.
host="$(ssh -G "$target" | awk '$1 == "hostname" { print $2 }')"
if nc -z -w 5 "$host" 47810; then
	echo "Ready: $host"
else
	echo "The server runs, but port 47810 is not reachable. Open it (TCP) in your hoster's firewall."
	exit 1
fi
