# SpecShip — ship any OpenAPI/Swagger spec as a self-contained, browsable API
# console with a built-in same-origin reverse proxy to a live backend.
#
# Multi-stage: pull the Swagger UI static bundle from the official image, then
# run it on the hardened, NON-ROOT nginx-unprivileged base (uid 101, pid + temp
# under /tmp, listens on 8080 — so the rootfs can run read-only with --tmpfs /tmp).

# ---- assets: Swagger UI static dist (index.html, bundle, presets, css) --------
FROM docker.io/swaggerapi/swagger-ui:latest AS assets

# ---- runtime: hardened non-root nginx ----------------------------------------
FROM docker.io/nginxinc/nginx-unprivileged:1.27-alpine

USER root

# Swagger UI static assets.
COPY --from=assets /usr/share/nginx/html/ /usr/share/nginx/html/

# Our static server block + startup config generator.
COPY conf/default.conf                            /etc/nginx/conf.d/default.conf
COPY docker-entrypoint.d/99-specship-generate.sh  /docker-entrypoint.d/99-specship-generate.sh

RUN apk add --no-cache yq-go=4.44.5-r5 \
    # yq parses the baked specs (YAML+JSON) to auto-derive PROXY_PATHS at startup.
 && chmod 0755 /docker-entrypoint.d/99-specship-generate.sh \
    # swagger-initializer.js is generated at startup into /tmp (read-only rootfs); drop the static one.
 && rm -f /usr/share/nginx/html/swagger-initializer.js \
    # ipv6 listen is hard-coded in our default.conf; drop the script that would rewrite conf.d at boot.
 && rm -f /docker-entrypoint.d/10-listen-on-ipv6-by-default.sh

# Generic knobs — set per-instance (see examples/) or override at `run` time.
#   TARGET_HOST      backend host or ip           (e.g. 10.0.0.5)
#   TARGET_SCHEME    backend scheme               (default https)
#   PROXY_PATHS      space-separated path roots   (empty => auto-derived from each spec's basePath / server URLs)
#   HEADER_REWRITES  ";"-sep Name=Value pairs; token @TARGET_ORIGIN@ -> <scheme>://<host>
#   SPECS            ";"-sep file=Display Name pairs (first = default); empty => auto-discover
ENV TARGET_HOST="127.0.0.1" \
    TARGET_SCHEME="https" \
    PROXY_PATHS="" \
    HEADER_REWRITES="" \
    SPECS=""

USER 101
EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/ >/dev/null 2>&1 || exit 1
