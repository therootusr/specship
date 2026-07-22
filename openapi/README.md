# SpecShip · OpenAPI

**Ship any OpenAPI/Swagger spec as a self-contained, browsable API console** — with
a built-in same-origin reverse proxy that makes "Try it out" actually work against
a live backend, even when that backend uses a self-signed cert and refuses
cross-origin browser requests.

SpecShip is a thin, hardened wrapper around Swagger UI + nginx. Point it at a
backend (`TARGET_HOST`), bake in one or more spec files, and hand someone a
`podman run` + a URL — they need nothing but a browser.

---

## When to use it (and when not to)

The **spec is the real asset.** A capable tester can import your OpenAPI file
straight into **Burp, ZAP, Postman, Insomnia, or Bruno** — none of which run in a
browser, so none hit the CORS / mixed-content / origin-CSRF problems SpecShip
solves. Reach for those for serious tampering, fuzzing, and scanning.

SpecShip's niche is **zero-install, shareable, browser-based, backend-quirks
pre-solved**: onboarding, demos, quick exploration, and handing a working API
playground to someone who isn't a proxy-tool person. It is *not* a Postman
replacement.

---

## Quickstart

```sh
./build.sh                                   # build the base -> specship-openapi:latest
cd examples/origin-locked-api
cp /path/to/your-openapi*.yaml specs/        # your specs (gitignored)
./build.sh                                   # build the instance
./run.sh 10.0.0.5                            # hardened run against a backend
# open http://localhost:8090
```

In the UI: pick a spec from the top-bar dropdown → **Authorize** (paste a token, or
mint one by executing your login endpoint) → **Try it out** on any endpoint.

---

## Configuration

All knobs are environment variables — set per-instance (baked into an instance
`Dockerfile`) and/or overridden at `run` time with `-e`.

| Env | Meaning | Example |
|-----|---------|---------|
| `TARGET_HOST` | Backend host or IP the proxy forwards to | `10.0.0.5` |
| `TARGET_SCHEME` | Backend scheme | `https` (default) |
| `PROXY_PATHS` | Path roots proxied to the backend; **any other path is served locally** (UI + specs). Empty ⇒ auto-derived from each spec's `basePath` (2.0) or `servers[].url` (3.0, incl. per-path) | `"/v2/ /legacy/"` |
| `HEADER_REWRITES` | `;`-separated `Name=Value` request-header rewrites. Token `@TARGET_ORIGIN@` expands to `<scheme>://<host>` | `"Referer=@TARGET_ORIGIN@/;Origin=@TARGET_ORIGIN@"` |
| `SPECS` | `;`-separated `file=Display Name` pairs (first = default). **Empty ⇒ auto-discover** `*.yaml/*.yml/*.json` in `specs/` | `"api.yaml=My API v2"` |

**`PROXY_PATHS`** is the routing rule: a request whose path starts with one of these
roots is reverse-proxied to `TARGET_HOST`; everything else is served locally (the
Swagger UI and your specs). Because "Try it out" calls a spec's `basePath` + operation
path (e.g. `/v2` + `/groups` = `/v2/groups`), **the roots must cover your specs' base
paths** — otherwise those calls fall through to the static handler and 404. That is
exactly why it defaults to auto-deriving them from each spec's `basePath`: usually you
set nothing and just drop specs in — it reads Swagger 2.0 `basePath` and every OpenAPI 3
`servers[].url` (top-level or per-path, YAML or JSON) alike. Set it explicitly only where
auto-derivation can't decide — templated (`{...}`) or bare-root (`/`) server URLs — or to
narrow/widen the proxied surface.

**`HEADER_REWRITES`** satisfies a backend that runs an Origin/Referer CSRF filter —
rewrite those headers to the backend's own origin so requests look same-origin.

---

## Add a backend (make an instance)

An instance is a ~5-line Dockerfile on top of the base:

```sh
mkdir -p examples/<name>/specs
cp your-openapi*.yaml examples/<name>/specs/          # gitignored
cat > examples/<name>/Dockerfile <<'EOF'
FROM specship-openapi:latest
COPY specs/ /usr/share/nginx/html/specs/
# add ENV PROXY_PATHS / HEADER_REWRITES / SPECS only if you need to override the
# spec-driven defaults
EOF
podman build -t <name> examples/<name>
./run.sh <name> <backend-host>
```

See **`examples/origin-locked-api/`** for a complete, buildable instance (with a
`build.sh` that reads an optional local `instance.env`).

### The `origin-locked-api` example

A worked instance for the most demanding class of backend — one that **trusts only
its own origin** and is therefore unreachable from a plain browser:

- presents a **self-signed TLS certificate** (the proxy sets `proxy_ssl_verify off`);
- sends **no CORS headers** for third-party origins (SpecShip serves the UI
  same-origin, so there is no cross-origin request to block);
- enforces an **Origin/Referer CSRF filter** — a foreign `Referer`/`Origin` is
  rejected with `403` *before* authentication (the default `HEADER_REWRITES`
  rewrites both to the backend's own origin);
- exposes **one or more Swagger 2.0 specs on distinct base paths** (proxy roots are
  auto-derived from each `basePath`).

It's the build code, not prose, that's authoritative: drop that class of backend's
specs into `examples/origin-locked-api/specs/`, `./build.sh`, `./run.sh <host>`,
and you get a working console for it. Copy `instance.env.example` to `instance.env`
(gitignored) to set a custom image tag, pretty spec names, or an explicit proxy
root list.

---

## Running (podman networking)

`run.sh <image> [TARGET_HOST] [HOST_PORT]` applies all hardening flags. Pick a
network mode with `SPECSHIP_NET`:

| `SPECSHIP_NET` | Behavior | Use when |
|---|---|---|
| `port` (default) | `-p HOST_PORT:8080` | rootful docker / normal rootless podman |
| `slirp` | `-p` via `slirp4netns:port_handler=slirp4netns` | rootless podman **missing the `rootlessport` helper** |
| `host` | `--network host` (nginx binds host `:8080`; `HOST_PORT` ignored) | quickest fallback |

```sh
SPECSHIP_NET=slirp ./run.sh <image> 10.0.0.5 8090
```

> Some source-built rootless podman installs lack the `rootlessport` helper, so
> plain `-p` fails at container start. Use `slirp` or `host` there.

---

## Hardening

The image and `run.sh` apply defense-in-depth (verified in smoke tests):

- **Non-root**: runs as `uid=101(nginx)`; listens on unprivileged `:8080`.
- **Read-only root filesystem** (`--read-only`): all runtime writes go to a
  `--tmpfs /tmp` (nginx pid + temp paths + the generated config live there).
- **All Linux capabilities dropped** (`--cap-drop=ALL` ⇒ `CapBnd: 0`).
- **`no-new-privileges`**, **`--pids-limit`**, **`--memory`** caps.
- **`HEALTHCHECK`** built in.
- **No secrets baked** — only public spec files; credentials are supplied at
  runtime through the UI.
- Minimal `nginx-unprivileged:alpine` base; the stock Swagger UI configurator and
  the ipv6-rewrite entrypoint are removed (config is generated into `/tmp`).

---

## Security notes

- `proxy_ssl_verify off`: the proxy trusts **any** backend TLS cert (self-signed
  labs). Intended for authorized testing, not production traffic.
- `HEADER_REWRITES` deliberately makes browser requests look same-origin to the
  backend, bypassing its CSRF/origin filter. **Only point SpecShip at systems you
  are authorized to test.**
- If your specs describe an internal or undocumented API surface, treat the built
  image (and the `specs/` directory) as sensitive. Both are gitignored.

---

## How it works

1. **Swagger UI** is served static from the image; its bootstrap
   (`swagger-initializer.js`) is generated at startup into `/tmp` with a
   `requestInterceptor` that forces every API call onto the page's own origin.
2. Because calls are same-origin (`http://localhost:PORT/...`), the browser sees
   **no CORS and no mixed content**.
3. **nginx reverse-proxies** the proxy roots to `TARGET_SCHEME://TARGET_HOST`,
   terminating the browser's http and doing the backend's https itself (self-signed
   OK), and applying `HEADER_REWRITES` so the backend's origin/CSRF checks pass.
4. All generated config lives under `/tmp`, so the container rootfs stays read-only.

```
browser ──http──> :8080 nginx ──https (self-signed OK, Referer/Origin rewritten)──> TARGET_HOST
        static UI + /tmp-generated initializer + proxy.conf
```
