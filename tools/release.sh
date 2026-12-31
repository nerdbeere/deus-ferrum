#!/bin/bash
# Publishes a new version: tools/release.sh 0.2.0
# Runs all tests here. GitHub then only builds it, and all installed games and the
# internet server update themselves.
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:-}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Usage: tools/release.sh 0.2.0"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "There are changes that are not committed."; exit 1; }
[ "$(git branch --show-current)" = main ] || { echo "Releases are made from main."; exit 1; }
git fetch --quiet --tags origin
[ -z "$(git tag --list "v$version")" ] || { echo "Version $version already exists."; exit 1; }
git merge-base --is-ancestor origin/main HEAD || { echo "Pull first."; exit 1; }

python3 tools/changelog.py check
python3 tools/translations.py

echo "Testing ..."
(cd rust && cargo fmt --check && cargo clippy --quiet --locked --all-targets -- --deny warnings && cargo test --quiet --locked)

echo "Preparing the website ..."
python3 tools/media.py
python3 tools/website.py build/site

python3 tools/version.py "$version"
python3 tools/changelog.py release "$version"
(cd rust && cargo update --workspace --offline --quiet)
git commit --quiet --message "Version $version" -- project.godot rust/Cargo.toml rust/Cargo.lock CHANGELOG.md CHANGELOG.de.md
git tag --annotate "v$version" --message "Version $version"
git push --atomic origin main "v$version"
tools/website.sh
echo "Building: https://github.com/nerdbeere/deus-ferrum/actions"
