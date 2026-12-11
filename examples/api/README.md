# api

A bookshelf REST API: `/health`, a `/api/v1` group with public reads and token-protected writes, typed path,
query and JSON extractors, body limit, timeout and logging layers, and `/openapi.json`.

```sh
yerux test src tests
yerux run                                           # a tour in the process
API_TOKEN=<16 bytes or more> yerux run -- serve 3000
curl http://127.0.0.1:3000/api/v1/books?limit=5
```
