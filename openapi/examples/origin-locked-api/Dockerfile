# Example instance: an "origin-locked" backend.
#
# This class of backend trusts only its OWN origin — it assumes its bundled web
# UI is the sole client. From a plain browser it is unreachable because it:
#   * presents a self-signed TLS certificate            -> base does proxy_ssl_verify off
#   * sends no CORS headers for third-party origins      -> SpecShip serves the UI same-origin
#   * enforces an Origin/Referer CSRF filter (foreign    -> HEADER_REWRITES rewrites Referer/Origin
#     Origin/Referer -> 403 before auth)                    to the backend's own origin
#   * exposes one or more Swagger 2.0 specs on distinct  -> PROXY_PATHS left empty, so the roots are
#     base paths                                            auto-derived from each spec's basePath
#
# Usage:
#   1) drop your OpenAPI/Swagger spec files into ./specs/           (gitignored)
#   2) (optional) create ./instance.env from instance.env.example  (gitignored)
#   3) ./build.sh   then   ./run.sh <backend-host-or-ip>
FROM specship-openapi:latest

# Baked specs (whatever you place in ./specs/). Left out of source control.
COPY specs/ /usr/share/nginx/html/specs/

# Build-time overrides (see build.sh / instance.env). Defaults via ${VAR:-...}:
#   - HEADER_REWRITES defaults to the Origin/Referer CSRF rewrite (this example's point)
#   - PROXY_PATHS / SPECS stay empty => auto-derive roots / auto-discover specs at runtime
ARG PROXY_PATHS=
ARG HEADER_REWRITES=
ARG SPECS=
ARG TARGET_SCHEME=
ENV PROXY_PATHS="${PROXY_PATHS}" \
    HEADER_REWRITES="${HEADER_REWRITES:-Referer=@TARGET_ORIGIN@/;Origin=@TARGET_ORIGIN@}" \
    SPECS="${SPECS}" \
    TARGET_SCHEME="${TARGET_SCHEME:-https}"
