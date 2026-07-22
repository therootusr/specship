#!/bin/sh
# Hardened podman run wrapper for any SpecShip-based image.
#
#   ./run.sh <image> [TARGET_HOST] [HOST_PORT]
#
# Env:
#   SPECSHIP_NET = port (default) | host | slirp
#     port   -p HOST_PORT:8080                              (standard docker/rootful podman)
#     slirp  -p HOST_PORT:8080 via slirp4netns port_handler (rootless podman lacking rootlessport)
#     host   --network host (nginx binds host :8080; HOST_PORT ignored)
#
# Hardening applied: non-root image, read-only rootfs (+tmpfs /tmp), all caps
# dropped, no-new-privileges, pids/memory caps.
set -eu

IMAGE="${1:?usage: run.sh <image> [TARGET_HOST] [HOST_PORT]}"
TARGET="${2:-}"
PORT="${3:-8090}"
NET="${SPECSHIP_NET:-port}"

case "$NET" in
  host)  NETARGS="--network host" ;;
  slirp) NETARGS="--network slirp4netns:port_handler=slirp4netns -p ${PORT}:8080" ;;
  port)  NETARGS="-p ${PORT}:8080" ;;
  *)     echo "SPECSHIP_NET must be port|slirp|host" >&2; exit 2 ;;
esac

# shellcheck disable=SC2086
exec podman run --rm \
  ${TARGET:+-e TARGET_HOST=$TARGET} \
  $NETARGS \
  --read-only \
  --tmpfs /tmp:rw,nosuid,nodev,noexec,size=64m \
  --cap-drop=ALL \
  --security-opt no-new-privileges \
  --pids-limit 128 \
  --memory 256m \
  "$IMAGE"
