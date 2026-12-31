# Yawl

**Documentation:** <https://yerux-lang.github.io/yawl/>

Yawl is a typed HTTP router over `std.http.server`. It builds its route table once and shares it with workers.

Current version: **1.9.0** ([changes](CHANGELOG.md)).

## Installation

Use Yerux 3.13.0 or newer: large files need `Config.spool_bodies` of `std.http.server`. Add the pinned release to your manifest and run `yerux lock`.

```toml
[dependencies]
yawl = { git = "https://github.com/yerux-lang/yawl.git", tag = "v1.9.0" }
```

```yerux
import yawl

struct Site {}

fn hello(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  return Ok(yawl.text("Hello, {req.param("name")?}!"))
}

fn main() {
  var router = yawl.router<Site>()
  router.get("/hello/:name", hello)
  let _ = yawl.serve(yawl.app(Site {}, move router), 3000)
}
```

## API reference

| HTTP feature | Yawl API |
|---|---|
| `Router::new().route("/x", get(h))` | `var r = yawl.router<S>()`, `r.get("/x", h)`, `post`, `put`, `patch`, `delete`, `r.route(method, ..)` |
| `/users/{id}`, `{*rest}` | `/users/:id`, `*rest` (a brace in a string would have to be doubled) |
| `nest`, `merge`, `fallback` | the same names |
| `NormalizePath`, automatic `OPTIONS` | `r.redirect_trailing_slash()` sends `/a/` and `//a` to `/a` with a 308; `r.auto_options()` answers `OPTIONS` with 204 and `Allow` |
| `.with_state(s)` | `yawl.app(s, move r)`; handlers receive `view S`; what changes lives in `Locked` or `Atomic` fields |
| `Path`, `Query`, `Json`, `Form`, `Multipart` | `req.param` / `param_int`, `req.query_param` / `req.query`, `req.json_body()`, `req.form()`, `req.multipart()` |
| `Query<T>`, `Form<T>` | `derive FromForm for T`, then `T.from_form(req.query)?` |
| headers, `CookieJar`, bearer, `TypedHeader<Authorization<Basic>>` | `req.typed_header(YourType { .. })` for a type that implements `yawl.TypedHeader`, `req.header`, `req.cookie`, `req.bearer()?`, `req.basic_auth()?`; `yawl.cookie(n, v)` with `set_cookie` / `clear_cookie`; `set_signed_cookie` (signed, readable; `std.crypto` has no authenticated encryption for private cookies) |
| `Json<T>` | `T.from_form(req.json_fields()?)?` with `derive FromForm` (flat objects) |
| auth middleware | `yawl.Layer<S>.Bearer(verify)`, then `req.subject()?` |
| `utoipa` | `r.doc(yawl.operation(..))`, `r.serve_openapi(path, title, version)` |
| `Rejection`, `(StatusCode, String)` | `Result<yawl.Response, yawl.Rejection>`, `yawl.reject(code, message)`, `reject_json(code, message)`, `reject_with(response)` |
| `IntoResponse` | the trait `yawl.IntoResponse`; for your errors, write `rejection_from_your_error` and use `?` |
| `.layer(..)`, `.route_layer(..)` | `r.layer(yawl.Layer<S>.Trace)`, `r.route_layer(..)`: `Trace`, `Timeout(ms)`, `BodyLimit(bytes)`, `Cors(yawl.cors(origin))`, `CorsWithCredentials(yawl.cors_with_credentials(origin)?)`, `SameOrigin(origins)`, `SetHeader(n, v)`, `FromFn(f)`, `Rate(Shared.new(yawl.rate_limit(max, window_ms)))`, `ClientRate(Shared.new(yawl.rate_limit_per_client(max, window_ms)))`, `ETag`, `Gzip`, `Deflate`, `Brotli`, `Zstd`, `TraceHeaders(names)`, `Decompress(max_bytes)` (gzip and deflate), `Concurrency(Shared.new(yawl.concurrency_limit(n)))`, `KeyRate(limits, key)`; `r.route_with(..)` wraps only the last route |
| `middleware::from_fn` | `fn f(state: view S, req: mut yawl.Request, next: view yawl.Next<S>) -> yawl.Response`, then `next.run(state, req)` |
| `Extension` | `req.extensions` (`Map<String, String>`) |
| `SetResponseHeader` presets | `r.wrap(yawl.secure_headers<S>())` |
| `ServeDir` | `r.serve_dir("/assets", "assets")` |
| `oneshot` in tests | `import yawl.testing`, `testing.client(app)` |

Added in 0.3.0: `any`, `method_not_allowed_fallback`, `no_content`, `created`, `temporary_redirect`,
`permanent_redirect`, `attachment`, `json_lines` (also `req.json_lines()`), `req.matched_path()`,
`req.query_all(name)`, `yawl.set_signed_cookie` / `req.signed_cookie`, and the layers `RequestId`
(`req.request_id()`) and `MapResponse(f)`. The [recipes example](examples/recipes/) uses all of them.

As in Axum, a layer wraps what was added before it, and the one added last runs first.

## Typed extractors

A struct with `derive FromForm` types what a request carries; what does not fit is answered 422.

```
struct BookPath { id: Int }
struct Listing { limit: Option<Int>, author: Option<String> }
struct NewBook { title: String, year: Int }
derive FromForm for BookPath
derive FromForm for Listing
derive FromForm for NewBook

let path = BookPath.from_form(req.params)?          // /books/:id
let page = Listing.from_form(req.query)?            // ?limit=10&author=Lem
let sent = NewBook.from_form(req.json_fields()?)?   // {"title": "Solaris", "year": 1961}
```

`json_fields` takes a flat object: a member that is an array or an object is refused, `null` means absent, and
values follow the rules of forms (a number is accepted where text is expected). Use `json_body` for anything
nested. `query_int(name)` reads one optional number.

## Route groups and authentication

Build a router per group and `nest` it: prefixes join (a trailing `/` does not matter), parameters in a prefix
reach the handlers, and each group keeps its own layers.

```
var writing = yawl.router<State>()
writing.post("/books", create)
writing.route_layer(yawl.Layer<State>.Bearer(verify))   // fn verify(state: view State, token: view String) -> Option<String>

var routes = yawl.router<State>()
routes.nest("/api/v1", move writing)
routes.layer(yawl.Layer<State>.Timeout(5000))
routes.layer(yawl.Layer<State>.Trace)
```

`Bearer` answers 401 without a token `verify` accepts, and hands what it returned to the handler as
`req.subject()?`. How tokens are made is yours: the [auth example](examples/auth/) signs JWTs.

`route_with` wraps the route registered last and no other, for a deadline, a quota or a limit of its own.
`KeyRate` counts by whatever the function reads from the request:

```
fn api_key(state: view State, req: view yawl.Request) -> String { return req.header("x-api-key").unwrap_or(String.new()) }

routes.get("/report", report)
routes.route_with(yawl.Layer<State>.Timeout(500))
routes.route_with(yawl.Layer<State>.KeyRate(Shared.new(yawl.rate_limit_per_client(100, 60000)), api_key))
```

## Layer stacks and typed errors

`routes.wrap(stack)` applies several layers at once, read from the outside in, like a tower `ServiceBuilder`;
`route_wrap` leaves the fallback out.

```
routes.wrap(yawl.stack<Site>().with(yawl.Layer<Site>.Trace).with(yawl.Layer<Site>.Timeout(5000)))
```

Give your error type one `IntoResponse` and every handler returns it with `yawl.fail`:

```
enum StoreError { Missing(String), Busy }
impl yawl.IntoResponse for StoreError { fn into_response(self) -> yawl.Response { .. } }

return Err(yawl.fail(StoreError.Busy))
```

Shared state is the `S` of `yawl.app(state, routes)`: every handler and layer gets `view S`. `serve_file(path,
folder, name)` serves one file and `serve_dir` a folder.

## Composing layers

```
let admin = yawl.stack<Site>().with(yawl.Layer<Site>.Bearer(verify)).with(yawl.Layer<Site>.MapRequest(tag))
routes.wrap(yawl.stack<Site>()
  .with(yawl.Layer<Site>.Trace)
  .when(is_admin, move admin)       // fn is_admin(site: view Site, req: view yawl.Request) -> Bool
  .option(debug_header))            // Option<yawl.Layer<Site>>
```

`when` asks `check` once, as the request reaches the group, and also applies it to CORS preflights and WebSocket
handshakes (a group holding `Bearer`, `Rate`, `Validate` or `CatchPanic` guards the handshake). The OpenAPI
document does not mark conditional authentication. `append` joins two stacks.

## Parts of the state

Axum's `FromRef` substates are written as traits: a handler that only needs the database says so, and runs with any
state that has one.

```
trait HasDatabase { fn database(view self) -> String }
impl HasDatabase for Site { .. }

fn list<S: HasDatabase>(state: view S, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> { .. }

routes.get("/books", list<Site>)
```

## Uploads and server-sent events

`let form = req.multipart_form()?` separates text fields from files: `Upload.from_form(form.fields)?` types the
fields and `form.file("cover")?` gives the file (422 without it). Here the whole body is in memory, bounded by the
body limit; for large files see the next section.

```
fn ticks(site: view Site, req: view yawl.Request, out: mut server.Stream) {
  if !out.start(200, "text/event-stream") { return }
  let _ = out.send(yawl.event().name("tick").id("1").retry(3000).data("hello").encode())
  let _ = out.send(yawl.keep_alive())
}
```

`req.last_event_id()` is where a reconnecting browser left off.

## Large files

Neither direction holds the file in memory. To receive, give the server a folder for large bodies and a larger limit
for the route, and take the files with `yawl.upload`:

```
var limits = yawl.config()
limits.spool_bodies("data/incoming", 65536)          // bodies over 64 KiB go to disk as they arrive
limits.limit_body("POST", "/videos", 209715200)
let _ = yawl.serve_with(yawl.app(site, move router), 3000, move limits)

fn publish(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  var bounds = upload.limits()
  bounds.file_bytes = 209715200
  var form = upload.receive(req, "data/incoming", bounds)?
  let video = form.file("video")?
  form.keep(video, "data/videos/{new_name()}")?       // a name of yours, not `form.files.at(video).filename`
  return Ok(yawl.no_content())
}
```

`upload.receive` reads a `multipart/form-data` body piece by piece; the temporary files are removed with the form
unless `keep` moved them. `Limits` bounds each file (64 MiB), their number (10), the text fields (100) and their
bytes (1 MiB). `upload.save_body(req, path)` keeps a body of any other type. On a route whose body went to disk,
`req.body` is empty: `json_body`, `form` and `multipart_form` answer 413, and `Layer.BodyLimit` counts the real
size.

To serve, `router.serve_files("/videos", "data/videos", 1073741824)` sends the files of a folder in pieces, with
`Content-Length`, `ETag`, `Range` and a size limit; `yawl.send_file(out, req, path, max_bytes)` does it from a
`get_stream` handler that chooses the file itself. A download holds a worker while it lasts, counts against
`App.limit_open` like any stream, and only the layers that decide who gets in wrap it. A shutdown cuts downloads in
progress; the client sees it because of the length.

## Nested JSON

`yawl.typed` reads a JSON body into your own structs; each type says how it is read, and a 422 lists every
problem with its path (`author.name: is required`).

```
struct Author { name: String }
struct Book { title: String, author: Author }
impl typed.FromJson for Author { fn read(mut self, fields: mut typed.Fields) { self.name = fields.text("name") } }
impl typed.FromJson for Book {
  fn read(mut self, fields: mut typed.Fields) {
    self.title = fields.text("title")
    typed.nested(fields, "author", self.author)
  }
}

var book = Book { title: String.new(), author: Author { name: String.new() } }
typed.body(req, book)?
```

`Fields` has `text`, `int`, `flag`, `texts`, `has` and `refuse`; `nested` and `nested_list` go down a level.
Handlers still call the extractor themselves: Yerux traits cannot declare constructors and a handler value
cannot capture, so Yawl cannot build arguments from a handler's signature.

## SQL database

`import yawl.database` keeps data in an SQLite file through `std.sqlite`. Only a program that imports it needs
`libsqlite3.so.0`.

```
let db = database.open("data/app.db")?
var steps = List<String>.new()          // one statement per schema version; add at the end, never change one
steps.push(String.from("CREATE TABLE books (id INTEGER PRIMARY KEY, title TEXT NOT NULL UNIQUE)"))
database.migrate(db, steps)?            // the missing ones, in one transaction

fn add(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  var args = sqlite.args()
  args.add(sqlite.text(req.query_param("title").unwrap_or(String.new())))
  let id = site.db.insert("INSERT INTO books (title) VALUES (?)", args)?
  return Ok(yawl.status(201, yawl.text("{id}")))
}
```

`Database` holds no connection, so it goes in the state and every worker uses it. `execute`, `insert` and `query`
open one for the call; `transaction(work)` commits on `Ok` and rolls back on `Err` (inside it, `database.run` and
`database.ask`). A failed statement answers by itself: 409 for a constraint, 503 when another writer held the file
for 5 seconds, otherwise 500 with the reason printed and not sent. `database.records(rows)` is a JSON array of
objects. A call blocks its worker while it runs. See [examples/library](examples/library/).

## Behind a proxy

Every connection that comes through a proxy has the proxy's address, so `Layer.ClientRate` would give all visitors
one quota. Name the proxies, as addresses or networks:

```
var proxies = List<String>.new()
proxies.push(String.from("127.0.0.1"))
proxies.push(String.from("10.0.0.0/8"))
routes.trust_proxies(proxies)?           // on the router given to `yawl.app`
```

For a connection from one of them, `req.remote_addr()` is the last address of `X-Forwarded-For` that is not itself
one of them; what comes before it is whatever the client claimed. Name only proxies that add to that header, and no
network that visitors connect from. A connection from anywhere else keeps its own address, whatever it sends.

`yawl.serve` listens on 127.0.0.1. When the proxy is on another machine, or the application runs in a container,
`yawl.serve_at(site, "0.0.0.0", 3000, yawl.config(), server.stop_handle())` listens on every address.

## Performance and TLS

In process, one thread answers about 268 000 plain requests per second; over loopback with 64
kept connections, about 170 000. Conditions and the other cases are in [benchmarks](docs/BENCHMARKS.md).

Yawl has no HTTP/2, and its own `serve` speaks HTTP/1.1 without TLS on loopback: in production put a reverse proxy
(Caddy, nginx) in front to terminate TLS and speak HTTP/2 to browsers. Behind it, mark cookies `.secure()`, add
`Strict-Transport-Security` with `Layer.SetHeader`, and name the proxy (see Behind a proxy). For a service without a
proxy there is the experimental `serve_tls` (see Browsers, private cookies and TLS).

## Browsers, private cookies and TLS

`yawl.cors(origin)` allows the usual methods and the headers `content-type` and `authorization`. A page that sends a
header of its own, or reads one of the answer, needs it named:

    let policy = yawl.cors("https://app.example").allow_headers("content-type, x-api-key").expose_headers("x-total")
    routes.layer(yawl.Layer<State>.Cors(move policy))

`yawl.set_private_cookie(answer, yawl.cookie("cart", value), key)` sends a value the browser can neither read nor
change; `req.private_cookie("cart", key)` gets it back. The key is a secret of at least 32 bytes.

`req.host()` and `req.scheme()` build absolute links. Behind a proxy named by `trust_proxies` they come from
`X-Forwarded-Host` and `X-Forwarded-Proto`: the proxy has to set both, or remove what the client sent.

Without a proxy, `import yawl.secure` and `yawl.secure.serve_tls(app, "0.0.0.0", 8443, "cert.pem", "key.pem",
yawl.config(), server.stop_handle())`. It is experimental, needs Linux x86-64, speaks HTTP/1.1 only, and streams,
`serve_files` and WebSocket routes answer 501 there.

## OpenAPI

`routes.doc(..)` describes the route added last, and `routes.serve_openapi("/openapi.json", title, version)`
serves an OpenAPI 3.0 document of every route (but static files and itself). Paths, methods, path parameters,
and the `bearer` security of protected routes come from the router; summaries, tags, query parameters, body
fields and status codes come from `doc`, since Yerux has no field reflection to read them from your types.

```
routes.post("/books", create)
routes.doc(yawl.operation("Add a book").tag("books").field("title", "string").field("year", "integer").returns(201, "Created"))
```

`yawl.openapi(routes, title, version)` returns the same document as a `json.Value`.

## Learn

[Getting started](docs/GETTING_STARTED.md) goes from nothing to a tested JSON API; the [cookbook](docs/COOKBOOK.md)
has whole programs for the usual needs. Measured figures are in [benchmarks](docs/BENCHMARKS.md).

For a whole service, read [examples/tracker](examples/tracker/): sessions, CSRF protection, typed JSON,\nattachments, a stream of changes, metrics and OpenAPI. What may change between releases is said in\n[API stability](docs/STABILITY.md); coming from an older version, see the [migration guide](docs/MIGRATION.md).\n\n## Five-minute tour

1. In [hello](examples/hello/), run `yerux run` to call a typed route in process.
2. In [todos](examples/todos/), run `yerux run` to create and list tasks in shared state.
3. In [api](examples/api/), run `yerux test src tests` and `yerux run`: a bookshelf API with nested groups,
   typed extractors, a protected group and its OpenAPI document.
4. In [auth](examples/auth/), run `yerux run` to issue a JWT, access a protected route and read two server-sent events.
   Follow that README to start the API on loopback. [Site](examples/site/) covers browser forms and static assets.
5. In [recipes](examples/recipes/), run `yerux test src tests`: one error shape, 404 and 405, versioned groups,
   downloads, line-delimited JSON and signed cookies.

Run `bash check.sh` at the package root to test the library and run the examples.

## Metrics

`yawl.Layer<S>.Count(counted)` counts answers and their time by method, route pattern and status;
`Router.serve_metrics("/metrics", counted)` shows them in the Prometheus format. `counted` is a
`Shared.new(yawl.metrics())`. See [examples/notes](examples/notes/), which also keeps its data in a file.

Each method, route and status has a count (`http_requests_total`), the time spent
(`http_request_duration_microseconds_total`) and a latency histogram (`http_request_duration_seconds`, with buckets
at 1, 5, 10, 50, 100 and 500 ms, 1 and 5 s), so `histogram_quantile` gives percentiles.

`HEAD` is answered by the `GET` route, without a body, and a wrong method gets 405 with `Allow`.

## Panics and slow handlers

A handler should answer errors with `Err(yawl.reject(..))`, not panic. For the bugs that remain, add the panic
boundary last, so that it is the outermost layer:

```
routes.layer(yawl.Layer<Site>.CatchPanic)
```

A panic inside it is logged (method, path, request id, message and position) and answered 500; the worker and the
connection go on. `CatchPanicWith(function)` chooses the answer. It is built on `std.recover`, which is
**experimental** and needs Yerux 3.11.0 or newer. What it cannot undo:

- a `Locked` or `Mutex` held by the code that panicked stays **poisoned**: every later access panics, so those
  requests answer 500 until the process is restarted (an `RwLock` is not released at all, and they would wait);
- state outside the handler that was half changed stays half changed, and `defer` statements are skipped;
- stack overflow, out of memory and a panic inside a destructor still end the process;
- each request through the layer runs on a thread of its own (tens of microseconds, 2 MiB of stack) with a copy of
  the request;
- stream and WebSocket callbacks are not inside it: a panic there drops the connection and replaces the worker.

Without the layer a panic drops the connection and replaces the worker.

A thread cannot be stopped from outside either, so `Layer.Timeout(ms)` cannot cancel a running handler: it
answers 408 when the handler comes back late. The handler can cancel itself, because the layer gives each request a
deadline: `req.check_deadline()?` between steps returns 408 at once when time is up, `req.expired()` and
`req.remaining_ms()` ask without ending. Do this before each query or loop turn of a slow handler.

## WebSocket

```
fn echo(site: view Site, req: view yawl.Request, socket: mut websocket.Socket) {
  while socket.open() {                                   // false once closed or the server is stopping
    match socket.receive(500) {
      Text(message) => { let sent = socket.send_text(message) }
      Closed(_) => { return }
      _ => {}
    }
  }
}

routes.ws("/echo", echo)                                  // import std.websocket
```

The handler gets the request that opened the socket (parameters, query, headers, `subject()`). The `Bearer`, rate
limit, `Validate`, `FromFn`, `SameOrigin` and `CatchPanic` layers of the route guard the handshake; what a `FromFn`
changes in the request does not reach the handler. A page of another site is
refused with 403 (a browser sends your cookies with its WebSocket); `allow_socket_origin` names the others you
accept. Browsers cannot set `Authorization` on a WebSocket: for them, check a signed cookie in the handler or a
token in the first message. A request that is not a handshake gets 426.

Each open socket or stream occupies one of the server's workers. `yawl.serve` starts 64 of them (`yawl.config()`)
and lets 48 be held (`limit_open`), so that ordinary requests are still answered: one more socket is closed with
1013, one more stream gets 503. With `serve_with` or your own listener, keep that limit below `workers`. Test with `websocket.connect` against
`yawl.serve_listener` on port 0, as [examples/chat](examples/chat/) does; the in-process client only sees the
answer to the handshake.

## Coverage against Axum

Inventory: the `axum`, `axum-core`, `axum-extra`, `axum-macros` crates and the Axum examples.

| Area | Covered | Pending or not possible yet |
|---|---|---|
| Routing | methods, `HEAD` for `GET` routes, `any`, params, wildcard, `nest`, `merge`, fallbacks (404 and 405), static dir, automatic `OPTIONS`, canonical-path redirect (trailing and doubled slashes) | mounting another service, typed paths |
| Extractors | path, query (typed and repeated), form, multipart (typed fields and files), JSON (typed, nested, or tree), NDJSON, headers, cookies (plain, signed, private), bearer, basic credentials, matched path, request id, connection address, request deadline | automatic injection by handler signature (no reflection), raw byte streams |
| Responses | text, HTML, JSON, NDJSON, status, headers, cookies with attributes (`Secure`, `SameSite`, `__Host-` rules) and their removal, redirects (303/307/308), download, SSE, streamed files with ranges, headers on streams | protobuf |
| Middleware | metrics with latency histograms, layer stacks (`append`, `when`, `option`), `FromFn`, `MapRequest`, `MapResponse`, trace, timeout, body limit, CORS, rate limit (global, per client address, per request key), layers for a single route (`route_with`: deadline, quota, body limit, gzip), gzip, `ETag` with 304, secure headers preset, set header, bearer, request id, CSRF protection (`SameOrigin`), concurrency limit with load shedding, request decompression (gzip, bounded), catch-panic (`CatchPanic`), request validation (`Validate`), request header set and propagation, client address behind trusted proxies, server-side sessions (from `std.http.server`) | preempting a running handler (not in the language: a handler stops itself with `check_deadline`), retry and buffering (client-side tower layers) |
| State and errors | shared state, `Rejection`, `IntoResponse`, error shape through `MapResponse` | substates by projection (`FromRef`): a handler cannot capture one, so it names the part it needs as a trait (see Parts of the state); per-extractor custom rejections |
| Data | SQLite (`yawl.database`): migrations, bound parameters, transactions, errors as 409/503/500, rows as JSON | database servers (no client in the library), connection pool |
| Serving | WebSocket routes, threads, graceful shutdown, in-process test client | HTTP/2, TLS for streams and WebSockets (use a reverse proxy), Unix sockets, WebSocket subprotocols and extensions |
| Examples | hello, todos, REST API, JWT auth, forms and static site, recipes, persistent notes with Prometheus, WebSocket chat, issue tracker with uploads to disk, SQL library | templates, reverse proxy, OAuth |
| Docs | this reference, getting started, cookbook, benchmarks, API stability, migration | per-topic guides |

## Streaming and shutdown

`Router.get_stream(pattern, handler)` registers a streaming GET with a callback taking
`view State, view yawl.Request, mut server.Stream`. Use `start(200, "text/event-stream")` and
`event(name, data)`. Keep loops bounded and exit when `open()` or `event()` returns false.
The layers that decide who gets in wrap a streaming route too: `Bearer`, `Rate`, `ClientRate`, `KeyRate`,
`Validate`, `FromFn`, `SameOrigin`, `CatchPanic` and `When` groups of them. A refusal is answered with its headers
before the callback runs, and `req.subject()` is the one `Bearer` let in. Layers that change a body, such as
compression, do not apply. The headers of `SetHeader`, CORS and `RequestId` are in place before the callback runs,
so `out.start` sends them; `yawl.start_stream(out, req, 200, "text/event-stream")` does the same and keeps only the
last value of a header the callback set again with `out.add_header`. `MapResponse` does not reach a stream.

`yawl.serve_until(app, port, config, stop)` binds to loopback and returns after the shared
`server.Stop` is requested and active workers have finished their current requests. The auth example exposes an
authenticated stop endpoint. `Timeout` changes the status of a late buffered response after the handler
returns (see Panics and slow handlers). Automatic extractor injection is outside the package scope.

CORS preflight checks the buffered route selected by the requested method, and validates the origin
and requested header names before permitting it. Buffered 429 responses from the rate layer carry
`Retry-After` in whole seconds. Wrap the rate layer in CORS if browsers should receive CORS headers on
those responses. A `Rate` layer counts streaming requests in the same quota.

For browser requests that send cookies, use `CorsWithCredentials(cors_with_credentials("https://app.example")?)`.
The constructor accepts one exact HTTP or HTTPS origin and rejects `*`, `null`, and malformed values. Successful
responses and preflights echo that origin and include `Access-Control-Allow-Credentials: true`; the regular `Cors`
layer remains available for non-credentialed wildcard policies. More origins of yours go in one by one, each exact:
`policy.allow_origin("https://admin.example")?`.

See the [security policy](SECURITY.md) for deployment assumptions and private reporting.
