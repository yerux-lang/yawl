# Benchmarks

| Program | What it measures |
|---|---|
| `bench/` (`src/main.yx`) | parsing, routing, layers and handlers, in process |
| `bench/net/` | the server over loopback: kept connections and a connection per request |

```
cd bench/net && yerux lock && yerux build src/main.yx -o netbench && ./netbench
```

A run of `bench/net` on a 12-thread Linux desktop, with the server and the clients on the same machine, a plain
text answer, `yawl.config()` (64 workers) and a Yerux built from source after 2.1.0:

| Scenario | Requests/s | Median | p99 |
|---|---|---|---|
| 1 connection, kept | 26,500 | 30 us | 136 us |
| 16 connections, kept | 69,800 | 200 us | 579 us |
| 64 connections, kept | 67,600 | 927 us | 2.7 ms |
| 256 connections, kept | 61,300 | 5.1 ms | 8.8 ms |
| 16 callers, a connection per request | 32,000 | 302 us | 6.7 ms |

With more connections than workers, the server closes a connection after answering while others wait, so the
256 case reconnects often. With 2.1.0, idle kept connections can also hold every worker for 5 s, and a burst of
more than 128 connections waits 1 to 3 s: both are fixed in the language after that release. These figures are not comparable with those of another benchmark.
