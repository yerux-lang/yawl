# Benchmarks

Measured on 2026-12-11 with Yerux 2.1.2 (C backend) on a 12-thread AMD Ryzen 5 4600H laptop running Linux. Client
and server share the machine, so these figures say how Yawl compares with itself between versions, not with
another framework measured elsewhere.

## Over loopback

`bench/net`: a plain text answer, `yawl.config()` (64 workers), three seconds a case.

| Scenario | Requests/s | Median | p99 |
|---|---|---|---|
| 1 connection, kept | 25,400 | 31 us | 165 us |
| 16 connections, kept | 165,000 | 82 us | 283 us |
| 64 connections, kept | 170,000 | 330 us | 1.1 ms |
| 256 connections, kept | 121,000 | 385 us | 20 ms |
| 16 callers, a connection per request | 19,000 | 354 us | 13 ms |

With more connections than workers the server closes a connection after answering while others wait, which is
what the 256 case pays for.

## In process

`bench/`: parsing, routing, layers and handlers, one thread, no sockets.

| Scenario | Requests/s | Each |
|---|---|---|
| plain text | 268,000 | 3.7 us |
| path parameter, JSON answer, three layers | 96,000 | 10.4 us |

## Running them

```sh
cd bench && yerux lock && yerux build src/main.yx -o bench && ./bench
cd net && yerux lock && yerux build src/main.yx -o netbench && ./netbench
```
