#!/bin/sh
# Run this example instance against a backend (hardened, via the shared run.sh).
#   ./run.sh [backend-host-or-ip] [host-port]
# Backend host may also come from TARGET_HOST_DEFAULT in ./instance.env.
set -eu
cd "$(dirname "$0")"
[ -f instance.env ] && . ./instance.env
TAG="${IMAGE_TAG:-origin-locked-api:latest}"
HOST="${1:-${TARGET_HOST_DEFAULT:-}}"
: "${HOST:?usage: run.sh <backend-host-or-ip> [host-port]}"
exec ../../run.sh "$TAG" "$HOST" "${2:-8090}"
