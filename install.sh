#!/usr/bin/env bash
set -euo pipefail

# Easy build and install script for NAM 1.15 on Ubuntu/Debian (Tcl/Tk 8.6).
# Installs to /usr/local/bin/nam by default so it does not overwrite /usr/bin/nam.

PREFIX="/usr/local"
BUILD_ONLY=0
INSTALL_DEPS=1

usage() {
    cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Build and install NAM 1.15 with Tcl/Tk 8.6 compatibility fixes.

Options:
  --prefix=PATH   Installation prefix (default: /usr/local)
  --build-only    Compile ./nam locally without installing system-wide
  --no-deps       Skip checking/installing apt dependencies
  -h, --help      Show this help message
EOF
}

for arg in "$@"; do
    case "$arg" in
        --prefix=*)
            PREFIX="${arg#*=}"
            ;;
        --build-only)
            BUILD_ONLY=1
            ;;
        --no-deps)
            INSTALL_DEPS=0
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            usage >&2
            exit 1
            ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

run_as_root() {
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        echo "Error: root privileges are required for: $*" >&2
        exit 1
    fi
}

DEPS=(
    build-essential
    tcl8.6
    tcl8.6-dev
    tk8.6
    tk8.6-dev
    libotcl1-dev
    libtclcl1-dev
    tclcl
    libx11-dev
    libxext-dev
    zlib1g-dev
)

if [ "$INSTALL_DEPS" -eq 1 ]; then
    if command -v apt-get >/dev/null 2>&1 && command -v dpkg-query >/dev/null 2>&1; then
        MISSING=()
        for pkg in "${DEPS[@]}"; do
            if ! dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q "install ok installed"; then
                MISSING+=("$pkg")
            fi
        done

        if [ "${#MISSING[@]}" -gt 0 ]; then
            echo "==> Installing missing dependencies: ${MISSING[*]}"
            run_as_root apt-get update
            run_as_root apt-get install -y "${MISSING[@]}"
        else
            echo "==> All required dependencies are already installed."
        fi
    else
        echo "==> Non-Debian/Ubuntu system detected; skipping apt dependency check."
        echo "    Ensure gcc/g++, make, tcl8.6, tk8.6, otcl, tclcl, libx11, libxext, and zlib headers are installed."
    fi
fi

MULTIARCH=""
if command -v dpkg-architecture >/dev/null 2>&1; then
    MULTIARCH="$(dpkg-architecture -qDEB_HOST_MULTIARCH 2>/dev/null || true)"
fi
if [ -z "$MULTIARCH" ] && command -v gcc >/dev/null 2>&1; then
    MULTIARCH="$(gcc -print-multiarch 2>/dev/null || true)"
fi
if [ -z "$MULTIARCH" ]; then
    MULTIARCH="$(uname -m)-linux-gnu"
fi

echo "==> Cleaning previous build artifacts..."
if [ -f Makefile ]; then
    make clean >/dev/null 2>&1 || true
fi
rm -f ./*.o gen/*.o nam

echo "==> Configuring NAM (prefix=${PREFIX}, multiarch=${MULTIARCH})..."
./configure \
    --prefix="$PREFIX" \
    --with-tcl=/usr \
    --with-tk=/usr \
    --with-otcl=/usr \
    --with-tclcl=/usr \
    --with-tcl-ver=8.6 \
    --with-tk-ver=8.6 \
    CPPFLAGS="-I/usr/include/tcl8.6 -I/usr/include -I/usr/include/tclcl" \
    LDFLAGS="-L/usr/lib/${MULTIARCH} -L/lib/${MULTIARCH}" \
    LIBS="-lz"

JOBS=1
if command -v nproc >/dev/null 2>&1; then
    JOBS="$(nproc)"
fi

echo "==> Building NAM with ${JOBS} job(s)..."
make -j"$JOBS"

if [ "$BUILD_ONLY" -eq 1 ]; then
    echo ""
    echo "Build complete! Run locally with:"
    echo "  ${SCRIPT_DIR}/nam <tracefile.nam>"
    exit 0
fi

can_write_path() {
    local p="$1"
    while [ ! -e "$p" ] && [ "$p" != "/" ]; do
        p="$(dirname "$p")"
    done
    [ -w "$p" ]
}

TARGET_BIN_DIR="${PREFIX}/bin"
echo "==> Installing nam to ${TARGET_BIN_DIR}/nam..."
if can_write_path "$TARGET_BIN_DIR"; then
    make install
else
    run_as_root make install
fi

echo ""
echo "Installation complete!"
echo "Installed binary: ${TARGET_BIN_DIR}/nam"
if [ -x /usr/bin/nam ] && [ "${TARGET_BIN_DIR}/nam" != "/usr/bin/nam" ]; then
    echo "Note: /usr/bin/nam also exists (from the Ubuntu 'nam' package)."
    echo "Run 'hash -r' (or open a new terminal) so 'nam' resolves to ${TARGET_BIN_DIR}/nam."
fi
echo "Verify with: which nam"
echo "Run with:    nam <tracefile.nam>"
