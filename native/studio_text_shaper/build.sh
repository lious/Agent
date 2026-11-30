#!/bin/sh
set -eu
cd "$(dirname "$0")"
make -s all
echo "built $(pwd)/build/libstudio_text_shaper.so"
