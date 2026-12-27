use spark_connect::SparkSession;
use std::{env, process::ExitCode, sync::mpsc, thread, time::Duration};

type Error = Box<dyn std::error::Error>;

/// Return results only after every query and session release succeed.
fn session(port: u16, queries: &[String]) -> Result<Vec<Option<i64>>, Error> {
    let spark = SparkSession::builder()
        .remote(&format!("sc://127.0.0.1:{port}"))
        .get_or_create()?;
    let result: Result<Vec<_>, String> = queries
        .iter()
        .enumerate()
        .map(|(i, sql)| scalar(&spark, sql).map_err(|e| format!("query {}: {e}", i + 1)))
        .collect();
    let stopped = spark.stop();
    let values = result?;
    stopped.map_err(|e| format!("session close: {e}"))?;
    Ok(values)
}

fn scalar(spark: &SparkSession, sql: &str) -> Result<Option<i64>, Error> {
    let rows = spark.sql(sql)?.limit(2).collect()?;
    let [row] = rows.as_slice() else {
        return Err("expected exactly one row".into());
    };
    let [value] = row.values() else {
        return Err("expected exactly one column".into());
    };
    if value.is_null() {
        return Ok(None);
    }
    Ok(Some(value.as_i64().ok_or("expected an integer")?))
}

fn run() -> Result<Vec<Option<i64>>, String> {
    let mut args = env::args().skip(1);
    let port = args
        .next()
        .and_then(|s| s.parse::<u16>().ok())
        .filter(|p| *p > 0)
        .ok_or("expected a local port")?;
    let queries: Vec<_> = args.collect();
    if queries.is_empty() {
        return Err("expected SQL".into());
    }
    // Guard against mistakes before opening a session. Permissions belong on the server.
    for (i, sql) in queries.iter().enumerate() {
        if !sql
            .split_whitespace()
            .next()
            .is_some_and(|s| s.eq_ignore_ascii_case("select"))
            || sql.contains(';')
        {
            return Err(format!(
                "query {}: expected a trusted SELECT without a semicolon",
                i + 1
            ));
        }
    }
    let (tx, rx) = mpsc::channel();
    thread::spawn(move || {
        let _ = tx.send(session(port, &queries).map_err(|e| e.to_string()));
    });
    rx.recv_timeout(Duration::from_secs(30))
        .map_err(|e| e.to_string())?
}

fn main() -> ExitCode {
    match run() {
        Ok(values) => {
            for (i, value) in values.iter().enumerate() {
                if i > 0 {
                    println!();
                }
                match value {
                    Some(n) => print!("{n}"),
                    None => print!("NULL"),
                }
            }
        }
        Err(e) => {
            eprintln!("{}", e.lines().next().unwrap_or("Spark failed"));
            return ExitCode::FAILURE;
        }
    }
    ExitCode::SUCCESS
}
