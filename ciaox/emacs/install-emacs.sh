#!/usr/bin/env bash

set -euo pipefail

EMACS_DIR="$HOME/.emacs/emacs"

if [[ ! -d "$EMACS_DIR" ]]; then
    echo "Error: $EMACS_DIR does not exist."
    exit 1
fi

cd "$EMACS_DIR"

echo "==> Cleaning previous build..."
make distclean >/dev/null 2>&1 || true

echo "==> Running autogen..."
./autogen.sh

CONFIGURE_ARGS=(
    --with-cairo
    --with-harfbuzz
    --with-pgtk
    --with-libsystemd
    --with-modules
    --with-json
    --with-tree-sitter
    --with-mps
    --with-native-compilation
)

echo "==> Configuring..."
#CC=gcc-14 \
#CFLAGS="-ggdb3 -O0" \
#CXXFLAGS="-ggdb3 -O0" \
#LDFLAGS="-ggdb3" \
./configure "${CONFIGURE_ARGS[@]}" "$@"

echo "==> Building..."
make -j"$(nproc)"

echo "==> Installing..."
sudo make install

echo
echo "Build completed successfully."
