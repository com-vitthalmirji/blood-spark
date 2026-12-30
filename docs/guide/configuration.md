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
| Deadline | 30 seconds on calls that do not set their own. |
| TLS | Not exposed through `connect` yet. Blood still requires a `tls.Tls` layer at the root, even for cleartext: provide `tls.Unaudited`. |
| Timeout and message size | Not configurable through `connect` yet. |

::: warning Keep Spark Connect private
Do not point `connect` at a public endpoint without a protected transport in front of it.
See [Limits](/project/limits#transport-and-security) for the security boundary.
:::
