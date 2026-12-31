# Migrating to 1.0

From 0.9.1 there is nothing to change. From an earlier 0.x, no public function, method or type has been removed or
had its signature changed since 0.1.0; what follows is behaviour that changed on the way.

## Before anything

Use Yerux 3.13.0 or newer: large files need `Config.spool_bodies` of `std.http.server`.

## Changes of behaviour

| Since | What changed | What to do |
|---|---|---|
| 0.2 | CORS preflights are validated; rate-limited answers carry `Retry-After` | list the origins, methods and headers you accept |
| 0.2 | `nest` ignores a trailing slash in the prefix | nothing |
| 0.7 | `yawl.serve` starts 64 workers, and open streams and WebSockets are limited to 48 | if you need more, use `serve_with` and `App.limit_open` |
| 0.9.1 | `Layer.SameOrigin` and WebSocket upgrades refuse duplicate or contradictory origin metadata | nothing for a browser |
| 1.2.1 | the layers that decide who gets in run on streaming routes, and `FromFn` and `SameOrigin` on WebSocket handshakes (security) | remove checks repeated in stream callbacks; name socket origins in `SameOrigin` too |
| 1.3.0 | needs Yerux 3.11.0; streams send the headers of the layers with a plain `out.start` too | nothing |
| 1.4.0 | needs Yerux 3.13.0; large uploads and downloads without the memory, trusted proxies, several credentialed origins | nothing |
| 1.5.0 | SQLite in the application (`yawl.database`): migrations, transactions and HTTP errors | nothing |
| 1.6.0 | CORS settings, private cookies, deflate, `req.all_headers` and `req.all_params` | nothing |
| 1.7.0 | a panic in a stream or socket handler no longer keeps its worker slot | nothing |
| 1.8.0 | REST resources, `Router.on`, content negotiation, streaming a reader, `yawl.protobuf` | nothing |
| 1.9.0 | brotli and zstd answers, header logging with secrets hidden, typed headers | nothing |

## New enum variants

`Layer` gained variants (`Bearer`, `RequestId`, `MapResponse`, `Count`, `SameOrigin`, `CatchPanic`,
`CatchPanicWith`, `Validate`, `SetRequestHeader`, `PropagateHeader`). Only code that matches on
every variant of it notices.

## Worth adopting

- `Layer.CatchPanic` as the outermost layer ([cookbook](COOKBOOK.md#surviving-a-panic)).
- `Layer.SameOrigin` on routes that trust a cookie.
- `Layer.Count` and `serve_metrics`: latency histograms.
- The sessions of `std.http.server` ([cookbook](COOKBOOK.md#server-side-sessions-and-csrf)).
