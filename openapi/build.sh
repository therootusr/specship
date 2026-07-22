#!/bin/sh
# Build the generic SpecShip base image with podman.
#   ./build.sh [image-tag]     (default: specship-openapi:latest)
set -eu
cd "$(dirname "$0")"
TAG="${1:-specship-openapi:latest}"
podman build -t "$TAG" .
echo "built $TAG"
