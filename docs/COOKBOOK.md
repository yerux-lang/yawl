# Cookbook

Each recipe is a whole program with its test: copy it into `src/main.yx` of the project made in
[getting started](GETTING_STARTED.md) and run `yerux test src`. `check.sh` runs them all.

- [Path and query parameters](#path-and-query-parameters)
- [Your own error type](#your-own-error-type)
- [Protected routes](#protected-routes)
- [Sign-in with a signed cookie](#sign-in-with-a-signed-cookie)
- [Cookies with attributes, `ETag` and safe headers](#cookies-with-attributes-etag-and-safe-headers)
- [Server-side sessions and CSRF](#server-side-sessions-and-csrf)
- [Calls from a browser: CORS and a rate limit](#calls-from-a-browser-cors-and-a-rate-limit)
- [Server-sent events](#server-sent-events)
- [Metrics for Prometheus](#metrics-for-prometheus)
- [WebSocket](#websocket)

## Path and query parameters

```yerux
import yawl
import yawl.testing
import std.validation

struct Site {}
struct Item { id: Int }
struct Page { limit: Option<Int>, tag: Option<String> }
derive FromForm for Item
derive FromForm for Page

fn show(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  let item = Item.from_form(req.params)?      // from the path
  let page = Page.from_form(req.query)?       // from ?limit=..&tag=..
  let limit = page.limit.unwrap_or(10)
  return Ok(yawl.text("item {item.id}, limit {limit}"))
}

fn application() -> yawl.App<Site> {
  var routes = yawl.router<Site>()
  routes.get("/items/:id", show)
  return yawl.app(Site {}, move routes)
}

test "typed parameters" {
  let client = testing.client(application())
  assert(client.get("/items/7?limit=3").body.eq("item 7, limit 3"))
  assert(client.get("/items/7").body.eq("item 7, limit 10"))
  assert(client.get("/items/seven").status == 422)
  assert(client.get("/items/7?limit=many").status == 422)
}

fn main() { let _ = yawl.serve(application(), 3000) }
```

## Your own error type

Say once how each failure is answered; handlers return `Err(yawl.fail(..))`.

```yerux
import yawl
import yawl.testing

struct Site {}

enum StoreError { Missing, Busy }

impl yawl.IntoResponse for StoreError {
  fn into_response(self) -> yawl.Response {
    match self {
      Missing => { return yawl.status(404, yawl.text("no such thing")) }
      Busy => { return yawl.status(503, yawl.text("try again")) }
    }
  }
}

fn show(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  if req.param_int("id")? == 0 { return Err(yawl.fail(StoreError.Busy)) }
  return Err(yawl.fail(StoreError.Missing))
}

fn application() -> yawl.App<Site> {
  var routes = yawl.router<Site>()
  routes.get("/things/:id", show)
  return yawl.app(Site {}, move routes)
}

test "one answer per failure" {
  let client = testing.client(application())
  assert(client.get("/things/0").status == 503)
  assert(client.get("/things/1").status == 404)
}

fn main() { let _ = yawl.serve(application(), 3000) }
```

## Protected routes

`Bearer` guards the routes of one group; `verify` answers who the token belongs to.

```yerux
import yawl
import yawl.testing

struct Site { token: String }

fn verify(site: view Site, token: view String) -> Option<String> {
  if token.eq(site.token) { return Some(String.from("admin")) }
  return None
}

fn secret(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  return Ok(yawl.text("hello, {req.subject()?}"))
}

fn open(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  return Ok(yawl.text("anyone"))
}

fn application(token: String) -> yawl.App<Site> {
  var private = yawl.router<Site>()
  private.get("/secret", secret)
  private.route_layer(yawl.Layer<Site>.Bearer(verify))
  var routes = yawl.router<Site>()
  routes.get("/", open)
  routes.nest("/admin", move private)
  return yawl.app(Site { token: move token }, move routes)
}

test "only with the token" {
  let client = testing.client(application(String.from("t0k")))
  assert(client.get("/").status == 200)
  assert(client.get("/admin/secret").status == 401)
  var headers = List<String>.new()
  headers.push(String.from("Authorization: Bearer t0k"))
  assert(client.send("GET", "/admin/secret", headers, "").body.eq("hello, admin"))
}

fn main() {
  // read it from the environment in a real service
  let _ = yawl.serve(application(String.from("change me")), 3000)
}
```

## Sign-in with a signed cookie

The visitor can read the cookie but not change it (it is signed with HMAC-SHA-256, not encrypted: do not put
secrets in it, and Yerux's `std.crypto` has no authenticated encryption to make a private cookie). Keep the key out of the source, and check the password before
signing (`crypto.verify_password` in `std.crypto`).

```yerux
import yawl
import yawl.testing

struct Site { key: String }

fn sign_in(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  var answer = yawl.no_content()
  if !yawl.set_signed_cookie(answer, "user", req.param("name")?, site.key) {
    return Err(yawl.reject(400, "that name cannot be kept in a cookie"))
  }
  return Ok(move answer)
}

fn me(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  match req.signed_cookie("user", site.key) {
    Some(user) => { return Ok(yawl.text(user)) }
    None => { return Err(yawl.reject(401, "not signed in")) }
  }
}

fn application() -> yawl.App<Site> {
  var routes = yawl.router<Site>()
  routes.post("/session/:name", sign_in)
  routes.get("/me", me)
  return yawl.app(Site { key: String.from("replace with 32 random bytes") }, move routes)
}

test "the cookie signs the visitor in" {
  let client = testing.client(application())
  assert(client.get("/me").status == 401)
  let none = List<String>.new()
  let answer = client.send("POST", "/session/ana", none, "")
  let cookie = testing.header(answer, "Set-Cookie")
  var headers = List<String>.new()
  headers.push("Cookie: {cookie.slice(0, cookie.find(";"))}")
  assert(client.send("GET", "/me", headers, "").body.eq("ana"))
  var forged = List<String>.new()
  forged.push(String.from("Cookie: user=root"))
  assert(client.send("GET", "/me", forged, "").status == 401)
}

fn main() { let _ = yawl.serve(application(), 3000) }
```

## Cookies with attributes, `ETag` and safe headers

`yawl.cookie(name, value)` starts with `Path=/`, `HttpOnly` and `SameSite=Lax`; `.secure()`, `.max_age(s)`,
`.domain(d)`, `.same_site(m)` and `.script_readable()` change that. `set_cookie` returns false, and adds nothing, for a
name, value or attribute that could not be sent safely (a `;` or a line break), for `SameSite=None` or a `__Secure-`
name without `secure`, and for a `__Host-` name that is not secure, rooted and host-only. The test client
remembers cookies when you ask (`keep_cookies`), so a test can follow a whole sign-in.

```yerux
import yawl
import yawl.testing

struct Site {}

fn sign_in(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  var answer = yawl.no_content()
  if !yawl.set_cookie(answer, yawl.cookie("sid", "7f3a").max_age(3600)) { return Err(yawl.reject(500, "cookie")) }
  return Ok(move answer)
}

fn sign_out(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  var answer = yawl.no_content()
  let _ = yawl.clear_cookie(answer, yawl.cookie("sid", ""))
  return Ok(move answer)
}

fn me(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  match req.cookie("sid") {
    Some(id) => { return Ok(yawl.text("session {id}")) }
    None => { return Err(yawl.reject(401, "not signed in")) }
  }
}

fn page(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  return Ok(yawl.html("<h1>Home</h1>"))
}

fn application() -> yawl.App<Site> {
  var routes = yawl.router<Site>()
  routes.post("/session", sign_in)
  routes.delete("/session", sign_out)
  routes.get("/me", me)
  routes.get("/", page)
  // `ETag` hashes the body and answers 304 when the browser already has it; it sits inside `Gzip`
  routes.wrap(yawl.secure_headers<Site>().with(yawl.Layer<Site>.Gzip).with(yawl.Layer<Site>.ETag))
  return yawl.app(Site {}, move routes)
}

test "a session in the jar, a 304 for an unchanged page" {
  let client = testing.client(application()).keep_cookies()
  assert(client.get("/me").status == 401)
  let none = List<String>.new()
  assert(client.send("POST", "/session", none, "").status == 204)
  assert(client.get("/me").body.eq("session 7f3a"))
  assert(client.delete("/session").status == 204)
  assert(client.get("/me").status == 401)

  let first = client.get("/")
  assert(testing.header(first, "X-Frame-Options").eq("DENY"))
  var again = List<String>.new()
  again.push("If-None-Match: {testing.header(first, "ETag")}")
  assert(client.send("GET", "/", again, "").status == 304)
}

fn main() { let _ = yawl.serve(application(), 3000) }
```

`Layer.Timeout` also gives the request a deadline: a slow handler calls `req.check_deadline()?` between its steps and
ends with 408 once the time is up. `req.basic_auth()?` reads `Authorization: Basic` (401 with a challenge);
`Layer.ClientRate(Shared.new(yawl.rate_limit_per_client(60, 60000)))` gives each client address its own quota.

## Server-side sessions and CSRF

The standard library keeps the sessions (`server.session_store`): the cookie carries only a signed id, so signing
out really ends the session. `SameOrigin` refuses the forms another site would post with the visitor's cookie.
Sessions live in memory, in one process.

```yerux
import yawl
import yawl.testing
import std.http.server

struct Site { sessions: server.SessionStore }

fn sign_in(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  // check a password here (`crypto.verify_password`)
  let name = req.param("name")?
  var answer = yawl.no_content()
  match site.sessions.create(answer) {
    Some(id) => { let stored = site.sessions.set(id, "user", name) }
    None => { return Err(yawl.reject(503, "too many sessions")) }
  }
  return Ok(move answer)
}

fn me(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  let raw = req.raw()
  match site.sessions.id(raw) {
    Some(id) => {
      match site.sessions.get(id, "user") {
        Some(user) => { return Ok(yawl.text(user)) }
        None => {}
      }
    }
    None => {}
  }
  return Err(yawl.reject(401, "not signed in"))
}

fn sign_out(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  var answer = yawl.no_content()
  let raw = req.raw()
  match site.sessions.id(raw) {
    Some(id) => { site.sessions.destroy(id, answer) }
    None => {}
  }
  return Ok(move answer)
}

fn application(key: view String) -> yawl.App<Site> {
  let config = server.session_config()
  let sessions = server.session_store(key, config).unwrap()
  var routes = yawl.router<Site>()
  routes.post("/session/:name", sign_in)
  routes.get("/me", me)
  routes.post("/sign-out", sign_out)
  routes.layer(yawl.Layer<Site>.SameOrigin(List<String>.new()))
  return yawl.app(Site { sessions: move sessions }, move routes)
}

fn cookie_of(answer: view server.Response) -> List<String> {
  let line = testing.header(answer, "Set-Cookie")
  var headers = List<String>.new()
  headers.push("Cookie: {line.slice(0, line.find(";"))}")
  return move headers
}

test "sign in, sign out, and no forms from elsewhere" {
  let client = testing.client(application("replace with 32 random bytes or more"))
  let none = List<String>.new()
  let entered = client.send("POST", "/session/ana", none, "")
  let cookie = cookie_of(entered)
  assert(client.send("GET", "/me", cookie, "").body.eq("ana"))
  var foreign = cookie_of(entered)
  foreign.push(String.from("Origin: https://evil.example"))
  assert(client.send("POST", "/sign-out", foreign, "").status == 403)
  assert(client.send("GET", "/me", cookie, "").status == 200)
  assert(client.send("POST", "/sign-out", cookie, "").status == 204)
  assert(client.send("GET", "/me", cookie, "").status == 401)
}

fn main() { let _ = yawl.serve(application("replace with 32 random bytes or more"), 3000) }
```

## Calls from a browser: CORS and a rate limit

When the browser must send cookies, replace the `Cors` layer with
`CorsWithCredentials(yawl.cors_with_credentials("https://app.example")?)`. It accepts only one exact HTTP(S)
origin; wildcard and opaque origins are rejected.

```yerux
import yawl
import yawl.testing

struct Site {}

fn data(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  return Ok(yawl.text("42"))
}

fn application() -> yawl.App<Site> {
  var routes = yawl.router<Site>()
  routes.get("/data", data)
  let limit = Shared.new(yawl.rate_limit(2, 60000))        // two requests a minute, for everyone together
  routes.layer(yawl.Layer<Site>.Rate(move limit))
  routes.layer(yawl.Layer<Site>.Cors(yawl.cors("https://app.example")))
  return yawl.app(Site {}, move routes)
}

test "the third request waits" {
  let client = testing.client(application())
  var headers = List<String>.new()
  headers.push(String.from("Origin: https://app.example"))
  let first = client.send("GET", "/data", headers, "")
  assert(testing.header(first, "Access-Control-Allow-Origin").eq("https://app.example"))
  assert(client.get("/data").status == 200)
  assert(client.get("/data").status == 429)
}

fn main() { let _ = yawl.serve(application(), 3000) }
```

## Limits for a public service

```yerux
import yawl
import yawl.testing
import std.compress

struct Site {}

fn upload(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  return Ok(yawl.text("{req.body.len()} bytes from {req.remote_addr().unwrap_or("a test")}"))
}

fn application() -> yawl.App<Site> {
  var routes = yawl.router<Site>()
  routes.post("/upload", upload)
  routes.redirect_trailing_slash()  // `/upload/` and `//upload` are sent to `/upload` with a 308
  routes.auto_options()              // OPTIONS answers 204 with Allow
  let busy = Shared.new(yawl.concurrency_limit(32))   // the 33rd request in progress gets 503
  routes.wrap(yawl.stack<Site>()
    .with(yawl.Layer<Site>.Concurrency(move busy))
    .with(yawl.Layer<Site>.BodyLimit(65536))
    .with(yawl.Layer<Site>.Decompress(65536)))        // a gzip body is read, up to 64 KiB once inflated
  return yawl.app(Site {}, move routes)
}

test "gzip bodies are read and the slash is redirected" {
  let client = testing.client(application())
  var headers = List<String>.new()
  headers.push("Content-Encoding: gzip")
  let sent = client.send("POST", "/upload", headers, compress.gzip("hello hello hello"))
  assert(sent.body.eq("17 bytes from a test"))
  assert(client.send("POST", "/upload/", List<String>.new(), "x").status == 308)
}

fn main() { let _ = yawl.serve(application(), 3000) }
```

`BodyLimit` sees the body as it arrives, `Decompress` bounds what it becomes. Give both the same number, and set the
server's own limit (`yawl.config().max_body`) as the first defence.

## Surviving a panic

```
routes.layer(yawl.Layer<Site>.CatchPanic)        // add it last: the outermost layer
```

or choose the answer (this needs `import std.recover`):

```
fn broke(site: view Site, req: view yawl.Request, info: view recover.PanicInfo) -> yawl.Response {
  return yawl.status(500, yawl.text("something broke, id {req.request_id()}"))
}

routes.layer(yawl.Layer<Site>.CatchPanicWith(broke))
```

Do not send `info.message` to clients. A `Locked` held when the panic happened stays poisoned, so keep the code
inside `with` short and free of anything that can fail (indexing, division, `unwrap`): compute first, then lock.

## Checking and setting request headers

`Validate(check)` runs the rest of the chain only when `check` returns `Ok(true)`; its `Err(yawl.reject(..))` is the
answer. `SetRequestHeader(name, value)` replaces what the client sent, and `PropagateHeader("X-Trace-Id")` copies a
request header into the answer.

## Metrics for Prometheus

Counts and a latency histogram by method, route pattern and status. In Prometheus,
`histogram_quantile(0.99, rate(http_request_duration_seconds_bucket[5m]))` is the 99th percentile.

```yerux
import yawl
import yawl.testing
import std.text

struct Site {}

fn hello(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  return Ok(yawl.text("hello"))
}

fn application() -> yawl.App<Site> {
  let counted = Shared.new(yawl.metrics())
  var routes = yawl.router<Site>()
  routes.get("/hello", hello)
  routes.route_layer(yawl.Layer<Site>.Count(counted.clone()))   // the routes added so far
  routes.serve_metrics("/metrics", move counted)                // keep it away from the public
  return yawl.app(Site {}, move routes)
}

test "answers are counted" {
  let client = testing.client(application())
  assert(client.get("/hello").status == 200)
  let shown = client.get("/metrics")
  assert(text.contains(shown.body, "http_requests_total{{method=\"GET\",route=\"/hello\",status=\"200\"}} 1"))
  assert(text.contains(shown.body, "http_request_duration_seconds_count"))
}

fn main() { let _ = yawl.serve(application(), 3000) }
```

## Server-sent events

The handler runs on a worker while the visitor stays: keep the loop bounded.

```yerux
import yawl
import yawl.testing
import std.http.server
import std.io

struct Site {}

fn clock(site: view Site, req: view yawl.Request, out: mut server.Stream) {
  if !out.start(200, "text/event-stream") { return }
  for second in 0..60 {
    if !out.event("tick", "{second}") { return }
    io.sleep_ms(1000)
  }
}

fn application() -> yawl.App<Site> {
  var routes = yawl.router<Site>()
  routes.get_stream("/clock", clock)
  return yawl.app(Site {}, move routes)
}

test "the route exists" {
  let client = testing.client(application())
  assert(client.get("/nothing").status == 404)
}

fn main() { let _ = yawl.serve(application(), 3000) }   // curl -N http://127.0.0.1:3000/clock
```

## WebSocket

`receive` waits for as long as it is told, so the loop
notices when the server stops. [examples/chat](../examples/chat/) has rooms and a test over a real socket.

```yerux
import yawl
import yawl.testing
import std.websocket

struct Site {}

fn echo(site: view Site, req: view yawl.Request, socket: mut websocket.Socket) {
  while socket.open() {
    match socket.receive(500) {
      Text(message) => { let sent = socket.send_text(message) }
      Closed(_) => { return }
      _ => {}
    }
  }
}

fn application() -> yawl.App<Site> {
  var routes = yawl.router<Site>()
  routes.ws("/echo", echo)
  return yawl.app(Site {}, move routes)
}

test "without a handshake the route asks for one" {
  let client = testing.client(application())
  assert(client.get("/echo").status == 426)
}

fn main() { let _ = yawl.serve(application(), 3000) }
```
