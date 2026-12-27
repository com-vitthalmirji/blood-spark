use spark_connect::SparkSession;
use std::{env, process::ExitCode, sync::mpsc, thread, time::Duration};

fn query(port: u16, sql: &str) -> Result<Option<i64>, Box<dyn std::error::Error>> {
    let spark = SparkSession::builder()
        .remote(&format!("sc://127.0.0.1:{port}"))
        .get_or_create()?;
    let result = match spark.sql(sql) {
        Ok(frame) => frame.limit(2).collect(),
        Err(e) => Err(e),
    };
    let stopped = spark.stop();
    let rows = result?;
    stopped?;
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

fn run() -> Result<Option<i64>, String> {
    let mut args = env::args().skip(1);
    let port = args
        .next()
        .and_then(|s| s.parse::<u16>().ok())
        .filter(|p| *p > 0)
        .ok_or("expected a local port")?;
    let sql = args.next().ok_or("expected SQL")?;
    // Only a guard against mistakes. Spark permissions must enforce read-only access.
    if args.next().is_some()
        || !sql
            .split_whitespace()
            .next()
            .is_some_and(|s| s.eq_ignore_ascii_case("select"))
        || sql.contains(';')
    {
        return Err("expected one trusted SELECT without a semicolon".into());
    }
    let (tx, rx) = mpsc::channel();
    thread::spawn(move || {
        let _ = tx.send(query(port, &sql).map_err(|e| e.to_string()));
    });
    rx.recv_timeout(Duration::from_secs(30))
        .map_err(|e| e.to_string())?
}

fn main() -> ExitCode {
    match run() {
        Ok(Some(n)) => print!("{n}"),
        Ok(None) => print!("NULL"),
        Err(e) => {
            eprintln!("{}", e.lines().next().unwrap_or("Spark failed"));
            return ExitCode::FAILURE;
        }
    }
    ExitCode::SUCCESS
}
