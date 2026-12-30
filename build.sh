#!/bin/bash
# Compila "build/Battery Rings.app" (app + widgets) con el equipo de Config/Local.xcconfig
set -euo pipefail
cd "$(dirname "$0")"

if [ ! -f Config/Local.xcconfig ]; then
  echo "Missing Config/Local.xcconfig: copy Config/Local.xcconfig.example and set your DEVELOPMENT_TEAM." >&2
  exit 1
fi

# Si sigue abierta, `open` no arrancaría la versión nueva
pkill -x "Battery Rings" || true

# Número de compilación nuevo cada vez: con el mismo, macOS no recarga la galería de widgets ni el icono
xcodebuild -project BatteryRings.xcodeproj -target BatteryRings -configuration Release \
  CONFIGURATION_BUILD_DIR="$PWD/build" CURRENT_PROJECT_VERSION="$(date +%y%m%d.%H%M)" -quiet

# macOS deja viva la extensión anterior y los widgets seguirían con el código viejo
pkill -x BatteryRingsWidgets || true

echo "build/Battery Rings.app"
