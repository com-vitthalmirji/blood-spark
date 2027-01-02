---
title: Configuration
description: What connect assumes about the Spark Connect server it reaches, and what is not supported yet.
---

# Configuration

The [source build](./installation#build-from-source) uses these settings.
The [quick start](./getting-started) uses the default `127.0.0.1:15002`.
For a different trusted server, put `--host HOST --port PORT` before the
subcommand, for example `bspark --host 127.0.0.1 --port 15002 scalar "SELECT 1"`.
In Blood, pass the host and port to `spark.with_client`.

| Setting | Current behavior |
| --- | --- |
| Endpoint | Plaintext connection to a local or cluster-internal Spark Connect server. |
| Job time | No limit unless you set one with [`within`](./sessions#long-jobs-and-time-limits). |
| Settings, schema and cleanup requests | 30 seconds each. |
| TLS | Not exposed through `connect` yet. |
| Message size | Not configurable through `connect` yet. |

::: warning Keep Spark Connect private
Do not point `connect` at a public endpoint without a protected transport in front of it.
See [Limits](/project/limits#transport-and-security) for the security boundary.
:::
