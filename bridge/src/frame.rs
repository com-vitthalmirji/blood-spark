use crate::Error;
use arrow_array::{Array, BooleanArray, Float64Array, Int64Array, RecordBatch, StringArray};
use spark_connect::functions::expr;
use spark_connect::{SparkSession, types::DataType};
use std::fmt::Write;

const ROWS: usize = 100;
const BYTES: usize = 16384;
const MAX_COLUMNS: usize = 64;

/// Build a bounded Spark DataFrame from a textual plan and return a typed grid.
///
/// Line 0 is the base query, already checked by the caller the same way as any
/// trusted SELECT. Later lines are "SELECT\t<expr>", "FILTER\t<expr>" or
/// "LIMIT\t<n>", applied in order; consecutive SELECT lines form one select list.
pub fn read(spark: &SparkSession, plan: &str) -> Result<String, Error> {
    let mut lines = plan.lines();
    let base = lines.next().ok_or("expected a base query")?;
    let mut frame = spark.sql(base)?;
    let mut pending_select: Vec<String> = Vec::new();
    for (i, line) in lines.enumerate() {
        let (kind, arg) = line
            .split_once('\t')
            .ok_or_else(|| format!("op {}: expected a kind and an argument", i + 1))?;
        match kind {
            "SELECT" => pending_select.push(arg.to_string()),
            "FILTER" => {
                if !pending_select.is_empty() {
                    frame = frame.select_expr(pending_select.drain(..));
                }
                frame = frame.filter(expr(arg));
            }
            "LIMIT" => {
                if !pending_select.is_empty() {
                    frame = frame.select_expr(pending_select.drain(..));
                }
                let n: i32 = arg
                    .parse()
                    .map_err(|_| format!("op {}: expected a row limit", i + 1))?;
                frame = frame.limit(n);
            }
            _ => return Err(format!("op {}: unknown operation", i + 1).into()),
        }
    }
    if !pending_select.is_empty() {
        frame = frame.select_expr(pending_select);
    }
    frame = frame.limit((ROWS + 1) as i32);
    let DataType::Struct { fields } = frame.schema()? else {
        return Err("expected a struct".into());
    };
    if fields.is_empty() || fields.len() > MAX_COLUMNS {
        return Err("expected 1 to 64 columns".into());
    }
    let codes = fields
        .iter()
        .map(|f| match &f.data_type {
            DataType::Long => Ok('L'),
            DataType::Double => Ok('D'),
            DataType::String { .. } => Ok('S'),
            DataType::Boolean => Ok('B'),
            _ => Err("expected long, double, string or boolean columns"),
        })
        .collect::<Result<Vec<_>, _>>()?;
    let batches = frame.collect_record_batches()?;
    encode(&codes, &batches)
}

fn cell(code: char, column: &dyn Array, i: usize) -> Result<String, Error> {
    if column.is_null(i) {
        return Ok('\0'.to_string());
    }
    match code {
        'L' => Ok(column
            .as_any()
            .downcast_ref::<Int64Array>()
            .ok_or("expected a long column")?
            .value(i)
            .to_string()),
        'D' => Ok(column
            .as_any()
            .downcast_ref::<Float64Array>()
            .ok_or("expected a double column")?
            .value(i)
            .to_string()),
        'B' => Ok(column
            .as_any()
            .downcast_ref::<BooleanArray>()
            .ok_or("expected a boolean column")?
            .value(i)
            .to_string()),
        'S' => {
            let value = column
                .as_any()
                .downcast_ref::<StringArray>()
                .ok_or("expected a string column")?
                .value(i);
            if value.contains(['\t', '\n', '\r', '\0']) {
                return Err("string cell contains a reserved character".into());
            }
            Ok(value.to_string())
        }
        _ => unreachable!("codes are built from the match above"),
    }
}

fn encode(codes: &[char], batches: &[RecordBatch]) -> Result<String, Error> {
    let count: usize = batches.iter().map(RecordBatch::num_rows).sum();
    if count > ROWS {
        return Err("more than 100 rows".into());
    }
    let header = codes
        .iter()
        .map(char::to_string)
        .collect::<Vec<_>>()
        .join("\t");
    let mut out = format!("{}\n{header}\n{count}", codes.len());
    for batch in batches {
        if batch.num_columns() != codes.len() {
            return Err("expected a stable column count".into());
        }
        for row in 0..batch.num_rows() {
            out.push('\n');
            for (i, code) in codes.iter().enumerate() {
                if i > 0 {
                    out.push('\t');
                }
                write!(out, "{}", cell(*code, batch.column(i).as_ref(), row)?)?;
            }
            if out.len() > BYTES {
                return Err("more than 16384 bytes".into());
            }
        }
    }
    Ok(out)
}
