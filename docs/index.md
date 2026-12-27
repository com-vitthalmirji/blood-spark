---
layout: home
title: blood-spark
titleTemplate: A pure Blood client for Apache Spark

hero:
  name: blood-spark
  text: Apache Spark, straight from Blood
  tagline: native/ opens a real gRPC connection to a Spark Connect server and speaks the protocol itself. No subprocess, no other language in the path.
  actions:
    - theme: brand
      text: Get started
      link: /guide/getting-started
    - theme: alt
      text: API reference
      link: /api/
    - theme: alt
      text: Source
      link: https://github.com/com-vitthalmirji/blood-spark

features:
  - title: One language, start to finish
    details: pkg/grpc for HTTP/2 and gRPC framing, pkg/proto and apps/bproto for Protobuf generated from Spark Connect's real schema, and pkg/arrow for decoding the Arrow batches that come back.
  - title: A real query plan
    details: query/select/filter/limit build an actual spark.connect.Relation tree, the same recursive structure Spark's own planner works with, and run it through ExecutePlan.
  - title: Docs that cannot drift
    details: The API reference is generated from live compiler output on every build. The guide's code samples are excerpts of the same source the test suite runs against a real Spark Connect server.
---
