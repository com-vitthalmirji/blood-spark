import java.nio.file.{Files, Path}
import org.apache.spark.sql.SparkSession

object Reference {
  def main(files: Array[String]): Unit = {
    val spark = SparkSession.builder().getOrCreate()
    try files.foreach { file =>
      val rows = spark.sql(Files.readString(Path.of(file))).take(2)
      require(rows.length == 1 && rows.head.size == 1)
      Files.writeString(Path.of(file + ".expected"), String.valueOf(rows.head.get(0)) + "\n")
    } finally spark.stop()
  }
}
