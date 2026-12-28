# Getting started

From nothing to a tested JSON API. You need Linux and Yerux 3.11.0 or newer.

## 1. Install Yerux and Yawl

```sh
curl -fsSL https://raw.githubusercontent.com/yerux-lang/yerux/main/install.sh | sh
git clone https://github.com/yerux-lang/yawl
mkdir -p notes/src
```

Put this in `notes/yerux.toml`, next to the clone:

```toml
[package]
name = "notes"
version = "0.1.0"

[dependencies]
yawl = { path = "../yawl" }
```

## 2. A first route

`notes/src/main.yx`:

```yerux
import yawl
import yawl.testing

struct Site {}

fn hello(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  return Ok(yawl.text("Hello, {req.param("name")?}!"))
}

fn application() -> yawl.App<Site> {
  var routes = yawl.router<Site>()
  routes.get("/hello/:name", hello)
  return yawl.app(Site {}, move routes)
}

test "greets by name" {
  let client = testing.client(application())
  let answer = client.get("/hello/Ana")
  assert(answer.status == 200)
  assert(answer.body.eq("Hello, Ana!"))
}

fn main() {
  let _ = yawl.serve(application(), 3000)
}
```

```sh
cd notes
yerux lock                  # once, and after changing dependencies
yerux test src              # the test asks the application in the process, without a port
yerux run src/main.yx       # then: curl http://127.0.0.1:3000/hello/Ana
```

A handler gets the application's state (`view Site`) and the request, and returns a response or a rejection.
The `?` after `req.param` sends the rejection when there is no such value.

## 3. State and JSON

The state is the value given to `yawl.app`. Every worker shares it, so what changes goes inside `Locked` (or
`Atomic`). A `derive FromForm` struct says what a body must carry; anything else is answered 422.

```yerux
import yawl
import yawl.testing
import std.json
import std.validation

struct Site { notes: Locked<List<String>> }

struct NewNote { text: String }
derive FromForm for NewNote

fn list(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  let found = site.notes.with(|notes| {
    var out = List<json.Value>.new()
    for i in 0..notes.len() { out.push(json.Value.Str(notes.at(i).clone())) }
    return json.Value.Arr(move out)
  })
  return Ok(yawl.json_response(found))
}

fn add(site: view Site, req: mut yawl.Request) -> Result<yawl.Response, yawl.Rejection> {
  let sent = NewNote.from_form(req.json_fields()?)?
  if sent.text.is_empty() { return Err(yawl.reject_json(422, "text is empty")) }
  site.notes.with(|notes| { notes.push(sent.text.clone()) })
  return Ok(yawl.empty(201))
}

fn application() -> yawl.App<Site> {
  var routes = yawl.router<Site>()
  routes.get("/notes", list)
  routes.post("/notes", add)
  routes.layer(yawl.Layer<Site>.Trace)
  return yawl.app(Site { notes: Locked.new(List<String>.new()) }, move routes)
}

test "a note is kept" {
  let client = testing.client(application())
  var note = json.record()
  note.put_str("text", "buy bread")
  assert(client.post_json("/notes", note.value()).status == 201)
  assert(client.get("/notes").body.eq("[\"buy bread\"]"))
  assert(client.post_form("/notes", "text=no").status == 415)
}

fn main() {
  let _ = yawl.serve(application(), 3000)
}
```

## 4. Before going public

- Yawl listens on 127.0.0.1 and has no TLS: put a reverse proxy in front.
- The notes above live in memory; see [examples/notes](../examples/notes/) for a file store and metrics.
- `Timeout`, `BodyLimit`, `Decompress`, `Concurrency` and `Rate` layers bound what one client can ask for.

Next: the [cookbook](COOKBOOK.md).
