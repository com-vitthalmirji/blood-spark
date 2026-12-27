mod changes;
mod frame;
use spark_connect::SparkSession;
use std::io::{self, BufRead, Write};
use std::{env, process::ExitCode, sync::mpsc, thread, time::Duration};

type Error = Box<dyn std::error::Error>;

enum Kind {
    Scalars,
    Changes,
    Frame,
}

/// Return results only after every query and session release succeed.
fn session(port: u16, queries: &[String], kind: Kind) -> Result<String, Error> {
    let spark = SparkSession::builder()
        .remote(&format!("sc://127.0.0.1:{port}"))
        .get_or_create()?;
    let result = match kind {
        Kind::Changes => changes::read(&spark, &queries[0]),
        Kind::Frame => frame::read(&spark, &queries[0]),
        Kind::Scalars => queries
            .iter()
            .enumerate()
            .map(|(i, sql)| {
                scalar(&spark, sql)
                    .map(|v| v.map_or_else(|| "NULL".to_string(), |n| n.to_string()))
                    .map_err(|e| Error::from(format!("query {}: {e}", i + 1)))
            })
            .collect::<Result<Vec<_>, _>>()
            .map(|parts| parts.join("\n")),
    };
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

fn valid(sql: &str) -> bool {
    sql.split_whitespace()
        .next()
        .is_some_and(|s| s.eq_ignore_ascii_case("select"))
        && !sql.contains(';')
}

/// A request is one line. An error terminates the stream before another query can run.
fn interact(spark: &SparkSession) -> Result<(), Error> {
    let mut out = io::stdout().lock();
    for line in io::stdin().lock().lines() {
        let sql = line?;
        if !valid(&sql) {
            return Err("expected one SELECT".into());
        }
        match scalar(spark, &sql)? {
            Some(n) => writeln!(out, "{n}")?,
            None => writeln!(out, "NULL")?,
        }
        out.flush()?;
    }
    Ok(())
}

fn run() -> Result<String, String> {
    let mut args = env::args().skip(1);
    let port = args
        .next()
        .and_then(|s| s.parse::<u16>().ok())
        .filter(|p| *p > 0)
        .ok_or("expected a local port")?;
    let mut args = args.peekable();
    if args.next_if(|s| s == "--session").is_some() {
        if args.next().is_some() {
            return Err("unexpected session arguments".into());
        }
        let spark = SparkSession::builder()
            .remote(&format!("sc://127.0.0.1:{port}"))
            .get_or_create()
            .map_err(|e| e.to_string())?;
        let result = interact(&spark);
        let stopped = spark.stop();
        result.map_err(|e| e.to_string())?;
        stopped.map_err(|e| e.to_string())?;
        return Ok(String::new());
    }
    let kind = if args.next_if(|s| s == "--changes").is_some() {
        Kind::Changes
    } else if args.next_if(|s| s == "--frame").is_some() {
        Kind::Frame
    } else {
        Kind::Scalars
    };
    let queries: Vec<_> = args.collect();
    if !matches!(kind, Kind::Scalars) && queries.len() != 1 {
        return Err("expected exactly one query".into());
    }
    if queries.is_empty() {
        return Err("expected SQL".into());
    }
    // Guard against mistakes before opening a session. Permissions belong on the server.
    // A frame plan is one trusted SELECT on line 1 followed by op lines; this rejects a
    // semicolon anywhere in the plan and requires the base query to start with SELECT.
    for (i, sql) in queries.iter().enumerate() {
        if !valid(sql) {
            return Err(format!(
                "query {}: expected a trusted SELECT without a semicolon",
                i + 1
            ));
        }
    }
    let (tx, rx) = mpsc::channel();
    thread::spawn(move || {
        let _ = tx.send(session(port, &queries, kind).map_err(|e| e.to_string()));
    });
    rx.recv_timeout(Duration::from_secs(30))
        .map_err(|e| e.to_string())?
}

fn main() -> ExitCode {
    match run() {
        Ok(values) => print!("{values}"),
        Err(e) => {
            eprintln!("{}", e.lines().next().unwrap_or("Spark failed"));
            return ExitCode::FAILURE;
        }
    }
    ExitCode::SUCCESS
}
