#!/bin/bash
# Publishes the website at https://deusferrum.dev/ if it changed.
# It lives on the branch gh-pages; this does not touch the working tree.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
git fetch --quiet origin
python3 tools/media.py
python3 tools/website.py "$work/site" --published

parent="$(git rev-parse --quiet --verify origin/gh-pages || true)"
export GIT_INDEX_FILE="$work/index"
git --work-tree="$work/site" add --all --force .
tree="$(git write-tree)"
if [ -n "$parent" ] && [ "$tree" = "$(git rev-parse "$parent^{tree}")" ]; then
	echo "The website is up to date."
	exit
fi
commit="$(git commit-tree "$tree" ${parent:+-p "$parent"} -m "Website from $(git rev-parse --short HEAD)")"
git push --quiet origin "$commit:refs/heads/gh-pages"
echo "Published: https://deusferrum.dev/"
