#!/usr/bin/env bash
# Check the exact unstable package the NixOS profile would install. A cached
# output covers the whole build, including devenv's fork of nix-fetchers.
set -uo pipefail

profile="profiles/nixos/packages/development.nix"
echo "## devenv"
echo "   $profile uses stable devenv while unstable's Nix fork fails with libgit2 2.0."

repo="$(git rev-parse --show-toplevel)" || exit 2
if ! package="$(nix eval --no-write-lock-file --raw \
  "$repo#nixosConfigurations.Kaidong-Main-Desktop.pkgs.unstable.devenv" \
  --apply 'p: p.version + " " + p.outPath')"; then
  echo "   => inconclusive: could not evaluate the locked unstable devenv."
  exit 2
fi

version="${package%% *}"
path="${package##*/}"
echo "   Checking unstable devenv $version on x86_64-linux."
if ! code="$(curl -sS --max-time 30 -o /dev/null -w '%{http_code}' \
  "https://cache.nixos.org/${path%%-*}.narinfo")"; then
  echo "   => inconclusive: could not reach cache.nixos.org."
  exit 2
fi

case "$code" in
  200)
    echo "   => CLEAR: unstable devenv is cached. Restore unstable.devenv in"
    echo "      $profile and remove this check and its README entry."
    exit 1
    ;;
  404)
    echo "   => still needed: no cached build yet. Keep stable devenv."
    exit 0
    ;;
  *)
    echo "   => inconclusive: cache.nixos.org answered HTTP $code."
    exit 2
    ;;
esac
