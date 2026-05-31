# REPOSCOUT — fastapi

**Generated**: 2026-05-31
**Commit**: ee22a4b8ca46dcce26c8c183afc4992a888d8be2
**Sampling**:
**Prior version**:

---

## 1. Elevator

FastAPI is a Python web framework built as a thin opinionated layer on top of Starlette (ASGI, routing, middleware, websockets) and Pydantic (request/response validation, JSON Schema). It does almost no HTTP work itself; what it adds is a dependency-injection system, automatic OpenAPI generation from type annotations, parameter declaration helpers (`Path`, `Query`, `Body`, `Depends`), and security scheme classes. The package is published on PyPI as `fastapi`; the actual CLI lives in a separate `fastapi-cli` package, with this repo containing only a thin shim. Version at this commit: 0.136.3.

## 2. Stack & how to run it

**Languages**: Python (~100% of source); 1551 Markdown files in `docs/` (translations) outweigh source by line count but are documentation, not code.

**Key dependencies** (from `pyproject.toml`):
- `starlette>=0.46.0` (load-bearing — FastAPI inherits from `starlette.applications.Starlette`)
- `pydantic>=2.9.0` (validation + JSON Schema generation)
- `typing-extensions>=4.8.0`, `typing-inspection>=0.4.2`
- `annotated-doc>=0.0.2`
- Optional `[standard]` extras: `fastapi-cli`, `httpx` (test client), `jinja2`, `python-multipart`, `uvicorn[standard]`, `pydantic-settings`

**Entry point**: `fastapi/applications.py:FastAPI` — the public `FastAPI` class users instantiate as `app = FastAPI()`. Re-exported from `fastapi/__init__.py:7`.

**From fresh clone to running and tested:**

```bash
git clone https://github.com/tiangolo/fastapi.git
cd fastapi
# uv-managed; lockfile committed
uv sync --all-extras
uv run pytest tests/
```

## 3. Architecture map

The modules that materially matter for a newcomer:

| Module | What it does | Why you'd open it |
|---|---|---|
| `fastapi/applications.py` | The `FastAPI` class — subclass of Starlette that wires up DI, OpenAPI, exception handlers | Anything that touches the app's top-level surface |
| `fastapi/routing.py` | `APIRouter` and the route-execution machinery (sync/async dance, body parsing, response model) | Adding or changing how routes work |
| `fastapi/dependencies/utils.py` | `solve_dependencies`, `get_dependant` — the DI engine that resolves `Depends()` parameters at request time | Debugging DI scoping, caching, or async-context surprises |
| `fastapi/security/` | OAuth2, API key, HTTP basic/bearer, OpenID Connect scheme classes | Adding or modifying auth schemes |
| `fastapi/openapi/utils.py` | `get_openapi` — generates the OpenAPI schema from declared routes + Pydantic models | OpenAPI output customisation; debugging `/docs` rendering |
| `fastapi/openapi/docs.py` | Server-side HTML for Swagger UI / ReDoc / OAuth2 redirect pages | Changing the auto-docs UI HTML or assets |
| `fastapi/param_functions.py` | Factory functions `Path()`, `Query()`, `Body()`, `Depends()`, `Security()`, etc. | Adding a new parameter type or annotation style |
| `fastapi/_compat/` | Pydantic v1/v2 compatibility shims (`ModelField`, `lenient_issubclass`, etc.) | Anything that breaks when Pydantic releases a major version |
| `fastapi/sse.py` | `EventSourceResponse` and Server-Sent Events plumbing | Adding/diagnosing SSE endpoints |
| `tests/` | Pytest suite (~200+ test modules; uses Starlette's `TestClient` via `fastapi.testclient`) | Validating any change |

**Conspicuously absent**: no first-party CLI implementation in this repo — `fastapi/cli.py` is only an integration shim; the actual CLI ships from the separate `fastapi-cli` package. The most-recently-modified files in `git log -30` are nearly all under `.github/workflows/` and `.github/`, with no source-code edits in that window.

**How they connect:**

```mermaid
graph TD
  App[applications.py FastAPI] -->|extends| Starlette[(starlette.Starlette)]
  App --> Routing[routing.py APIRouter]
  Routing --> Deps[dependencies/utils.py]
  Deps -->|reads| Params[params.py / param_functions.py]
  App --> OpenAPI[openapi/utils.py get_openapi]
  OpenAPI --> Docs[openapi/docs.py Swagger/ReDoc HTML]
  Routing --> SSE[sse.py EventSourceResponse]
  App --> Security[security/* oauth2, api_key, http, oidc]
  Deps --> Compat[_compat/ Pydantic v1/v2 shims]
```

## 4. Landmines

- **`fastapi/dependencies/utils.py:solve_dependencies`** — DI is resolved per-request, with caching keyed on the dependency callable. Cache semantics interact with `AsyncExitStack` lifetimes; a `Depends(...)` returning a context manager whose cleanup raises will swallow the original exception unless you understand the exit-stack ordering. Heavily tested but the failure modes when adding a new dep type are non-obvious.
- **`fastapi/_compat/` directory** — there are TWO parallel implementations (one for Pydantic v1, one for v2) selected at import time via runtime detection. When Pydantic releases a breaking change, expect bugs HERE before anywhere else. `lenient_issubclass`, `ModelField`, and `evaluate_forwardref` are the most-touched helpers.
- **`fastapi/routing.py` (imports starlette routing as `from starlette import routing` AND defines `APIRouter` here)** — the file is ~1500+ lines mixing the request handler factory (`get_request_handler`) with `APIRouter`. The sync-vs-async dispatch decision lives in `is_async_callable` from Starlette internals; changing how a handler returns can silently flip which branch executes.
- **`fastapi/sse.py:_check_single_line` and `_PING_INTERVAL`** — SSE response data MUST NOT contain `\r` or `\n`; the check raises but only at field-validation time, not when you construct the event. A user passing a multi-line `data` string will get a confusing error at serialisation, not at the call site.
- **`fastapi/__init__.py:5` re-exports `starlette.status`** — `from fastapi import status` works, but it's the Starlette namespace, not FastAPI's. If Starlette renames a status helper, FastAPI users see the breakage even though the project they thought they were using didn't change.
- **TODO/FIXME density: 23 across `fastapi/` and `tests/`** — low, but every one is worth searching when picking up a related file; the team appears to use them as "the obvious next thing to fix here" markers rather than as wishlist items.

## 5. If you had to change X, you'd touch…

### Scenario 1: Add a new security scheme (e.g., OAuth 2.1 PKCE)

1. `fastapi/security/oauth2.py` — add the new class, mirroring the structure of `OAuth2PasswordBearer` / `OAuth2AuthorizationCodeBearer`.
2. `fastapi/security/__init__.py` — re-export the new class.
3. `fastapi/openapi/models.py` — extend the OpenAPI security-scheme model to cover the new flow's fields.
4. `fastapi/openapi/utils.py` — wire the new scheme into `get_openapi_security_definitions` (or its equivalent helper).
5. `fastapi/__init__.py` — re-export if the scheme is intended as a top-level public API.

**Tests**: `tests/test_security_*.py` — there's a per-scheme test module pattern (`test_security_oauth2.py`, `test_security_api_key_*.py`, etc.). Add `tests/test_security_oauth2_pkce.py` following the existing convention.

### Scenario 2: Change OpenAPI generation to include a new keyword on response models

1. `fastapi/openapi/utils.py` — `get_openapi` and the per-route helper functions (`get_openapi_path`).
2. `fastapi/openapi/models.py` — update the `Schema` / response models to recognise the new keyword.
3. `fastapi/utils.py:create_model_field` — the response-model-field factory may need the new flag plumbed through.
4. `fastapi/_compat/` — if the keyword affects how Pydantic emits JSON Schema, the compat shims may need touching.

**Tests**: `tests/test_openapi_*.py` — many existing modules cover OpenAPI output. Add or extend a `test_openapi_schema_<keyword>.py`.

### Scenario 3: Diagnose a request that mysteriously returns 500 only when a dependency raises in `AsyncExitStack` cleanup

1. `fastapi/middleware/asyncexitstack.py` — `AsyncExitStackMiddleware`, the outermost wrapping that creates the per-request exit stack.
2. `fastapi/dependencies/utils.py:solve_dependencies` — confirms whether the failing dep is being added to the stack at all.
3. `fastapi/routing.py:get_request_handler` — where the exception is caught (or not caught) on its way out.
4. `fastapi/exception_handlers.py` — default handler chain.

**Tests**: `tests/test_dependency_*.py` — look for tests that use a yielding dependency with side effects in the `finally` clause. If none exist for the exact failure mode, that absence is itself a finding.

## 6. Open questions for the previous team

- The most-recently-modified 30 files in `git log` are nearly all under `.github/workflows/` and `.github/`. Is this a sampling artifact of a quiet code week, or has core development effectively paused while operational tooling is being overhauled?
- `fastapi/cli.py` exists in the package but the actual CLI ships from a separate `fastapi-cli` package. Is the in-repo `cli.py` slated for removal, or is it the long-term integration layer? What broke that made the CLI need to leave the main repo?
- The `_compat/` directory still carries Pydantic v1 helpers despite `pydantic>=2.9.0` being a hard requirement. What's the planned deprecation timeline, and is there an internal feature flag for dropping v1 code paths?
- The dependencies `annotated-doc` and `typing-inspection` are unusual choices — both small, both relatively recently introduced. What alternatives were considered (e.g., `typing-extensions` only), and what specific problem motivated each?
- The repo has both `docs/` (with translations in many languages) and `docs_src/` (tutorial source code). What's the workflow when a translator updates a `.md` in `docs/<lang>/` that references a Python snippet in `docs_src/` — is there a CI check that snippets and prose match?
- The current branch is `master`, not `main`. Is this a long-standing convention the team keeps deliberately, or a migration that's been deferred? (Some integration tools and badges treat the two differently.)
