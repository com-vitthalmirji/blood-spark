"""Check the complete stored result independently of the two-row preview."""
from collections import Counter
import subprocess
import sys
import tempfile

from pyspark.sql import SparkSession

port, binary, joins = sys.argv[1:]
spark = SparkSession.builder.remote(f"sc://127.0.0.1:{port}").getOrCreate()


def check_joins():
    left = "SELECT * FROM VALUES (1L,10L),(1L,11L),(2L,12L),(NULL,13L) AS l(id,lhs)"
    right = "SELECT * FROM VALUES (1L,20L),(1L,21L),(NULL,22L) AS r(id,rhs)"

    def run(kind, a=left, b=right):
        return subprocess.run([joins, port, kind, a, b], capture_output=True, text=True, timeout=60)

    # Preserve multiplicity without assuming an ordering for a distributed join.
    pairs = [(1, x, y) for x in (10, 11) for y in (20, 21)]
    for kind in ("inner", "left"):
        expected = pairs if kind == "inner" else pairs + [(2, 12, None), (None, 13, None)]
        sql = spark.sql(f"SELECT * FROM ({left}) {kind} JOIN ({right}) USING (id)")
        assert sql.dtypes == [("id", "bigint"), ("lhs", "bigint"), ("rhs", "bigint")]
        reference = Counter(map(tuple, sql.collect()))
        assert reference == Counter(expected), reference
        result = run(kind)
        assert result.returncode == 0, result
        rows = [tuple(None if x == "NULL" else int(x) for x in line.split("\t"))
                for line in result.stdout.splitlines()]
        assert Counter(rows) == reference, rows

    empty = run("inner", b="SELECT 3L AS id, 23L AS rhs")
    assert empty.returncode == 0 and not empty.stdout, empty
    for a, b, error in [
        (left, "SELECT 1L AS other, 2L AS rhs", "query:"),
        (left, "SELECT 1L AS id, 2L AS lhs", "decode: duplicate column: lhs"),
        ("SELECT 1L AS id, id AS lhs FROM range(51)", right, "limit: more than 100 rows"),
        (left, "SELECT 1L AS id, repeat('x', 1048577) AS rhs", "limit: more than 1 MiB"),
    ]:
        result = run("inner", a, b)
        assert result.returncode == 1 and not result.stdout and error in result.stderr, result
    print("Both checked joins matched Spark SQL and rejected invalid or oversized results")


check_joins()
with tempfile.TemporaryDirectory() as root:
    customers = spark.range(150).selectExpr(
        "id AS customer_id", "format_string('c%03d', id) AS country")
    customers.write.saveAsTable("default.customers")
    try:
        # Overlap includes exact duplicate order IDs. Invalid orders must
        # disappear before aggregation, even for a customer with valid orders.
        orders = spark.range(300).selectExpr(
            "id AS order_id", "id % 150 AS customer_id", "2L AS qty", "id + 1L AS price")
        invalid = spark.sql("SELECT * FROM VALUES (300L,0L,-1L,5L),(301L,1L,1L,NULL) AS t(order_id,customer_id,qty,price)")
        orders.where("order_id < 175").write.parquet(root + "/orders")
        # Swapping two BIGINT columns silently corrupts a positional union.
        late = orders.where("order_id >= 150").union(invalid)
        late.select("customer_id", "order_id", "qty", "price").write.parquet(root + "/late")
        cmd = [binary, root, port]
        result = subprocess.run(cmd, capture_output=True, timeout=120)
        assert result.returncode == 0 and result.stdout == b"c000: 304\nc001: 308\n", result
        again = subprocess.run(cmd, capture_output=True, timeout=120)
        assert again.returncode == 1 and not again.stdout, again
        stored = spark.read.parquet(root + "/totals")
        assert stored.dtypes == [("country", "string"), ("total", "bigint")]
        assert stored.orderBy("country").collect() == [
            (f"c{i:03d}", 4 * i + 304) for i in range(150)]
    finally:
        spark.sql("DROP TABLE default.customers").collect()
spark.stop()
