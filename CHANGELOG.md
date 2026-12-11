# Changelog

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
