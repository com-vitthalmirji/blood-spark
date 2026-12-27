# Sessions

## The problem with one connection per query

Treat every query as independent and the obvious approach is to open a connection, run it,
close it, every time - the way a stateless HTTP call usually works. That breaks down the
moment one query's answer feeds the next one: there's no "previous result" to refer to if
the session it lived in has already been released. Dependent queries need the same session,
not just the same server.

## One Client, one session

A `native.Client` is just one `grpc.Channel` plus one session id. There's no separate session
type to learn: reusing the same `Client` across calls keeps one Spark session open, and a
fresh `connect` call starts an independent one. No subprocess is involved either way.

That's enough to answer a query that depends on an earlier answer, in one session:

<<< @/../native/main.blood#dependent{blood}

```sh
/tmp/native 127.0.0.1 15002 --dependent "SELECT sum(id) FROM range(10)"
```

## What this proves

Reading 45, then asking for 45 + 1 inside the same session, prints `46` - the second query
only has an answer because it ran where the first one's result still existed.
`Client.close` sends `ReleaseSession` to the server before closing the channel; if the
release itself fails, that failure is reported, but the channel closes either way, so the
connection never leaks waiting for a reply that isn't coming.

## Session configuration

This is Spark's own session configuration, such as `spark.app.name`, read through the
`Config` RPC directly, independent of the relation tree the other pages describe. For the
gRPC channel's own settings (timeouts, TLS, private addresses), see
[Configuration](./configuration).

```sh
/tmp/native 127.0.0.1 15002 spark.app.name
```
