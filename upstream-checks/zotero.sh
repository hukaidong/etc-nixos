#!/usr/bin/env bash
#
# Zotero is taken from nixpkgs-unstable because stable's source-built Firefox
# ESR 140, which Zotero runs on, stopped compiling on 26.05; unstable instead
# repackages Mozilla's prebuilt ESR 140, which is end-of-life and so marked
# insecure.  See README for the full story.
#
# Two ways out, each probed against the locked inputs (run `update` first to
# probe the latest upstream):
#
#   * unstable Zotero no longer needs the insecure ESR 140 (Zotero 11 runs on
#     ESR 153): drop the permittedInsecurePackages entry.
#   * stable Zotero is built by Hydra again and is not an older major version
#     than unstable's (Zotero will not open a database upgraded by a newer
#     major version): go back to stable `zotero` and drop the permit.
set -uo pipefail

repo="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
system="x86_64-linux" # Zotero is installed on the NixOS machines only
permit="firefox-esr-140-bin-unwrapped"

echo "## zotero"
echo "   workaround: modules/home/packages/desktop.nix installs unstable.zotero;"
echo "               overlays/default.nix permits insecure $permit in pkgs.unstable"

for tool in nix curl; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "   => inconclusive: $tool is not on PATH"
    exit 2
  fi
done

errf="$(mktemp)"
trap 'rm -f "$errf"' EXIT

# Prints "<version> <out path>" of Zotero from the locked flake input $1, with
# unfree allowed but no insecure package permitted. Forcing the out path is
# what trips nixpkgs' insecure check.
zotero_of() {
  env -u NIXPKGS_ALLOW_INSECURE nix eval --impure --raw --expr "
    let
      flake = builtins.getFlake \"git+file://$repo\";
      pkgs = import flake.inputs.$1 {
        system = \"$system\";
        config.allowUnfree = true;
      };
    in \"\${pkgs.zotero.version} \${pkgs.zotero.outPath}\"
  " 2>"$errf"
}

# Prints the HTTP status of the out path's narinfo on cache.nixos.org: 200
# once Hydra has built it, 404 if it has not (or failed).
cache_status() {
  curl -s -m 30 -o /dev/null -w '%{http_code}' \
    "https://cache.nixos.org/$(basename "$1" | cut -c1-32).narinfo"
}

# --- unstable: does Zotero still need the insecure ESR 140? ------------------
if ! zotero_of nixpkgs-unstable >/dev/null; then
  if grep -q 'marked as insecure' "$errf"; then
    unstable_ok=0
  else
    echo "   => inconclusive: unstable zotero failed to evaluate:"
    grep -m1 'error:' "$errf" | sed 's/^/      /'
    exit 2
  fi
else
  unstable_ok=1
fi
unstable_ver="$(env -u NIXPKGS_ALLOW_INSECURE nix eval --impure --raw --expr "
  (import (builtins.getFlake \"git+file://$repo\").inputs.nixpkgs-unstable {
    system = \"$system\";
  }).zotero.version" 2>/dev/null)"
if [ -z "$unstable_ver" ]; then
  echo "   => inconclusive: could not read unstable zotero's version"
  exit 2
fi
if [ "$unstable_ok" -eq 1 ]; then
  echo "   unstable: zotero $unstable_ver no longer needs the insecure ESR 140"
else
  echo "   unstable: zotero $unstable_ver still runs on insecure Firefox ESR 140"
fi

# --- stable: is Zotero built by Hydra again? ----------------------------------
stable_ok=0
if ! stable="$(zotero_of nixpkgs)"; then
  if grep -q 'marked as insecure' "$errf"; then
    echo "   stable:   zotero now runs on the insecure prebuilt ESR 140 as well;"
    echo "             returning to it gains nothing over unstable"
  else
    echo "   => inconclusive: stable zotero failed to evaluate:"
    grep -m1 'error:' "$errf" | sed 's/^/      /'
    exit 2
  fi
else
  stable_ver="${stable%% *}"
  code="$(cache_status "${stable#* }")"
  case "$code" in
    200)
      if [ "${stable_ver%%.*}" -ge "${unstable_ver%%.*}" ]; then
        stable_ok=1
        echo "   stable:   zotero $stable_ver is built on Hydra again"
      else
        echo "   stable:   zotero $stable_ver builds again, but is an older major"
        echo "             version than $unstable_ver; do not downgrade"
      fi
      ;;
    404)
      echo "   stable:   zotero $stable_ver is not on cache.nixos.org (Hydra failed or"
      echo "             has not built it)"
      ;;
    *)
      echo "   => inconclusive: cache.nixos.org answered HTTP $code"
      exit 2
      ;;
  esac
fi

# --- verdict ------------------------------------------------------------------
if [ "$stable_ok" -eq 1 ]; then
  echo "   => CLEAR: switch modules/home/packages/desktop.nix back to zotero,"
  echo "      drop the $permit permit in overlays/default.nix, and delete"
  echo "      this script."
  exit 1
fi

if [ "$unstable_ok" -eq 1 ] && grep -q "$permit" "$repo/overlays/default.nix"; then
  echo "   => CLEAR (partly): drop the $permit permit in overlays/default.nix;"
  echo "      keep unstable.zotero until stable builds a matching major version."
  exit 1
fi

echo "   => still needed."
exit 0
