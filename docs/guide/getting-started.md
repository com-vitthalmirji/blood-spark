# Getting started

You need [Blood](https://blood-lang.org) and a Spark Connect server reachable somewhere.
`sh tests/run.sh` in the repository starts a throwaway one on an ephemeral port if you
don't have one handy, at the cost of also needing JDK 21 and Maven.

```sh
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh && sh install.sh
export PATH="$HOME/.blood/bin:$PATH"

git clone https://github.com/com-vitthalmirji/blood-spark.git
cd blood-spark
blood build native.main -o /tmp/native
```

A build gives you one binary that dispatches on its third argument. Point it at a server
and ask for a sum:

```sh
/tmp/native 127.0.0.1 15002 --scalar "SELECT sum(id) FROM range(10)"
```

That prints `45`. Here is the whole round trip the binary just ran, pulled straight from
`native/main.blood` so it can never fall out of sync with what actually ships:

<<< @/../native/main.blood#scalar{blood}

`connect` opens one `grpc.Channel` and a fresh Spark session; no process is spawned to get
there. `scalar` runs one trusted SELECT and expects exactly one row with one integer or
null column back. `close` releases the session server-side and closes the channel, even if
the query itself failed.

Next: [composing a real query plan](./queries), or [reusing one session](./sessions).
