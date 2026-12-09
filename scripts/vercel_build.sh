#!/usr/bin/env bash
set -euo pipefail

FLUTTER_DIR="${HOME}/flutter"
if [ ! -d "${FLUTTER_DIR}" ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 -b stable "${FLUTTER_DIR}"
fi

export PATH="${FLUTTER_DIR}/bin:${PATH}"
flutter config --enable-web --no-analytics

cd frontend/pinot_app
flutter pub get

if [ -n "${PINOT_API_BASE_URL:-}" ]; then
  flutter build web --release --dart-define="PINOT_API_BASE_URL=${PINOT_API_BASE_URL}"
else
  flutter build web --release
fi
