#!/usr/bin/env bash
# Rejoue l'audit des patches fpp-vpp contre une branche VPP cible.
# Usage : ./audit.sh <chemin vers fpp-vpp/vpp-patches> <chemin vers un clone VPP sur la cible>
# Le clone VPP doit contenir l'historique depuis fin 2023, par exemple :
#   git clone --shallow-since=2023-12-01 --single-branch --branch stable/2610 https://github.com/FDio/vpp.git
set -euo pipefail
PATCHES=$(realpath "$1")
VPP=$(realpath "$2")
HERE=$(dirname "$(realpath "$0")")
cd "$VPP"
echo "Cible : $(git describe --tags) ($(git log -1 --format=%h))"
for p in "$PATCHES"/*.patch; do
  b=$(basename "$p" .patch)
  subj=$(grep -m1 '^Subject:' "$p" | sed 's/^Subject: //; s/^\[PATCH[^]]*\] //')
  git apply --check "$p" 2>/dev/null && fw=OK || fw=NO
  git apply --check -R "$p" 2>/dev/null && rv=OK || rv=NO
  key=$(echo "$subj" | sed 's/^\[CENNSO-[0-9]*\] //; s/^fix: //; s/^Revert "//; s/"$//' | cut -c1-45)
  up=$(git log --format='%h %ad %s' --date=short -F -i --grep="$key" | head -2 | tr '\n' ';')
  echo "$b | apply=$fw reverse=$rv | amont: $up"
done
echo
python3 "$HERE/presence.py" "$VPP" "$PATCHES"/*.patch
