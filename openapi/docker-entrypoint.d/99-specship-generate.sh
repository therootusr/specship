#!/bin/sh
# SpecShip startup generator. Renders — entirely under /tmp so the container
# rootfs can stay read-only:
#   /tmp/specship/proxy.conf             reverse-proxy blocks (PROXY_PATHS + HEADER_REWRITES)
#   /tmp/specship/swagger-initializer.js Swagger UI bootstrap (SPECS + same-origin interceptor)
set -eu

DIR=/tmp/specship
mkdir -p "$DIR"

TARGET_HOST="${TARGET_HOST:-127.0.0.1}"
TARGET_SCHEME="${TARGET_SCHEME:-https}"
PROXY_PATHS="${PROXY_PATHS:-}"
HEADER_REWRITES="${HEADER_REWRITES:-}"
SPECS="${SPECS:-}"
HTML=/usr/share/nginx/html
ORIGIN="${TARGET_SCHEME}://${TARGET_HOST}"
NL='
'   # a literal newline (POSIX sh double-quotes don't expand "\n")

# If PROXY_PATHS is unset, derive the roots from the specs so an instance stays
# spec-agnostic (drop specs in, the right roots get proxied). yq parses each spec
# (YAML *and* JSON) and pulls the Swagger 2.0 `basePath` plus every OpenAPI 3
# top-level and per-path `servers[].url`. Each value is reduced to its path root;
# templated ({...}) or bare-root ("/") URLs can't be auto-routed (root would shadow
# the UI) and are skipped — set PROXY_PATHS explicitly for those.
if [ -z "$PROXY_PATHS" ]; then
  PROXY_PATHS=$(
    for f in "$HTML"/specs/*.yaml "$HTML"/specs/*.yml "$HTML"/specs/*.json; do
      [ -e "$f" ] || continue
      yq -r '[.basePath, .servers[].url, .paths[].servers[].url] | .[] | select(. != null and . != "")' "$f" 2>/dev/null
    done | while IFS= read -r u; do
      v=$(printf '%s' "$u" | sed 's#^[A-Za-z][A-Za-z0-9+.-]*://[^/]*##')  # absolute URL -> its path
      case "$v" in
        ""|"/") continue ;;                 # bare root would shadow the UI
        *"{"*)  continue ;;                 # templated; needs an explicit PROXY_PATHS
      esac
      case "$v" in *[!/]) v="$v/" ;; esac   # normalize trailing slash
      printf '%s\n' "$v"
    done | sort -u | tr '\n' ' '
  )
fi

# ---------- proxy.conf : one location block per proxy root ----------
: > "$DIR/proxy.conf"

# Shared per-location header rewrites. Format: "Name=Value;Name=Value".
# The token @TARGET_ORIGIN@ expands to <scheme>://<host> (e.g. for CSRF Referer/Origin).
HDR=""
if [ -n "$HEADER_REWRITES" ]; then
  OIFS=$IFS; IFS=';'
  for pair in $HEADER_REWRITES; do
    [ -n "$pair" ] || continue
    name=${pair%%=*}
    val=$(printf '%s' "${pair#*=}" | sed "s#@TARGET_ORIGIN@#${ORIGIN}#g")
    HDR="${HDR}    proxy_set_header          ${name} \"${val}\";${NL}"
  done
  IFS=$OIFS
fi

for p in $PROXY_PATHS; do
  {
    cat <<EOF
  location $p {
    proxy_pass                $ORIGIN;
    proxy_http_version        1.1;
    proxy_ssl_server_name     on;
    proxy_ssl_verify          off;
    proxy_set_header          Host $TARGET_HOST;
EOF
    printf '%s' "$HDR"
    cat <<EOF
    proxy_set_header          X-Forwarded-For \$proxy_add_x_forwarded_for;
    proxy_set_header          X-Forwarded-Proto $TARGET_SCHEME;
    proxy_read_timeout        300s;
    proxy_connect_timeout     30s;
  }
EOF
  } >> "$DIR/proxy.conf"
done

# ---------- swagger-initializer.js : urls[] from SPECS or by discovery ----------
URLS=""
PRIMARY=""
append() {   # $1=file  $2=display-name
  [ -z "$URLS" ] || URLS="$URLS,"
  URLS="$URLS$(printf '{"url":"/specs/%s","name":"%s"}' "$1" "$2")"
  [ -n "$PRIMARY" ] || PRIMARY="$2"
}
if [ -n "$SPECS" ]; then
  OIFS=$IFS; IFS=';'
  for pair in $SPECS; do
    [ -n "$pair" ] || continue
    append "${pair%%=*}" "${pair#*=}"
  done
  IFS=$OIFS
else
  for f in "$HTML"/specs/*.yaml "$HTML"/specs/*.yml "$HTML"/specs/*.json; do
    [ -e "$f" ] || continue
    b=$(basename "$f")
    append "$b" "$b"
  done
fi
[ -n "$URLS" ] || URLS='{"url":"","name":"(no specs baked in)"}'

cat > "$DIR/swagger-initializer.js" <<EOF
window.onload = function () {
  window.ui = SwaggerUIBundle({
    urls: [${URLS}],
    "urls.primaryName": "${PRIMARY}",
    dom_id: "#swagger-ui",
    deepLinking: true,
    presets: [SwaggerUIBundle.presets.apis, SwaggerUIStandalonePreset],
    plugins: [SwaggerUIBundle.plugins.DownloadUrl],
    layout: "StandaloneLayout",
    docExpansion: "none",
    filter: true,
    displayRequestDuration: true,
    tryItOutEnabled: true,
    validatorUrl: null,
    // Force every API call onto the page's own origin so it rides the bundled
    // same-origin reverse proxy; local spec loads (/specs/...) are left alone.
    requestInterceptor: function (req) {
      try {
        var origin = window.location.origin;
        var u = new URL(req.url, origin);
        if (u.pathname.indexOf("/specs/") !== 0) {
          req.url = origin + u.pathname + u.search;
        }
      } catch (e) {}
      return req;
    }
  });
};
EOF

echo "[specship] target=${ORIGIN}  proxy_paths='${PROXY_PATHS}'  header_rewrites='${HEADER_REWRITES}'"
[ "$TARGET_HOST" != "127.0.0.1" ] || echo "[specship] WARN: TARGET_HOST is loopback — 'Try it out' will not reach a backend (set -e TARGET_HOST=<host>)."
[ -n "$PROXY_PATHS" ] || echo "[specship] WARN: no proxy roots derived from specs — set -e PROXY_PATHS='/x/ /y/' (needed for templated or bare-root server URLs)."
exit 0
