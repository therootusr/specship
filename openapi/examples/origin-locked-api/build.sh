#!/bin/sh
# Build this example instance on top of the SpecShip base (builds the base first
# if missing). Reads optional ./instance.env for local, uncommitted overrides.
#   ./build.sh
set -eu
cd "$(dirname "$0")"

# Local overrides (IMAGE_TAG, SPECS, PROXY_PATHS, HEADER_REWRITES, TARGET_SCHEME, ...)
[ -f instance.env ] && . ./instance.env

TAG="${IMAGE_TAG:-origin-locked-api:latest}"

podman image exists specship-openapi:latest || ( cd ../.. && ./build.sh specship-openapi:latest )

# Pass only the overrides that are set, as single args (values may contain spaces / ';').
set --
[ -n "${PROXY_PATHS:-}" ]     && set -- "$@" --build-arg "PROXY_PATHS=$PROXY_PATHS"
[ -n "${HEADER_REWRITES:-}" ] && set -- "$@" --build-arg "HEADER_REWRITES=$HEADER_REWRITES"
[ -n "${SPECS:-}" ]           && set -- "$@" --build-arg "SPECS=$SPECS"
[ -n "${TARGET_SCHEME:-}" ]   && set -- "$@" --build-arg "TARGET_SCHEME=$TARGET_SCHEME"

podman build "$@" -t "$TAG" .
echo "built $TAG"
