#!/usr/bin/env bash
set -Eeuo pipefail

# Build an uncompressed Tailscale combined CLI/daemon for the GL.iNet Opal
# (GL-SFT1200 / mips_siflower). This intentionally never invokes UPX.

TAILSCALE_VERSION="${TAILSCALE_VERSION:-v1.104.7}"
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DIST_DIR="$ROOT_DIR/dist"
WORK_DIR="$(mktemp -d)"
SOURCE_DIR="$WORK_DIR/tailscale"

cleanup() {
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

echo "===== Checking build environment ====="
GO_VERSION="$(go env GOVERSION)"
echo "Go toolchain: $GO_VERSION"

if [[ "$GO_VERSION" =~ ^go([0-9]+)\.([0-9]+) ]]; then
  GO_MAJOR="${BASH_REMATCH[1]}"
  GO_MINOR="${BASH_REMATCH[2]}"
else
  echo "ERROR: Could not parse Go version: $GO_VERSION" >&2
  exit 1
fi

if (( GO_MAJOR < 1 || (GO_MAJOR == 1 && GO_MINOR < 27) )); then
  echo "ERROR: Go 1.27 or newer is required for the Opal's Linux 4.14 kernel." >&2
  exit 1
fi

if ! command -v git >/dev/null 2>&1; then
  echo "ERROR: git is required." >&2
  exit 1
fi

mkdir -p "$DIST_DIR"

echo
echo "===== Downloading official Tailscale source: $TAILSCALE_VERSION ====="
git clone --quiet --depth 1 --branch "$TAILSCALE_VERSION" \
  https://github.com/tailscale/tailscale.git "$SOURCE_DIR"

echo
echo "===== Applying upstream mwan3 compatibility patch ====="
git -C "$SOURCE_DIR" apply --check "$ROOT_DIR/route_mwan3.patch"
git -C "$SOURCE_DIR" apply "$ROOT_DIR/route_mwan3.patch"

echo
echo "===== Building for GL-SFT1200 (linux/mipsle, hardfloat) ====="
(
  cd "$SOURCE_DIR"
  export GOOS=linux
  export GOARCH=mipsle
  export GOMIPS=hardfloat
  export CGO_ENABLED=0
  export GOTOOLCHAIN=local

  go build \
    -tags ts_include_cli \
    -trimpath \
    -ldflags="-s -w" \
    -o "$DIST_DIR/tailscaled-opal-mipsle-hardfloat" \
    ./cmd/tailscaled
)

BINARY="$DIST_DIR/tailscaled-opal-mipsle-hardfloat"

echo
echo "===== Verifying build metadata ====="
go version -m "$BINARY"

echo
echo "===== Binary size and SHA-256 ====="
ls -lh "$BINARY"
sha256sum "$BINARY"

echo
echo "===== Build complete ====="
echo "Output: $BINARY"
echo "UPX was not run; this binary is uncompressed."
