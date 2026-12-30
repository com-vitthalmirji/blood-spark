---
title: Sessions
description: Reuse Spark sessions, read session configuration and handle client failures.
---

# Sessions

A `spark.Client` is one connection plus one Spark session. Reuse the same `client` inside
`with_client` to keep one session open; a fresh `connect` starts an independent one.
`with_client` opens the session, hands it to your closure and closes it when the closure
returns.

That is enough to answer a query that depends on an earlier answer in one session:

<<< @/../apps/bspark/main.blood#dependent{blood}

```sh
./bspark dependent "SELECT sum(id) FROM range(10)"
```

The client reads `45` and uses it to build the next query, which returns `46`. Both
queries share the same Spark session, but that does not guarantee a consistent snapshot.

If the second query fails, the command reports the error without printing the first
value. The helper attempts to release the session on either path. The integration test
checks session IDs and close events in the server log.

## Session configuration

Read Spark's own session configuration, such as `spark.app.name`, through the `Config`
RPC. This is independent of the query plan. For connection settings (timeouts, TLS and
private addresses), see [Configuration](./configuration).

```sh
./bspark config spark.app.name
```

Inside `with_client`, use `client.config_get("spark.app.name")?` to read a setting from
the same session as your query. The standalone
`spark.config_get(host, port, key)?` opens and releases its own session.

## When a read succeeds

Each read asks Spark for a reattachable operation. Blood waits for both
`ResultComplete` and a successful end to the gRPC stream before returning rows.
An early end, a missing marker or a late error fails the whole read. The client
does not resume interrupted streams. Servers must support reattachable execution.

Blood closes the stream and asks Spark to release the operation on success or
failure. This costs one extra request per read. A lost connection can prevent
Spark from receiving the release. The original read error takes precedence.

Each Arrow reply must match its declared row count and any supplied starting
offset. Fragmented batches are unsupported. The client checks the operation and
session IDs and remembers the first nonempty server session ID. If the session
changes or a known server ID disappears, the client closes the channel and skips
remote cleanup to avoid touching a different session. Open a fresh client and
restore any session settings before continuing.

## Handling failures

Each `spark.Failure` variant carries a message. Use `e.message()` for a readable stage and
description, or match the variant to decide what to do.

| Variant | What happened |
| --- | --- |
| `Input` | Local validation, reading a file or building a literal relation failed. |
| `Connect` | Session setup or opening the channel failed. |
| `Query` | A Spark request or response stream failed, including a rejected plan or a lost connection. |
| `Decode` | Arrow decoding failed or the result had the wrong shape or type. |
| `Limit` | The result exceeded 100 rows or 1 MiB of cumulative Arrow IPC data. |
| `Release` | Spark did not confirm operation or session release after success. |

`with_client` attempts release once and closes the channel even if release fails. If both
the body and release fail, the original error wins, including decoder errors from
`collect_as`. When managing a client manually, use `Client.close_quiet` only if you
intend to discard cleanup errors.

Only transient connection attempts are retried. A lost response leaves the server outcome
uncertain, so the client never replays a query or a release.
