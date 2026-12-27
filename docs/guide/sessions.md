# Sessions

## The problem with one connection per query

Treat every query as independent and the obvious approach is to open a connection, run it,
close it, every time - the way a stateless HTTP call usually works. That breaks down the
moment one query's answer feeds the next one: there's no "previous result" to refer to if
the session it lived in has already been released. Dependent queries need the same session,
not just the same server.

## One Client, one session

A `spark.Client` is just one `grpc.Channel` plus one session id. There's no separate session
type to learn: reusing the same `Client` across calls keeps one Spark session open, and a
fresh `connect` call starts an independent one. No subprocess is involved either way.
`with_client` opens one, hands it to your closure, and closes it when the closure returns -
reuse the same `client` parameter across calls inside that closure for one session, same as
reusing a `Client` you opened yourself.

That's enough to answer a query that depends on an earlier answer, in one session:

<<< @/../apps/bspark/main.blood#dependent{blood}

```sh
/tmp/bspark dependent "SELECT sum(id) FROM range(10)"
```

## What this proves

Reading 45, then asking for 45 + 1 inside the same session, prints `46` - the second query
only has an answer because it ran where the first one's result still existed.
`Client.close` sends `ReleaseSession` to the server before closing the channel; if the
release itself fails, that failure is reported, but the channel closes either way, so the
connection never leaks waiting for a reply that isn't coming. `with_client` calls
`Client.close_quiet` instead, in a `defer`, so cleanup happens on every exit path including
a `fail` partway through the closure - at the cost of swallowing a release failure rather
than reporting it, since nothing in a `defer` can meaningfully handle one. Call `connect` /
`Client.close` yourself instead of `with_client` if that failure matters to you.

## Session configuration

This is Spark's own session configuration, such as `spark.app.name`, read through the
`Config` RPC directly, independent of the relation tree the other pages describe. For the
gRPC channel's own settings (timeouts, TLS, private addresses), see
[Configuration](./configuration).

```sh
/tmp/bspark config spark.app.name
```
