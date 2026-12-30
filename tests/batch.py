"""Check the complete stored result independently of the two-row preview."""
import subprocess
import sys
import tempfile

from pyspark.sql import SparkSession

port, binary = sys.argv[1:]
spark = SparkSession.builder.remote(f"sc://127.0.0.1:{port}").getOrCreate()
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
        orders.where("order_id >= 150").union(invalid).write.parquet(root + "/late")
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
