#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
server=
stop() {
  if [ -n "$server" ]; then
    kill "$server" 2>/dev/null || true
    wait "$server" || true
    server=
  fi
}
trap 'stop; rm -rf "$work"' EXIT
trap 'exit 1' INT TERM
blood --version
git rev-parse HEAD
# Reuse the example's grants and dependencies without editing the workspace.
cp -R workspace.blood package.lock apps examples spark "$work/"
cp research/read.blood "$work/examples/payout/main.blood"
mvn -B -f tests/pom.xml dependency:copy-dependencies -DoutputDirectory="$work/jars" >"$work/mvn.log" || {
  tail -20 "$work/mvn.log"
  exit 1
}
cd "$work"
blood build payout.main -o probe
export SPARK_LOCAL_IP=127.0.0.1
for cap in 1 100; do
  java --add-opens=java.base/java.nio=ALL-UNNAMED --add-opens=java.base/sun.nio.ch=ALL-UNNAMED \
    '-Dspark.master=local[2]' -Dspark.app.name=read-probe -Dspark.ui.enabled=false \
    -Dspark.sql.execution.arrow.maxRecordsPerBatch="$cap" \
    -Dspark.connect.grpc.binding.address=127.0.0.1 -Dspark.connect.grpc.binding.port=0 \
    -cp 'jars/*' org.apache.spark.sql.connect.service.SparkConnectServer >server.log 2>&1 &
  server=$!
  port=
  for _ in $(seq 1 60); do
    port=$(sed -n 's/.*Spark Connect server started at: 127\.0\.0\.1:\([0-9][0-9]*\).*/\1/p' server.log)
    if [ "${port:-0}" != 0 ]; then break; fi
    kill -0 "$server" 2>/dev/null || break
    sleep 1
  done
  if [ "${port:-0}" = 0 ]; then tail -20 server.log; exit 1; fi
  echo "batch cap $cap"
  ./probe "$port"
  stop
done
