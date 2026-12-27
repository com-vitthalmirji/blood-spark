---
title: Wiring
description: Why query, select, filter and limit declare no needs, why connect, collect and close do, and the one provide block that satisfies all of them.
---

# Wiring

## The problem with wiring effects per call site

`connect`, `Query.collect` and `Client.close` all need a real socket, a clock and - for
`connect` - a source of randomness. The obvious place to supply those looks like the
function itself: wrap each one in its own `provide { ... }` at the call site. Do that and
every caller ends up re-deriving the same stack, and there's no single place left to change
what backs it - for a test, or a different host environment - without touching every call
site that opens a connection.

## One `needs`, one `provide`

A function's `needs` clause is the whole list of what it can reach outside itself. `query`,
`select`, `filter` and `limit` have none:

<<< @/../spark/relation.blood#plan{blood}

They only build a `spark.connect.Relation` tree in memory, so there's nothing to provide and
nothing network-shaped that can fail beyond the one local check in `query`.

`connect`, `Query.collect` and `Client.close` are different: each declares
`needs { std.sys.Net, std.sys.Poll, std.sys.Clock, ... }`, because each one actually talks to
a socket. Those capabilities aren't provided function by function. `apps/bspark/main.blood`
provides them once, at the entry point:

```blood
pub fn main() -> u8 {
    provide { std.sys.Host, http.DnsLookup } {
```

`std.sys.Host` is a bundle, not a single service: it covers `Net`, `Poll`, `Clock`, `Random`
and the rest of what a program can ask of its operating system, and Blood charges it lazily,
only for the specific members a function body actually demands.

## What this proves

`connect`'s five-item `needs` clause and `collect`'s three-item one are both satisfied by
that same one bundle, provided in one place - not because they happen to agree, but because
neither one assembles its own stack. Nothing below `main` chooses a transport, a clock or a
source of randomness. Swapping what backs `std.sys.Host` - for a test, or a different host
environment - is a change at the entry point, not a change everywhere `connect` is called.
`with_client` ([Sessions](./sessions)) needs the same bundle for the same reason - it calls
`connect` and `Client.close_quiet` itself, it doesn't add a capability of its own.
