#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
DIST_DIR="$ROOT_DIR/dist"
BINARY="$DIST_DIR/set-exit-node-opal-mipsle-hardfloat"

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
  echo "ERROR: Go 1.27 or newer is required." >&2
  exit 1
fi

mkdir -p "$DIST_DIR"
(
  cd "$ROOT_DIR"
  export GOOS=linux
  export GOARCH=mipsle
  export GOMIPS=hardfloat
  export CGO_ENABLED=0
  export GOTOOLCHAIN=local

  go build -trimpath -ldflags="-s -w" -o "$BINARY" ./set-exit-node.go
)

echo
echo "===== Helper binary ====="
file "$BINARY"
ls -lh "$BINARY"
sha256sum "$BINARY"
