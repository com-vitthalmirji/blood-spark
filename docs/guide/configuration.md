---
title: Configuration
description: grpc.ChannelConfig, what connect sets explicitly, and what is available but not wired in yet.
---

# Configuration

## The problem with the channel's own default policy

Pass just a host and a port to the underlying channel config and the default policy refuses
to connect: it treats private and loopback addresses as untrusted by default, the same way a
browser treats `http://` to a random IP as something to be careful about. That default makes
sense for a general-purpose gRPC client. It's wrong for this one - a Spark Connect server
reachable from `connect` is, in the normal case, local or cluster-internal, not a public
endpoint on the open internet.

## What `connect` sets explicitly

`connect` builds its `grpc.ChannelConfig` from three calls, nothing more:

<<< @/../native/relation.blood#connect{blood}

`cleartext(host, port)` rejects anything that isn't a bare host (no scheme, no path, no
userinfo), then refuses private and loopback addresses unless you also call
`with_private_ips()` - which `connect` always does, because refusing them would make the
common case fail by default. `with_default_timeout_ms` sets the deadline a call gets when it
doesn't set its own; `connect` sets it to 30 seconds and nothing in this package overrides it
per call.

## What this proves, and where it stops

Every example in this guide runs over that configuration - a local or cluster-internal
plaintext connection, 30-second deadline - and `tests/run.sh` exercises it against a real
server on every change. It does not prove anything about a TLS-terminated endpoint, a
tighter or looser timeout, or message-size limits, because `connect` doesn't expose any of
those yet.

The underlying `grpc.ChannelConfig` can do more than `connect` uses:

- `ChannelConfig.tls(host, port, roots)` for an encrypted connection against a
  `tls.TrustStore`, instead of `cleartext`.
- `with_connect_timeout_ms` for the initial connection separately from the per-call
  deadline, and `without_default_timeout` to remove the deadline entirely.
- `with_envelope_limits` and `with_queue_limits` to bound message size and how much can
  queue up on the channel.

None of these are wired into `native/relation.blood` today. Reaching a TLS-terminated Spark
Connect server, or tuning these limits, means changing `connect` itself rather than passing
a flag through.
