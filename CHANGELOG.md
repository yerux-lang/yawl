# Changelog

## Unreleased

## 1.9.0

- `Layer.Brotli` and `Layer.Zstd` compress answers for the clients that ask for them, with compressors of yawl's
  own (module `yawl.codecs`).
- `Layer.TraceHeaders` logs the headers of each request with the secret ones hidden; `yawl.header_log` does the same
  for a log of yours.
- `yawl.TypedHeader` and `req.typed_header`: a header read into a type of yours.

## 1.8.0

- `Router.resource` with `yawl.resource()`: the routes of a collection at once. `Router.on("GET,DELETE", ..)`,
  `has_routes`, `reset_fallback`, `on_failed_upgrade`.
- `yawl.path_to` builds the path of a route from its values; `yawl.internal_error`; `yawl.stream_reader` sends an
  open file as a stream.
- `req.nested_path`, `accepts`, `user_agent`, `referer`, `origin`, `if_none_match`, `content_length`.
- New module `yawl.protobuf`: read and write Protocol Buffers messages by field number.

## 1.7.0

- Fixed: a stream or WebSocket handler that panics kept its worker slot; after 48 of them every stream, socket and
  file sent by `serve_files` answered "busy" until a restart.

## 1.6.0

- `Layer.Deflate` compresses answers for a client that takes `deflate`; `Layer.Decompress` also reads deflate bodies.
- `req.all_headers()` and `req.all_params()` give every header and every route parameter.
- `yawl.pretty_json` answers indented JSON.
- CORS can be configured: `allow_origin`, `allow_methods`, `allow_headers`, `expose_headers` and `max_age`, on
  `cors(..)` and on `cors_with_credentials(..)` (exact lists only there).
- Private cookies: `yawl.set_private_cookie` and `req.private_cookie` encrypt and authenticate a value
  (ChaCha20-Poly1305), bound to the cookie's name.
- `req.host()`, `req.scheme()` and `req.target()`; a proxy named by `trust_proxies` sets the first two with
  `X-Forwarded-Host` and `X-Forwarded-Proto`.
- `import yawl.secure`: `serve_tls` serves over TLS without a proxy (experimental, Linux x86-64; streams and
  WebSockets answer 501 there).

## 1.5.0

- `import yawl.database`: an SQLite file in the state of the application, with migrations, transactions, errors as
  409, 503 or 500, and rows as JSON; example `examples/library`. Only programs that import it need `libsqlite3.so.0`.

## 1.4.0

Requires Yerux 3.13.0 or newer.

- Large uploads without the memory: with `server.Config.spool_bodies`, `yawl.upload.receive` reads a multipart body
  in pieces into files, with limits per file, number of files and fields; `upload.save_body` keeps a raw body;
  `req.body_file()` and `req.body_size()`.
- Large downloads without the memory: `Router.serve_files` and `yawl.send_file`, with `Content-Length`, `ETag`,
  `Range` and a size limit.
- Fixed: `Layer.BodyLimit` did not count a body that the server had written to a file.
- `Router.trust_proxies(addresses)`: behind a reverse proxy, `req.remote_addr()` and `Layer.ClientRate` see the
  client named in `X-Forwarded-For` by a proxy you trust (addresses or networks), instead of the proxy.
- `CorsWithCredentials.allow_origin(origin)`: more than one exact origin for credentialed requests.
- `yawl.serve_at(app, host, port, config, stop)`: serve on another address, as "0.0.0.0" in a container.

- Add `CorsWithCredentials` and `cors_with_credentials(origin)` for credentialed browser requests. The policy accepts
  only an exact HTTP(S) origin and never emits wildcard origin or credential headers for denied requests.
- Test exact-origin responses, preflights, and rejection of wildcard and opaque origins.

## 1.3.0

Requires Yerux 3.11.0 or newer (`Stream.add_header` of `std.http.server`).

- Streaming routes send the headers of their layers (`SetHeader`, `secure_headers()`, CORS, `RequestId`) however the
  handler starts them: a plain `out.start` sends them too. Before, only `yawl.start_stream` did.
- A handler adds headers of its own with `out.add_header`; `yawl.start_stream` keeps only the last value of a repeated
  header, so the handler's value replaces the layer's.
- A refusal on a stream no longer carries `Content-Length`; the connection closes after it.

## 1.2.1

Security release: update if you use `get_stream` or `ws`.

- Security: streaming routes (`get_stream`) skipped every layer, `Bearer` included, and WebSocket routes (`ws`)
  skipped `FromFn` and `SameOrigin`. An application that authenticated or limited requests with one of those served
  anyone on these routes.

Changes of behaviour:

- `Bearer`, `Rate`, `ClientRate`, `KeyRate`, `Validate`, `FromFn`, `SameOrigin`, `CatchPanic` and `When` groups now
  run before a streaming callback. Rate limits count streams too. A callback that checked the token or counted the
  quota itself now does it twice: remove its copy.
- `FromFn`, `SameOrigin`, `MapRequest` and `SetRequestHeader` now run on a WebSocket handshake. A `FromFn` that
  answers anything but what `next` returned now refuses the socket; a refused handshake runs the layers twice. The
  socket handler does not see what these layers changed in the request.
- `SameOrigin` judges a WebSocket handshake as it judges a `POST`: an origin named by `allow_socket_origin` must be
  in its list too.
- New: `yawl.start_stream(out, req, status, content_type)` starts a stream with the headers of the route's layers; a
  plain `out.start` does not send them.

## 1.2.0

- `Layer.MapRequest(function)` and `Layer.When(check, layers)`; `Stack.when`, `Stack.append` and `Stack.option`.
- `Layer` has new variants, so a `match` over it needs them.
- `req.multipart_form()`: the text fields (for `T.from_form`) and the files of an upload.
- Server-sent events: `yawl.event()` with `name`, `id`, `retry`, `comment` and `data`, `yawl.keep_alive()` and
  `req.last_event_id()`.
- README: handlers that ask for part of the state through a trait.
- Tests for CORS and its preflight, `FromFn` layers and `extensions`, `req.form()`, `Gzip` compression and
  `matched_path`. No change of behavior.

## 1.1.0

Per-route layers, quotas, panic catching, request validation, cookies and hardening layers. Needs Yerux 3.5.0 or
newer.

- `Router.route_with(layer)`: a layer for the route registered last only (a deadline, a quota, a body limit, gzip).
- `Layer.KeyRate(limits, key)`: a quota for each key a function takes from the request (API key, user, tenant).
- `Layer.CatchPanic` and `Layer.CatchPanicWith(function)`: a panic in a buffered request is logged and answered 500
  and the server goes on (`std.recover`, experimental).
- `Layer.Validate(check)`, `Layer.SetRequestHeader(name, value)` and `Layer.PropagateHeader(name)`.
- `Layer.Concurrency` gives its place back also when a panic unwinds the request.
- `Layer.Timeout` now gives the request a deadline: `req.expired()`, `req.remaining_ms()` and `req.check_deadline()?` let a slow
  handler stop itself with 408.
- `yawl.cookie(..)`, `set_cookie`, `clear_cookie`: cookies with `Path`, `Domain`, `Max-Age`, `Secure`, `HttpOnly` and
  `SameSite`, refused when unsafe (`;`, line breaks, `SameSite=None` without `Secure`, `__Host-` and `__Secure-` rules).
- `Layer.ETag`: strong `ETag` and 304 for `If-None-Match`.
- `Layer.ClientRate` with `yawl.rate_limit_per_client(n, ms)`: one quota per client address, in a bounded table.
- `yawl.secure_headers<S>()`: a stack of browser-hardening headers.
- `req.basic_auth()`: `Authorization: Basic` with a 401 challenge.
- Testing: `Client.keep_cookies()`, `put_json`, `testing.json_of`.
- Security: `Decompress` refuses a gzip body whose declared size is over the limit before inflating it; the
  `Bearer` scheme is matched without regard to case; `req.multipart()` answers 415 (was 400) for another content type.
- README: what Yerux cannot offer (preempting a handler, TLS, HTTP/2, private cookies, substates) and why.
- `Layer.Decompress(max)`: gzip request bodies are inflated for the handler (415 for other encodings, 400 for
  a broken stream, 413 past `max` plain bytes).
- `Layer.Concurrency` with `yawl.concurrency_limit(n)`: 503 with `Retry-After` when `n` requests are running.
- `Router.redirect_trailing_slash()`: routed paths written with a trailing slash or empty segments are redirected (308) to the canonical form, never to another site.
- `Router.auto_options()`: `OPTIONS` on a known path answers 204 with `Allow`.
- `Request.remote_addr()`: the address of the client end of the connection.
- A panic or a rejection in `Layer.Validate` and `Layer.CatchPanic` also guards the WebSocket handshake.
- Documentation website built from `docs/`.

### Check when updating

- `Layer` has new variants: a `match` over it needs a `_` arm.
- `req.multipart()` answers 415 (was 400) for another content type.

### Experimental and limits

- Experimental underneath: `Layer.CatchPanic` (`std.recover`); a lock held by the code that panicked stays poisoned.
- `Layer.Timeout` cannot interrupt a running handler; the handler has to check its deadline.
- No TLS, HTTP/2, private cookies or substates: put a proxy in front for TLS. Rate limits and quotas are per process.

## 1.0.0

- Check the exact media type for JSON, URL-encoded forms and multipart extractors.
- Add seeded properties for routes, query and body extractors, and WebSocket frame lengths.

- API stability policy ([docs/STABILITY.md](docs/STABILITY.md)), with the surface in `docs/API.txt` checked by
  `check.sh`, and a [migration guide](docs/MIGRATION.md).
- Example `tracker`: a whole service.
- Published benchmarks ([docs/BENCHMARKS.md](docs/BENCHMARKS.md)).

## 0.9.1

- Reject duplicate WebSocket Origin fields and enforce acceptable origins before running upgrade middleware.
- Reject duplicate or contradictory browser metadata in `Layer.SameOrigin`.

## 0.9.0

- `Layer.SameOrigin`: refuses cross-site requests that change something (CSRF).
- Cookbook: server-side sessions with the store of `std.http.server`.

## 0.8.0

- Metrics have a latency histogram, `http_request_duration_seconds`.
- Documented and tested: `HEAD` on `GET` routes and 405 with `Allow`.

## 0.7.0

Needs Yerux 2.1.0 or newer (`std.websocket`).

- WebSocket routes: `Router.ws`, `Router.allow_socket_origin`; `Bearer` and `Rate` guard the handshake.
- `yawl.serve_listener` serves on a listener the caller opened.
- `yawl.serve` now starts 64 workers (`yawl.config()`), and open sockets and streams are limited to 48
  (`App.limit_open`), so they cannot take every worker.
- Example `chat` (echo and rooms).
- Docs: [getting started](docs/GETTING_STARTED.md) and a [cookbook](docs/COOKBOOK.md), built and tested by
  `check.sh`. A benchmark over real sockets (`bench/net`).

## 0.6.0

- Metrics: `yawl.metrics()`, `Layer.Count` and `Router.serve_metrics` (Prometheus text).
- Example `notes`: data kept in a file with `std.kv`, with metrics.

## 0.5.0

- `yawl.typed`: nested JSON bodies read into your structs (`FromJson`, `nested`, `nested_list`, `typed.body`),
  with every problem reported by path.
- Simple benchmark in `bench/`.
- All sources formatted with `yerux fmt`; `check.sh` verifies it and builds the benchmark.

## 0.4.0

- Layer stacks: `yawl.stack<S>().with(..)`, `Router.wrap`, `Router.route_wrap` (first layer outermost).
- Typed errors: `yawl.fail(error)` for any `IntoResponse`.
- `Router.serve_file`.
- Tests for layer order, typed errors, timeout, body limit, static files and graceful shutdown on a real socket.

## 0.3.0

- Routing: `Router.any`, `Router.method_not_allowed_fallback`.
- Responses: `no_content`, `created`, `temporary_redirect`, `permanent_redirect`, `attachment`, `json_lines`.
- Requests: `matched_path`, `query_all`, `json_lines`, `signed_cookie` (with `set_signed_cookie`), `request_id`.
- Layers: `RequestId`, `MapResponse`.
- New example `recipes` (error shape, 404/405, versions, downloads, NDJSON, signed cookies) with tests.
- README: coverage table against Axum.

## 0.2.0

- Typed JSON bodies (`req.json_fields`) for `derive FromForm`, `req.query_int`, `yawl.reject_json`.
- `Layer.Bearer` authentication with `req.subject()`.
- OpenAPI 3.0: `operation`, `Router.doc`, `Router.serve_openapi`, `yawl.openapi`.
- `nest` ignores a trailing slash in the prefix.
- New example `api` (a bookshelf REST API with tests); CI installs the Yerux 2.0.0 release.
- Validate CORS preflights and add `Retry-After` to buffered rate-limit responses.

## 0.1.0

- Initial standalone package with typed routing, request extractors, middleware, shared rate limits, gzip,
  server-sent events and graceful shutdown.
