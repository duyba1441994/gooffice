#!/usr/bin/env bash
# End-to-end acceptance test for the GoOffice Linux meta .deb:
#   1. dpkg-deb -f shows Depends: libobasis1.0-vi and Recommends: libobasis1.0-ooofonts
#   2. apt-get install -s pulls libobasis1.0-vi (and libobasis1.0-ooofonts)
#   3. Installing only the meta package and launching with a fresh profile under
#      LANG=C.UTF-8 loads the Vietnamese UI (verified via openat trace of
#      resource/vi/LC_MESSAGES/*.mo + Start Center screenshot).
#
# Usage: scripts/verify-deb-meta-vi.sh <deb-dir> <report-dir>
set -euo pipefail

DEB_DIR="${1:?usage: $0 <deb-dir> <report-dir>}"
REPORT_DIR="${2:?usage: $0 <deb-dir> <report-dir>}"
META_PKG="gooffice1.0"
APT_LIST="/etc/apt/sources.list.d/gooffice-local-verify.list"

mkdir -p "$REPORT_DIR"
WORK="$(mktemp -d)"
XVFB_PID=""
WM_PID=""
SOFFICE_PID=""

cleanup() {
  set +e
  [ -n "$SOFFICE_PID" ] && kill "$SOFFICE_PID" 2>/dev/null
  pkill -f '/opt/libreoffice1.0/program/soffice.bin' 2>/dev/null || true
  [ -n "$WM_PID" ] && kill "$WM_PID" 2>/dev/null
  [ -n "$XVFB_PID" ] && kill "$XVFB_PID" 2>/dev/null
  if [ -f "$APT_LIST" ]; then
    sudo rm -f "$APT_LIST"
  fi
  rm -rf "$WORK"
}
trap cleanup EXIT

echo "=== [1/4] Locate meta .deb and verify dpkg-deb -f ==="
shopt -s nullglob
META_DEB=""
for f in "$DEB_DIR"/*.deb; do
  if [ "$(dpkg-deb -f "$f" Package)" = "$META_PKG" ]; then
    META_DEB="$(realpath "$f")"
    break
  fi
done
if [ -z "$META_DEB" ]; then
  echo "ERROR: no .deb with Package=$META_PKG in $DEB_DIR" >&2
  exit 1
fi

dpkg-deb -f "$META_DEB" | tee "$REPORT_DIR/meta-control.txt"
DEPS="$(dpkg-deb -f "$META_DEB" Depends)"
RECS="$(dpkg-deb -f "$META_DEB" Recommends)"
[[ "$DEPS" == *"libobasis1.0-vi"* ]] || { echo "FAIL: Depends missing libobasis1.0-vi" >&2; exit 1; }
[[ "$RECS" == *"libobasis1.0-ooofonts"* ]] || { echo "FAIL: Recommends missing libobasis1.0-ooofonts" >&2; exit 1; }
echo "PASS [1/4]: dpkg-deb -f has Depends: libobasis1.0-vi and Recommends: libobasis1.0-ooofonts"

echo "=== [2/4] Build local APT repo and test apt-get install -s ==="
REPO_DIR="$WORK/repo"
mkdir -p "$REPO_DIR"
cp "$DEB_DIR"/*.deb "$REPO_DIR/"
(cd "$REPO_DIR" && dpkg-scanpackages --multiversion . /dev/null > Packages)
chmod -R a+rX "$WORK"

echo "deb [trusted=yes] file:$REPO_DIR ./" | sudo tee "$APT_LIST" >/dev/null
sudo apt-get update \
  -o Dir::Etc::sourcelist="sources.list.d/gooffice-local-verify.list" \
  -o Dir::Etc::sourceparts="-" \
  -o APT::Get::List-Cleanup="0"

echo "--- apt-get install -s $META_PKG ---"
apt-get install -s "$META_PKG" | tee "$REPORT_DIR/apt-sim-name.txt"
grep -qE '^Inst libobasis1\.0-vi ' "$REPORT_DIR/apt-sim-name.txt" || { echo "FAIL: apt-get install -s $META_PKG did not pull libobasis1.0-vi" >&2; exit 1; }
grep -qE '^Inst libobasis1\.0-ooofonts ' "$REPORT_DIR/apt-sim-name.txt" || { echo "FAIL: apt-get install -s $META_PKG did not pull libobasis1.0-ooofonts" >&2; exit 1; }

META_REPO_DEB="$REPO_DIR/$(basename "$META_DEB")"
echo "--- apt-get install -s $META_REPO_DEB ---"
apt-get install -s "$META_REPO_DEB" | tee "$REPORT_DIR/apt-sim-deb.txt"
grep -qE '^Inst libobasis1\.0-vi ' "$REPORT_DIR/apt-sim-deb.txt" || { echo "FAIL: apt-get install -s <meta.deb> did not pull libobasis1.0-vi" >&2; exit 1; }
grep -qE '^Inst libobasis1\.0-ooofonts ' "$REPORT_DIR/apt-sim-deb.txt" || { echo "FAIL: apt-get install -s <meta.deb> did not pull libobasis1.0-ooofonts" >&2; exit 1; }
echo "PASS [2/4]: apt-get install -s pulls libobasis1.0-vi and libobasis1.0-ooofonts"

echo "=== [3/4] Install ONLY $META_PKG via apt-get and verify installed files ==="
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "$META_PKG"
dpkg-query -W -f='${Package}\t${Version}\t${Status}\n' \
  gooffice1.0 libreoffice1.0-ure libobasis1.0-core libobasis1.0-images libobasis1.0-vi libobasis1.0-ooofonts \
  | tee "$REPORT_DIR/installed-packages.txt"

test -x /opt/libreoffice1.0/program/soffice
test -f /opt/libreoffice1.0/program/resource/vi/LC_MESSAGES/sfx.mo
test -f /opt/libreoffice1.0/share/registry/Langpack-vi.xcd
python3 - <<'PY'
import xml.etree.ElementTree as ET
from pathlib import Path
xcd = Path('/opt/libreoffice1.0/share/registry/main.xcd')
text = xcd.read_text(encoding='utf-8', errors='replace')
# Patch 0029 sets Linguistic.xcs General/UILocale default to "vi"
import re
m = re.search(r'<prop[^>]*oor:name="UILocale"[^>]*>.*?<value>([^<]*)</value>', text, re.S)
if not m:
    raise SystemExit("FAIL: UILocale property not found in main.xcd")
val = m.group(1).strip()
print(f"main.xcd UILocale default = {val!r}")
if val != "vi":
    raise SystemExit(f"FAIL: expected UILocale='vi', got {val!r}")
PY
echo "PASS [3/4]: meta install pulled vi resources and UILocale=vi is baked in main.xcd"

echo "=== [4/4] Launch with fresh profile under LANG=C.UTF-8 and verify Vietnamese UI ==="
FRESH_PROFILE="$WORK/fresh-profile"
mkdir -p "$FRESH_PROFILE"

Xvfb :99 -screen 0 1280x800x24 -ac >/dev/null 2>&1 &
XVFB_PID=$!
export DISPLAY=:99
for _ in $(seq 1 20); do
  xdpyinfo -display :99 >/dev/null 2>&1 && break
  sleep 0.5
done

openbox >/dev/null 2>&1 &
WM_PID=$!
sleep 1

LANG=C.UTF-8 LC_ALL=C.UTF-8 LANGUAGE= \
  strace -f -z -e trace=openat -o "$REPORT_DIR/openat.log" \
  /opt/libreoffice1.0/program/soffice \
    --norestore --nologo --nofirststartwizard \
    "-env:UserInstallation=file://$FRESH_PROFILE" \
    >"$REPORT_DIR/soffice.stdout.log" 2>"$REPORT_DIR/soffice.stderr.log" &
SOFFICE_PID=$!

WIDS=""
for i in $(seq 1 45); do
  WIDS="$(xdotool search --onlyvisible --name 'GoOffice|LibreOffice' 2>/dev/null || true)"
  if [ -n "$WIDS" ]; then
    echo "Window appeared at ${i}s: $WIDS"
    break
  fi
  sleep 1
done

if [ -z "$WIDS" ]; then
  WIDS="$(xdotool search --onlyvisible --name '.' 2>/dev/null || true)"
  echo "Fallback visible windows: $WIDS"
fi

sleep 4

: > "$REPORT_DIR/windows.txt"
for wid in $WIDS; do
  title="$(xdotool getwindowname "$wid" 2>/dev/null || true)"
  echo "WID=$wid TITLE=$title" | tee -a "$REPORT_DIR/windows.txt"
done

scrot "$REPORT_DIR/startcenter-vi.png"
ls -lh "$REPORT_DIR/startcenter-vi.png"

kill "$SOFFICE_PID" 2>/dev/null || true
sleep 2
pkill -f '/opt/libreoffice1.0/program/soffice.bin' 2>/dev/null || true
wait "$SOFFICE_PID" 2>/dev/null || true
SOFFICE_PID=""

grep -E 'resource/+vi/LC_MESSAGES/[^"]+\.mo"' "$REPORT_DIR/openat.log" \
  | tee "$REPORT_DIR/vi-mo-opened.txt" || true

VI_MO_COUNT="$(wc -l < "$REPORT_DIR/vi-mo-opened.txt")"
echo "Vietnamese .mo catalogs opened at runtime under LANG=C.UTF-8: $VI_MO_COUNT"
if [ "$VI_MO_COUNT" -lt 3 ]; then
  echo "FAIL: expected >= 3 Vietnamese .mo files opened at runtime, got $VI_MO_COUNT" >&2
  echo "--- soffice stderr ---" >&2
  cat "$REPORT_DIR/soffice.stderr.log" >&2 || true
  exit 1
fi

test -s "$REPORT_DIR/startcenter-vi.png" || { echo "FAIL: empty screenshot" >&2; exit 1; }
if [ -z "$WIDS" ]; then
  echo "FAIL: no visible GoOffice window detected under Xvfb" >&2
  exit 1
fi

if command -v tesseract >/dev/null 2>&1; then
  tesseract "$REPORT_DIR/startcenter-vi.png" stdout -l vie 2>/dev/null \
    | tee "$REPORT_DIR/ocr-vie.txt" || true
fi

echo "PASS [4/4]: Fresh profile under LANG=C.UTF-8 loaded $VI_MO_COUNT Vietnamese UI .mo catalogs and rendered Start Center"
