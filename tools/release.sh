#!/bin/bash
# Publishes a new version: tools/release.sh 0.2.0
# GitHub then builds and tests it, and all installed games update themselves.
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:-}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Usage: tools/release.sh 0.2.0"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "There are changes that are not committed."; exit 1; }
[ "$(git branch --show-current)" = main ] || { echo "Releases are made from main."; exit 1; }
git fetch --quiet --tags origin
[ -z "$(git tag --list "v$version")" ] || { echo "Version $version already exists."; exit 1; }
git merge-base --is-ancestor origin/main HEAD || { echo "Pull first."; exit 1; }

if [ "$(python3 tools/version.py)" != "$version" ]; then
	python3 tools/version.py "$version"
	(cd rust && cargo update --workspace --offline --quiet)
	git commit --quiet --message "Version $version" -- project.godot rust/Cargo.toml rust/Cargo.lock
fi
git tag --annotate "v$version" --message "Version $version"
git push --atomic origin main "v$version"
echo "Building: https://github.com/nerdbeere/deus-ferrum/actions"
