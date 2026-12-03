#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq gnused nix
# Bump pkgs/nuvio-desktop/package.nix to the latest NuvioDesktop release.
# Usage: ./update.sh [version]   (defaults to the newest release, prereleases included)
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"
repo="NuvioMedia/NuvioDesktop"

auth=()
[[ -n "${GITHUB_TOKEN:-}" ]] && auth=(-H "Authorization: Bearer $GITHUB_TOKEN")

new="${1:-$(curl -fsSL "${auth[@]}" "https://api.github.com/repos/$repo/releases?per_page=1" | jq -r '.[0].tag_name')}"
old="$(sed -nE 's/^\s*version = "([^"]+)";/\1/p' package.nix)"

if [[ "$new" == "$old" ]]; then
  echo "nuvio-desktop already at $old"
  exit 0
fi

url="https://github.com/$repo/releases/download/$new/Nuvio-Linux-x86_64-$new.deb"
hash="$(nix store prefetch-file --json "$url" | jq -r .hash)"

sed -i -E \
  -e "s|^(\s*version = )\"[^\"]+\";|\1\"$new\";|" \
  -e "s|^(\s*hash = )\"sha256-[^\"]+\";|\1\"$hash\";|" \
  package.nix

echo "nuvio-desktop: $old -> $new ($hash)"
