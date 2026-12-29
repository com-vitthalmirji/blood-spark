---
title: Configuration
description: What connect assumes about the Spark Connect server it reaches, and what isn't supported yet.
---

# Configuration

`connect` assumes a plaintext connection to a local or cluster-internal Spark Connect
server (not a public endpoint on the open internet), with a 30-second deadline on calls
that don't set their own. Every example in this guide runs over that configuration, and
`scripts/integration.sh` exercises it against a real server on every change.

Not supported yet: a TLS-terminated endpoint, a different timeout, or message-size limits.
Reaching a TLS-terminated Spark Connect server, or tuning these, isn't available through
`connect` today.
