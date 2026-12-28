# A valid integer with the wrong meaning

On 2026-12-28 we tested client d0eadb8 with Blood 0.0.25, Spark Connect
4.1.3, OpenJDK 21.0.13.1 and local[2] on macOS arm64. Run
[the harness](README.md) to repeat the healthy-server cases.
These are client observations on small results. We did not measure market
share, production incident rates or performance against another language.

## Which mistake escapes a typed read?

The calculation is sent minus received. The intended result is 10 - 7 = 3.

```sql
SELECT 7L AS received, 10L AS sent
```

Both fields are BIGINT. A positional decoder in `collect_as` computed -3.
That decoder was legal and did exactly what it was asked. The caller could
not check the field names from its cells. A separate read of the same SQL
using `collect_batches` rejected the order in a local schema check. The
[existing payout example](../examples/payout/main.blood) already pays for
a similar check by hand.

With zero rows, neither a correct nor an incorrect column type reaches a row
decoder. Spark returned one empty Arrow batch for the wrong-type case in
both layouts. The batch check distinguished the two projections. Missing
schema evidence must remain distinguishable from a valid empty result.

A second control joined keys [1,1,2,null] and [1,1,null] using a left join.
The SQL groups (null,1), (1,4), (2,1) check both multiplication and null
semantics. Six rows alone could hide a wrong match. This is the reference
answer for a future plan builder. Today the probe uses SQL.

## What if Spark's reply disagrees with itself?

The [4.1.3 protocol](https://github.com/apache/spark/blob/v4.1.3/sql/connect/common/src/main/protobuf/spark/connect/base.proto#L453)
defines the row count and optional offset. The [Python client](https://github.com/apache/spark/blob/v4.1.3/python/pyspark/sql/connect/client/core.py#L1595-L1637)
checks them. At this revision the Blood loop counts decoded rows for its cap
but ignores the envelope's count and offset.

We injected two independent faults in throwaway client builds. To repeat,
use a disposable copy at the baseline with the probe. In the generated
`ExecutePlanResponse_ArrowBatch.merge_reader`, set only `out.row_count = 999`
just before returning the message. Run the one-row batch case. Restore the
copy, then set only `out.start_offset = .Some(999)` and repeat. Both reads
still succeeded. This tests the receiver after decoding. We saw no malformed
response from the server. Keep generated sources out of the fix. Once the
reader rejects either fault, this negative control should fail the probe.

## Does keeping columns win?

Each path executes the same ordered 100-row query, checks every difference
and requires a sum of -100. Rows materialize cells and then typed values.
Columns check names and types and use primitive arrays directly. Both
materialize all batches. One warm-up per path precedes ten paired reads
per server, alternating the first path. The probe separately observes
the batch count on a layout read. Two independent runs gave these median
elapsed times in milliseconds from plan construction through reduction.

| Batch cap | Batches observed | Rows, run 1 | Columns, run 1 | Rows, run 2 | Columns, run 2 |
| --- | --- | --- | --- | --- | --- |
| 1 | 100 | 21.58 | 21.28 | 21.99 | 21.20 |
| 100 | 2 | 17.31 | 17.79 | 18.71 | 19.35 |

[Raw paired samples in nanoseconds](read-times.csv). The cap is an upper
bound. The ordering flips across layouts. These times include Spark,
transport and scheduling. The caps always ran in the same order. No
client-only speedup, memory bound or tail latency follows from this sample.

[Comet's execution study](https://datafusion.apache.org/blog/2026/12/14/comet-spark-comparison/)
locates work by operator. Its [string copy change](https://github.com/apache/datafusion-comet/pull/6281)
removes a particular intermediate allocation while retaining ownership.
Those are executor improvements. Our client can inspect the extra cell
grid and owned strings it builds after receiving IPC. It cannot accelerate
a remote shuffle. The [Arrow format](https://arrow.apache.org/docs/format/Columnar.html)
separates schema from values. The [Blood IPC budget](https://github.com/anomalyco/blood/pull/2403)
applies within a read. Our cumulative 1 MiB IPC limit does not bound the
process heap, decoded strings or an accumulator.

## Order of work

1. [Validate batch metadata](https://github.com/com-vitthalmirji/blood-spark/issues/107).
   One pure count and offset check behind the reader protects every read.
   Keep the current row and byte caps, close on failure and never replay SQL.
   A strict check costs compatibility with inconsistent producers.
2. [Offer checked results](https://github.com/com-vitthalmirji/blood-spark/issues/108).
   Start with an explicit ordered contract at the existing read boundary.
   Prefer this over automatic analysis before every read, which adds a
   round trip and can race schema changes. Strict order rejects harmless
   reorderings too. Keep positional decoding available. Preserve the
   caller's typed failures. A matching schema cannot prove correct labels
   or business meaning.
3. [Build a shared-key join](https://github.com/com-vitthalmirji/blood-spark/issues/109).
   Compare the plan with the [join wire fields](https://github.com/apache/spark/blob/v4.1.3/sql/connect/common/src/main/protobuf/spark/connect/relations.proto)
   and the groups with SQL. A shared key avoids exposing arbitrary join
   predicates first. Retain SQL for other conditions. A [self-join report](https://www.reddit.com/r/apachespark/comments/1hvj2rv)
   motivates an ambiguity test, not a claim that this client fixes resolution.
4. [Expose explicit schema inspection](https://github.com/com-vitthalmirji/blood-spark/issues/110).
   [Spark Connect](https://spark.apache.org/docs/4.1.3/spark-connect-overview.html)
   sends unresolved plans. A typed operand cannot prove a remote field exists.
   Pay for analysis only when requested. A changed source can invalidate it.
5. [Measure a bounded batch reduction](https://github.com/com-vitthalmirji/blood-spark/issues/111).
   Compare retained memory and time on captured batches before expanding
   the API. A pure reducer can withhold output until the stream completes.
   An iterator exposes partial results and adds early-close obligations.
   The [Go client request](https://github.com/apache/spark-connect-go/issues/150)
   and [proposed iterator](https://github.com/apache/spark-connect-go/pull/152)
   show a real streaming use case. A [Databricks message limit report](https://community.databricks.com/t5/data-engineering/error-sent-message-larger-than-max/m-p/79459)
   concerns a large outgoing message. A result iterator would not solve it.

The [Scala 3 client](https://github.com/HyukjinKwon/spark-connect-scala3/pull/15)
compares plan shapes against Spark 4.3.0. Its SparkResult keeps schema
alongside values and closes the stream on failure. The [Rust client](https://github.com/sjrusso8/spark-connect-rs)
also lists joins and schema inspection. These capabilities help users finish
a workflow. Their existence alone does not distinguish Blood. The test is
whether a new caller can get checked results with fewer manual checks,
one execution and unchanged error handling.

Keep writes behind a separate decision about unknown outcomes after a
disconnect. Revisit local Parquet when [the upstream reader](https://github.com/anomalyco/blood/issues/10198)
can return rows. Remote credentials require a separate transport review.
None is required to prove the local read path.
