# Sessions

A `native.Client` is just one `grpc.Channel` plus one session id. There's no separate
session type to learn: reusing the same `Client` across calls keeps one Spark session
open, and a fresh `connect` call starts an independent one. No subprocess is involved
either way.

That's enough to answer a query that depends on an earlier answer, in one session:

<<< @/../native/main.blood#dependent{blood}

```sh
/tmp/native 127.0.0.1 15002 --dependent "SELECT sum(id) FROM range(10)"
```

Reading 45, then asking for 45 + 1 inside the same session, prints `46`. `Client.close`
sends `ReleaseSession` to the server before closing the channel; if the release itself
fails, that failure is reported, but the channel closes either way, so the connection
never leaks waiting for a reply that isn't coming.

## Configuration

Session configuration like `spark.app.name` is available through the `Config` RPC
directly, independent of the relation tree the other pages describe:

```sh
/tmp/native 127.0.0.1 15002 spark.app.name
```
