# SpecShip

Ship an API spec as a **self-contained, hardened, browsable console** — Swagger-UI-style
"Try it out" backed by a bundled same-origin reverse proxy, so it works against a live
backend even when that backend uses a self-signed cert and only trusts its own origin.

Organized by **spec family** (each self-contained, non-root + read-only container):

| Family | What it ships | Status |
|--------|---------------|--------|
| [`openapi/`](openapi/) | OpenAPI / Swagger specs → Swagger UI | ready |
| `protobuf/` | Protocol Buffers / gRPC (reserved) | not yet implemented |

Start with **[`openapi/README.md`](openapi/README.md)** to build and run.
