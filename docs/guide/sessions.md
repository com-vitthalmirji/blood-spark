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
bspark dependent "SELECT sum(id) FROM range(10)"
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
bspark config spark.app.name
```

Inside `with_client`, use `client.config_get("spark.app.name")?` to read a setting from
the same session as your query. The standalone
`spark.config_get(host, port, key)?` opens and releases its own session.

The sections below describe [the source checkout](./installation#build-from-source)
with Blood 0.0.30. The released v0.3.0 client predates the long-job changes.

## When a read succeeds

Each read asks Spark for a reattachable operation. Blood waits for both
`ResultComplete` and a successful end to the gRPC stream before returning rows.
A missing marker or a late error fails the whole read. Servers must support
reattachable execution.

Blood closes the stream and asks Spark to release the operation on success or
failure. This costs one extra request per read. A lost connection can prevent
Spark from receiving the release. The original read error takes precedence.

Each Arrow reply must match its declared row count and any supplied starting
offset. Fragmented batches are unsupported. The client checks the operation and
session IDs and remembers the first nonempty server session ID. If the session
changes or a known server ID disappears, the client closes the channel and skips
remote cleanup to avoid touching a different session. Open a fresh client and
restore any session settings before continuing.

## Long jobs and time limits

A read or a write has no time limit of its own. How long it takes depends on your
data, so you decide when to stop waiting:

```blood
let totals = client.within(std.time.seconds(300)) { c =>
    orders.collect(mut c)?
}
```

The limit counts from that point and covers everything in the block. If you nest
blocks, the earliest limit wins. When it passes, a read fails with `Failure.Limit`,
which names the limit. The client asks Spark to stop, and you can keep using the
session. The exception is a limit that passes halfway through sending a large request,
which closes the connection. A write reports an unknown outcome, because it may still
run or may already have finished.
If the limit passed before the write was sent, the write is reported as invalid instead.

Behind this, no single wait lasts longer than 30 seconds:

| What happens | What the client does |
| --- | --- |
| Spark ends a stream before the result is complete. | Continues the same operation after the last reply it accepted. |
| Nothing completes for 30 seconds. | Sends a small settings request. If Spark answers, it continues the same operation. |
| Spark does not answer that request within 30 seconds. | Fails with `Spark stopped answering` and skips cleanup on that connection. |
| Spark ends six streams in a row at once with nothing new. | Fails with `missing ResultComplete`. |

Continuing never submits the plan again, so it is safe for writes. A lost connection is
not reopened. The read then fails, and a write reports an unknown outcome.

Settings and schema requests still have 30 seconds to answer. `within` can shorten that
but not extend it. Cleanup has its own 30 seconds after a limit passes.

## Handling failures

Each `spark.Failure` variant carries a message. Use `e.message()` for a readable stage and
description, or match the variant to decide what to do.

| Variant | What happened |
| --- | --- |
| `Input` | Local validation, reading a file or building a literal relation failed. |
| `Connect` | Session setup or opening the channel failed. |
| `Query` | A Spark request or response stream failed, including a rejected plan or a lost connection. Carries a [`QueryError`](#acting-on-a-spark-error). |
| `Decode` | Arrow decoding failed or the result had the wrong shape or type. |
| `Limit` | The result exceeded 100 rows or 1 MiB of cumulative Arrow IPC data, or the time given to `within` passed. |
| `Release` | Spark did not confirm operation or session release after success. |

### Acting on a Spark error

Spark names most of its errors. Use the name to decide what to do, because the text
changes between Spark versions. This treats a missing path as no rows and passes every
other failure on:

```blood
let rows = try { spark.read_parquet([path]).collect(mut client)? } catch {
    spark.Failure.Query(e) if e.kind() == .MissingPath => [],
    _ => ?,
}
```

| Part | Example | When it is absent |
| --- | --- | --- |
| `message` | Text for people. It can contain your data. | Never |
| `error_class` | `UNRESOLVED_COLUMN.WITH_SUGGESTION` | Spark did not send it, or the client found the problem itself. |
| `sql_state` | `42703` | The same. |

`kind()` covers the errors you are most likely to handle: `MissingColumn`, `MissingTable`,
`MissingPath`, `PathExists` and `Syntax`. Everything else is `Other`, and `error_class` still
has its name.

Spark also sends the values that went into the message. The client does not keep them. For
queries with [bound values](./queries#bind-values-and-inspect-a-plan) the text is replaced, and the class and
SQLSTATE stay available.

`with_client` attempts release once and closes the channel even if release fails. If both
the body and release fail, the original error wins, including decoder errors from
`collect_as`. When managing a client manually, use `Client.close_quiet` only if you
intend to discard cleanup errors.

Only transient connection attempts are retried. A lost response leaves the server outcome
uncertain, so the client never replays a query or a release.
