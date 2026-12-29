# Security policy

## Reporting

Report suspected vulnerabilities privately using GitHub Security Advisories.
If private reporting is unavailable, contact a maintainer privately before publishing
details. Include the version, affected surface, expected security boundary, and
impact. Keep live credentials and user data out of the report.
[Report a vulnerability](https://github.com/yerux-lang/yawl/security/advisories/new)

## Threat model

Remote clients can send arbitrary HTTP input and control their browser state.
Application code, deployment configuration and the TLS proxy are trusted. The
application owns its business authorization and any access to shared storage.

- Put `Layer.SameOrigin` on cookie-authenticated writes. GET, HEAD and OPTIONS must be read-only.
  The middleware accepts explicitly configured origins and allows clients with no browser metadata.
  Use a synchronizer token if the application needs proof beyond browser metadata. Behind TLS,
  restrict accepted Host values at the proxy. Origin comparison uses the authority and permits HTTP
  and HTTPS for that authority.
- WebSocket routes enforce the Origin allowlist and can require authentication middleware. No Origin
  means a non-browser client and does not grant authentication. The message limit starts at
  `server.Config.max_body`. Handlers must enforce per-operation authorization and bounded lifetimes.
- Signed cookies are readable. Supply independent random signing keys. For browser sessions use
  `std.http.server.SessionStore` with `Secure` enabled, rotate IDs on login, and expire server-side state.
- Limit sizes and deadlines with `serve_with` and its server configuration. The buffered JSON
  extractor parses data only. Handlers own schema validation and field-level authorization.
- Use trusted paths for general redirect helpers and read-only roots for static assets. Configure
  CORS narrowly. Rate limits in a process do not replace proxy limits.
- `Router.trust_proxies` believes `X-Forwarded-For` from the addresses named. Name only proxies that add to it, and
  no network a client can connect from: otherwise clients choose the address the rate limits count.
- `serve_at` with "0.0.0.0" or "::" is reachable from other machines, without TLS: restrict who can connect.
