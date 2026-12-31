import org.apache.spark.sql.SparkSession
import org.apache.spark.sql.functions.{col, sum}

object ShopTotals {
  def main(args: Array[String]): Unit = {
    val spark = SparkSession.builder.remote(args(0)).getOrCreate()
    try {
      val orders = spark.sql(args(1))
      // #region totals
      val customerId = 7L
      val totals = orders
        .filter(col("customer_id") === customerId)
        .filter(col("qty") > 0L)
        .groupBy("shop")
        .agg(sum("qty").as("units"))
        .orderBy(col("units").desc, col("shop").asc)
      // #endregion totals
      totals.collect().foreach(row => println(s"${row.getString(0)}\t${row.getLong(1)}"))
    } finally spark.stop()
  }
}
