# Sessions

A `spark.Client` is one connection plus one Spark session. Reusing the same `Client`
across calls keeps one session open; a fresh `connect` call starts an independent one.
`with_client` opens one, hands it to your closure, and closes it when the closure returns
- reuse the same `client` parameter across calls inside that closure to keep one session.

That's enough to answer a query that depends on an earlier answer, in one session:

<<< @/../apps/bspark/main.blood#dependent{blood}

```sh
./bspark dependent "SELECT sum(id) FROM range(10)"
```

The client reads 45 and uses it to build the next query, which returns `46`.
The number lives in Blood. Both queries use the same Spark session because
they share the same client. This does not guarantee a consistent snapshot.

If the second query fails, the command reports the error without printing
the first value. The helper attempts to release the session on either path.
The integration test checks session IDs and close events in the server log.

## Session configuration

This is Spark's own session configuration, such as `spark.app.name`, read through the
`Config` RPC directly, independent of the relation tree the other pages describe. For the
gRPC channel's own settings (timeouts, TLS, private addresses), see
[Configuration](./configuration).

```sh
./bspark config spark.app.name
```

Use `client.config_get("spark.app.name")?` inside `with_client` to read a
setting from the same session as your query. The standalone
`spark.config_get(host, port, key)?` opens and releases its own session.

## Handling failures

If you previously matched only `spark.Failure.Query(message)`, update that
match when upgrading. Each variant carries a string. Use `e.message()` for
a stage and description, or match the stage to decide what to do.

| Variant | What happened |
| --- | --- |
| `Input` | Local validation, reading a file or building a literal relation failed. |
| `Connect` | Session setup or opening the channel failed. |
| `Query` | A Spark request or response stream failed, including a rejected plan or a lost connection. |
| `Decode` | Arrow decoding failed or the result had the wrong shape or type. |
| `Limit` | The result exceeded 100 rows or 1 MiB of cumulative Arrow IPC data. |
| `Release` | The body succeeded but Spark did not confirm session release. |

`with_client` attempts release once and closes the channel even if release
fails. If both the body and release fail, the original error wins. That
includes your own decoder errors from `collect_as`. When managing a client
manually, use `Client.close_quiet` only if you intend to discard cleanup errors.

Only transient connection attempts are retried. A lost response leaves the
server outcome uncertain. The client never replays a query or a release.
