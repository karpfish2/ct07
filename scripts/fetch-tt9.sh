#!/bin/bash
# Скачать Traditional T9 v60.0 full в apk/TT9.apk.
# v60 — последняя версия с поддержкой Android 6 (API 23); lite-сборка не подходит:
# в прошивке CT07 нет корня ISRG Root X1, и словари не загружаются.
set -euo pipefail
D="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$D/apk/TT9.apk"
URL="https://github.com/sspanak/tt9/releases/download/v60.0/tt9-v60.0-full.apk"
SHA="6daaeb775d234e62de27e34cbb4ec4f9d3df7e470c0fb0ea30ed5eade5e9c53c"

mkdir -p "$D/apk"
if [ -f "$OUT" ]; then
    echo "уже есть: $OUT"
else
    echo "• скачиваю $URL"
    curl -L --fail --progress-bar -o "$OUT" "$URL"
fi

got=$(shasum -a 256 "$OUT" | awk '{print $1}')
if [ "$got" != "$SHA" ]; then
    echo "! SHA-256 не совпал: $got" >&2
    echo "  ожидался: $SHA" >&2
    exit 1
fi
echo "готово: $OUT (SHA-256 совпал)"
