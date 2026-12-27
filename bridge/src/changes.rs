use crate::Error;
use arrow_array::{Array, Int64Array, RecordBatch, StringArray};
use spark_connect::{SparkSession, types::DataType};
use std::fmt::Write;

const ROWS: usize = 100;
const BYTES: usize = 16384;

/// Bound variable-width data on Spark and refuse a partial reconciliation.
pub fn read(spark: &SparkSession, sql: &str) -> Result<String, Error> {
    let frame = spark.sql(sql)?;
    let DataType::Struct { fields } = frame.schema()? else {
        return Err("expected a struct".into());
    };
    if fields.len() != 3
        || fields[0].name != "id"
        || fields[1].name != "expected"
        || fields[2].name != "actual"
        || !matches!(fields[0].data_type, DataType::String { .. })
        || fields[1].data_type != DataType::Long
        || fields[2].data_type != DataType::Long
    {
        return Err("expected id STRING, expected BIGINT, actual BIGINT in order".into());
    }
    let batches = frame
        .select_expr([
            "IF(octet_length(id) <= 128, id, NULL) AS id",
            "expected",
            "actual",
        ])
        .limit((ROWS + 1) as i32)
        .collect_record_batches()?;
    encode(&batches)
}

fn amount(values: &Int64Array, i: usize) -> String {
    if values.is_null(i) {
        "NULL".into()
    } else {
        values.value(i).to_string()
    }
}

fn encode(batches: &[RecordBatch]) -> Result<String, Error> {
    let count: usize = batches.iter().map(RecordBatch::num_rows).sum();
    if count > ROWS {
        return Err("more than 100 rows".into());
    }
    let mut out = count.to_string();
    for batch in batches {
        let [key, left, right] = batch.columns() else {
            return Err("expected three columns".into());
        };
        let ids = key
            .as_any()
            .downcast_ref::<StringArray>()
            .ok_or("expected string keys")?;
        let expected = left
            .as_any()
            .downcast_ref::<Int64Array>()
            .ok_or("expected signed amounts")?;
        let actual = right
            .as_any()
            .downcast_ref::<Int64Array>()
            .ok_or("expected signed amounts")?;
        for i in 0..batch.num_rows() {
            if ids.is_null(i) {
                return Err("null or oversized id".into());
            }
            let id = ids.value(i);
            if id.is_empty() || id.len() > 128 || id.contains(['\n', '\r', '\t', '\0']) {
                return Err("invalid id".into());
            }
            write!(
                out,
                "\n{id}\t{}\t{}",
                amount(expected, i),
                amount(actual, i)
            )?;
            if out.len() > BYTES {
                return Err("result exceeds 16384 bytes".into());
            }
        }
    }
    Ok(out)
}
