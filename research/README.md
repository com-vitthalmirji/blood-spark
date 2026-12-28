# What should a Blood caller be able to trust?

Start with [the read experiment](read.md). Our first test of a useful client
is whether an engineer can join two inputs and read the intended fields
without learning Arrow or managing a transport. A reversed answer that still
typechecks is a stronger reason to change the client than a missing method.

## Reproduce the baseline

Use the repository toolchain, JDK 21, Maven and a POSIX shell. Run from a
clean checkout. Dependency downloads need network access on the first run.

```sh
blood pkg fetch
sh research/check.sh
```

The script builds [one Blood program](read.blood) in a temporary workspace
using the payout example's manifest. It starts two local Spark Connect servers
in succession on loopback with ephemeral ports, then cleans up. The servers
use [the integration dependencies](../tests/pom.xml). No cloud account,
external data or cluster is needed. A failed result check exits nonzero.
Timings are observations. Never gate a build on these local numbers.

## Repeat for each proposed change

1. **Start from a caller.** Give the smallest input, intended output, current
   workaround and the mistake or cost it leaves. Search open and closed issues
   with `gh`. Reuse an existing one where it covers the same behavior.
2. **Check the contract.** Record the client commit, compiler and server
   version. Query `blood guide list`, `blood map spark --names` and
   `blood show --sig --docs spark.Query.collect_as` as needed. Follow the
   relevant protocol fields into a reference client and its tests. Check
   upstream issues and PRs with `gh`, official docs, articles, community
   forums and Reddit. Link the evidence. A reported failure is a test idea
   until we can reproduce it.
3. **Compare two routes.** Include doing nothing or using SQL. Describe what
   a caller must know, the extra requests and retained data. Keep inputs and
   observations as data, plan construction and checks pure, and network and
   time at the edge. Name the owner on success, failure and cancellation.
4. **Try to disprove the idea.** Run the same case on a reference path and
   in Blood. Change one boundary, such as order, nulls, batch size or a lost
   response. Check values and shape before timing. Repeat with fresh sessions.
   Record the smallest negative case, raw measurements, confounders and
   what would reverse the recommendation. Stop when another pass leaves the
   decision unchanged or needs evidence we lack.
5. **Decide.** File a Bug for reproduced incorrect behavior, a Feature for
   a useful contract or a Task for an unresolved measurement. Include a
   reproducer, scope, excluded work, acceptance checks and dependencies.
   Set the relevant module and category labels, Priority and Effort. Reserve
   dates for agreed commitments. Link the issue here or in the experiment.
   Take one change through issue, PR and merge. Move lasting guarantees
   into normal tests and the guide. Update the experiment when the
   baseline changes.

For the next pass, compare the checked read in two different programs.
Measure how much schema checking callers write, requests per read and whether
a swapped field can reach output. Keep the existing API if the new one only
moves the same checks to a different file.
