# Security

## Reporting a vulnerability

Report it privately, through [GitHub Security Advisories for this
repository](https://github.com/com-vitthalmirji/blood-spark/security/advisories/new), or by
email to security@blood-spark.dev. Don't open a public issue, discussion or pull request
for it.

Include what you can of:

- the commit or checkout you're on, and your platform;
- what an attacker needs to control: a query string, a Spark Connect server's response, a
  config value;
- a minimal way to reproduce it.

There are no tagged releases yet; a fix lands on `main`.

## In scope

The Blood code in this repository: `spark/` (the gRPC client, the relation builder, Arrow
decoding), `apps/bspark` (the CLI), and the generated Protobuf code they depend on. A
request built for the wrong session, a crash or hang on a malformed server response, or a
bound (such as the 100-row cap in `collect`) that doesn't actually hold, are all in scope.

## Not in scope

- **A fault in Blood itself**, its compiler, standard library, `pkg/grpc` or `pkg/arrow`.
  Report it to [the Blood project](https://github.com/anomalyco/blood).
- **A fault in Apache Spark or Spark Connect.** Report it to the Spark project.
- **The documentation site** (`docs/`). A fault there is a bug: open an issue.

## Before relying on this for anything sensitive

This is pre-alpha with no compatibility promise yet (see the [Guide](https://blood-spark.dev/)).
The examples here run over local plaintext without authentication.
See [Handling failures](https://blood-spark.dev/guide/sessions#handling-failures)
for client checks. The SELECT prefix check does not sanitize SQL. Enforce
permissions on the server.
