# notes

Notes kept in a file with `std.kv`, one writer at a time (a semaphore: lock closures may not touch files), and request counters in the
Prometheus format at `/metrics`.

```sh
yerux test src tests
yerux run src/main.yx -- serve 8000 notes.kv
curl -X PUT --data 'water the plants' http://127.0.0.1:8000/notes/today
curl http://127.0.0.1:8000/metrics
```
