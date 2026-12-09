#!/usr/bin/env bash
set -euo pipefail

FLUTTER_DIR="${HOME}/flutter"
if [ ! -d "${FLUTTER_DIR}" ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 -b stable "${FLUTTER_DIR}"
fi

git config --global --add safe.directory "${FLUTTER_DIR}" || true
export PATH="${FLUTTER_DIR}/bin:${PATH}"
export FLUTTER_ROOT="${FLUTTER_DIR}"

flutter --suppress-analytics config --enable-web --no-analytics

cd frontend/pinot_app
flutter --suppress-analytics pub get

if [ -n "${PINOT_API_BASE_URL:-}" ]; then
  flutter --suppress-analytics build web --release --dart-define="PINOT_API_BASE_URL=${PINOT_API_BASE_URL}"
else
  flutter --suppress-analytics build web --release
fi
