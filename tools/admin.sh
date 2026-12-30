#!/bin/bash
# Opens the page to look after the internet server: tools/admin.sh ubuntu@203.0.113.7
# The page is only reachable from the server itself, so this goes through SSH.
set -euo pipefail
target="${1:?Usage: tools/admin.sh user@computer}"
port=47811
ssh -N -o ExitOnForwardFailure=yes -L "$port:127.0.0.1:$port" "$target" &
tunnel=$!
trap 'kill "$tunnel" 2> /dev/null' EXIT
until nc -z 127.0.0.1 "$port" 2> /dev/null; do
	kill -0 "$tunnel" 2> /dev/null || { echo "No connection to $target."; exit 1; }
	sleep 0.2
done
echo "http://localhost:$port - Ctrl+C to close it"
if command -v open > /dev/null; then open "http://localhost:$port"; else xdg-open "http://localhost:$port"; fi
wait "$tunnel"
