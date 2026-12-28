# Sessions

A `spark.Client` is one connection plus one Spark session. Reusing the same `Client`
across calls keeps one session open; a fresh `connect` call starts an independent one.
`with_client` opens one, hands it to your closure, and closes it when the closure returns
- reuse the same `client` parameter across calls inside that closure to keep one session.

That's enough to answer a query that depends on an earlier answer, in one session:

<<< @/../apps/bspark/main.blood#dependent{blood}

```sh
/tmp/bspark dependent "SELECT sum(id) FROM range(10)"
```

Reading 45, then asking for 45 + 1 inside the same session, prints `46` - the second query
only has an answer because it ran where the first one's result still existed.

## Session configuration

This is Spark's own session configuration, such as `spark.app.name`, read through the
`Config` RPC directly, independent of the relation tree the other pages describe. For the
gRPC channel's own settings (timeouts, TLS, private addresses), see
[Configuration](./configuration).

```sh
/tmp/bspark config spark.app.name
```
