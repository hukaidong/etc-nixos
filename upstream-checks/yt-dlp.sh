#!/usr/bin/env bash
#
# mpv is installed without yt-dlp because yt-dlp runs YouTube's JavaScript
# challenges with deno, and the deno 2.9.8 backport (rusty-v8 150.4.0) fails
# `gn gen` on 26.05, leaving deno, yt-dlp and mpv uncached.  The backport was
# reverted on release-26.05 (a2f6dfcf86).  See README for the full story.
#
# The probe asks whether stable's stock mpv, yt-dlp included, is on
# cache.nixos.org for the locked nixpkgs (run `update` first to probe the
# latest upstream).  It is, once Hydra has built deno and yt-dlp again.
set -uo pipefail

repo="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
system="x86_64-linux" # mpv is installed on the NixOS machines only

echo "## yt-dlp"
echo "   workaround: profiles/nixos/packages/desktop.nix installs mpv with"
echo "               youtubeSupport = false, so without yt-dlp (and deno)"

for tool in nix curl; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "   => inconclusive: $tool is not on PATH"
    exit 2
  fi
done

errf="$(mktemp)"
trap 'rm -f "$errf"' EXIT

# "<yt-dlp version> <deno version> <stock mpv out path>" from the locked nixpkgs.
if ! probe="$(nix eval --impure --raw --expr "
  let
    flake = builtins.getFlake \"git+file://$repo\";
    pkgs = import flake.inputs.nixpkgs { system = \"$system\"; };
  in \"\${pkgs.yt-dlp.version} \${pkgs.deno.version} \${pkgs.mpv.outPath}\"
" 2>"$errf")"; then
  echo "   => inconclusive: stable mpv failed to evaluate:"
  grep -m1 'error:' "$errf" | sed 's/^/      /'
  exit 2
fi
read -r ytdlp_ver deno_ver mpv_out <<<"$probe"

code="$(curl -s -m 30 -o /dev/null -w '%{http_code}' \
  "https://cache.nixos.org/$(basename "$mpv_out" | cut -c1-32).narinfo")"

case "$code" in
  200)
    echo "   stable:   mpv with yt-dlp $ytdlp_ver (deno $deno_ver) is on cache.nixos.org"
    echo "   => CLEAR: install plain mpv again in profiles/nixos/packages/desktop.nix"
    echo "      and delete this script."
    exit 1
    ;;
  404)
    echo "   stable:   mpv with yt-dlp $ytdlp_ver (deno $deno_ver) is not on"
    echo "             cache.nixos.org (Hydra failed or has not built it)"
    echo "   => still needed."
    exit 0
    ;;
  *)
    echo "   => inconclusive: cache.nixos.org answered HTTP $code"
    exit 2
    ;;
esac
