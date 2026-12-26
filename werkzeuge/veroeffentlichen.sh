#!/bin/bash
# Ersatzweg ohne GitHub Actions: legt den geprueften Build aus bau/web auf den Branch gh-pages.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 werkzeuge/sperre.py
stand=$(git rev-parse --short HEAD)
index=$(mktemp -u)
export GIT_INDEX_FILE="$index"
git --work-tree=bau/web add -A -f .
baum=$(git write-tree)
rm -f "$index"
unset GIT_INDEX_FILE
eltern=$(git rev-parse -q --verify refs/heads/gh-pages || true)
neu=$(git commit-tree "$baum" ${eltern:+-p "$eltern"} -m "Build aus $stand")
git update-ref refs/heads/gh-pages "$neu"
git push origin gh-pages
