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
/tmp/bspark config spark.app.name
```
