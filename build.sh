#!/bin/sh
set -eu
cd "$(dirname "$0")"
root="$PWD/Engine"
if [ ! -x "$root/.venv/bin/freefall" ]; then
  (cd "$root"; uv venv --python 3.13 .venv && uv pip install -e '.[local-stt]')
fi
mkdir -p .build/Plane.iconset
swift PlaneIcon.swift .build/Plane.iconset
iconutil -c icns .build/Plane.iconset -o Engine/app/Resources/AppIcon.icns
(cd Engine && FREEFALL_SIGNING=stable app/scripts/bundle.sh)
python3 - "$root" <<'PY'
import sys,json
from pathlib import Path
root=Path(sys.argv[1])
profile=Path.home()/'Library/Application Support/Friday'
profile.mkdir(parents=True,exist_ok=True)
(profile/'brain.json').write_text(json.dumps(dict(root=str(root),python=str(root/'.venv/bin/python'))))
PY
install_bundle() {
  dest="$1"
  stage=$(mktemp -d "$(dirname "$dest")/.friday.XXXXXX")
  ditto Engine/app/build/Friday.app "$stage/Friday.app"
  codesign --verify --strict "$stage/Friday.app"
  if [ -d "$dest" ]; then
    mkdir -p .build
    mv "$dest" ".build/Friday-$(basename "$(dirname "$dest")")-$(date +%s)-$$.app"
  fi
  mv "$stage/Friday.app" "$dest"
  rmdir "$stage"
}
install_bundle "$PWD/Friday.app"
if [ "${1:-}" = --install ]; then
  mkdir -p "$HOME/Applications"
  install_bundle "$HOME/Applications/Friday.app"
fi
