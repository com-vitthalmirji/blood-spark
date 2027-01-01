---
title: Configuration
description: What connect assumes about the Spark Connect server it reaches, and what is not supported yet.
---

# Configuration

`connect` is deliberately narrow today. Every example in the guide runs with this
configuration, and `scripts/integration.sh` exercises it against a real server.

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
