#!/usr/bin/env bash
# Post-process the built GoOffice meta .deb (Package: gooffice1.0) to add
# Recommends: libobasis1.0-ooofonts (...).
#
# EPM 3.7's deb backend (deb.c) only writes Depends/Conflicts/Replaces/Provides
# and has no directive for Debian Recommends, so this header is injected after
# packaging via dpkg-deb -R / -b.
#
# Usage: scripts/deb-set-recommends.sh <deb-dir> [meta-package-name]
set -euo pipefail

DEB_DIR="${1:?usage: $0 <deb-dir> [meta-package-name]}"
META_PKG="${2:-gooffice1.0}"
REC_PKG="libobasis1.0-ooofonts"

shopt -s nullglob
meta_deb=""
for f in "$DEB_DIR"/*.deb; do
  pkg="$(dpkg-deb -f "$f" Package)"
  if [ "$pkg" = "$META_PKG" ]; then
    if [ -n "$meta_deb" ]; then
      echo "ERROR: multiple .deb files with Package=$META_PKG in $DEB_DIR" >&2
      exit 1
    fi
    meta_deb="$f"
  fi
done

if [ -z "$meta_deb" ]; then
  echo "ERROR: no .deb with Package=$META_PKG found in $DEB_DIR" >&2
  exit 1
fi

full_ver="$(dpkg-deb -f "$meta_deb" Version)"
upstream_ver="${full_ver%%-*}"
rec_val="${REC_PKG} (>= ${upstream_ver}), ${REC_PKG} (<= ${full_ver})"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

echo "Post-processing $meta_deb (Version=$full_ver)"
dpkg-deb -R "$meta_deb" "$work/pkg"

control="$work/pkg/DEBIAN/control"
if [ ! -f "$control" ]; then
  echo "ERROR: $control missing after dpkg-deb -R" >&2
  exit 1
fi

awk -v rec="$rec_val" '
  BEGIN { done = 0 }
  /^Recommends:/ {
    print "Recommends: " rec
    done = 1
    next
  }
  /^Description:/ && !done {
    print "Recommends: " rec
    done = 1
  }
  { print }
  END {
    if (!done) {
      print "Recommends: " rec
    }
  }
' "$control" > "$work/control.new"
mv "$work/control.new" "$control"

dpkg-deb -b --root-owner-group "$work/pkg" "$work/repacked.deb"
mv -f "$work/repacked.deb" "$meta_deb"

echo "=== Updated control fields ($meta_deb) ==="
dpkg-deb -f "$meta_deb" Package Version Depends Recommends

deps="$(dpkg-deb -f "$meta_deb" Depends)"
recs="$(dpkg-deb -f "$meta_deb" Recommends)"
if [[ "$deps" != *"libobasis1.0-vi"* ]]; then
  echo "ERROR: Depends is missing libobasis1.0-vi: $deps" >&2
  exit 1
fi
if [[ "$recs" != *"${REC_PKG}"* ]]; then
  echo "ERROR: Recommends is missing ${REC_PKG}: $recs" >&2
  exit 1
fi
echo "OK: Depends and Recommends verified on $meta_deb"
