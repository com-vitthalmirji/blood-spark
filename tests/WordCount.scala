import org.apache.spark.sql.SparkSession
import org.apache.spark.sql.functions.{col, explode, split}

object WordCount {
  def main(args: Array[String]): Unit = {
    val spark = SparkSession.builder.remote(args(0)).getOrCreate()
    import spark.implicits._
    val lines = Seq(
      "the quick brown fox",
      "the lazy dog",
      "the fox jumps over the lazy dog",
    ).toDF("line")
    val counts = lines
      .select(explode(split(col("line"), " ")).as("word"))
      .groupBy("word")
      .count()
      .orderBy(col("count").desc, col("word"))
    counts.collect().foreach(row => println(s"${row.getString(0)}\t${row.getLong(1)}"))
    spark.stop()
  }
}
