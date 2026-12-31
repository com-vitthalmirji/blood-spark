import { readFileSync } from 'node:fs'
import { join } from 'node:path'

const code = name => '`' + name + '`'
const repo = 'https://github.com/com-vitthalmirji/blood-spark/blob/main'

export function compatibilityPage(root, functions) {
  const read = path => readFileSync(join(root, path), 'utf8')
  const { blood, spark, cases, unverified } = JSON.parse(read('tests/compatibility.json'))
  const toolchain = read('workspace.blood').match(/toolchain:\s*"([^"]+)"/)?.[1]
  const server = read('tests/pom.xml').match(/<artifactId>spark-connect_[^<]+<\/artifactId>\s*<version>([^<]+)/)?.[1]
  if (toolchain !== blood || server !== spark) throw new Error('Review compatibility for the new toolchain or server')

  const names = new Set(functions.map(item => item.name.replace(/^spark\./, '')))
  const pending = new Set(unverified)
  const covered = new Set()
  const calls = read('tests/batch.blood').split('\n').map(line => line.trimStart())
  const copies = read('scripts/integration.sh').split('\n').filter(line => line.trimStart().startsWith('cp '))
  const evidence = new Set()
  const rows = []
  for (const { test, operations, result, scope } of cases) {
    // No silent divergences. A differing behavior needs an explicit opt-in design first.
    if (!['Matches', 'Unsupported'].includes(result) || !scope.trim() || !operations.length)
      throw new Error(`Invalid compatibility case ${test}`)
    const match = /^(\w+)\.(verify\w*)$/.exec(test)
    if (!match) throw new Error(`Invalid test name ${test}`)
    const [, file, fn] = match
    const path = `tests/${file}.blood`
    const line = read(path).split('\n').findIndex(s =>
      s.startsWith('pub fn ' + fn + '(') || s.startsWith('priv fn ' + fn + '('))
    const copied = copies.some(s => s.includes('"$ROOT/' + path + '"'))
    const called = calls.some(s => s.startsWith(fn + '(mut c)') || s.startsWith(fn + '(mut c,'))
    if (line < 0 || !copied || !called)
      throw new Error(`Missing live test or caller for ${test}`)
    for (const op of operations) {
      if (!names.has(op) || pending.has(op)) throw new Error(`Unknown or conflicting operation ${op}`)
      const key = JSON.stringify([op, test, scope])
      if (evidence.has(key)) throw new Error(`Duplicate compatibility declaration for ${op} in ${test}`)
      evidence.add(key)
      covered.add(op)
    }
    const link = `[${fn}](${repo}/${path}#L${line + 1})`
    rows.push(`| ${operations.map(code).join(', ')} | ${result} | ${scope} | ${link} |`)
  }
  for (const op of pending) if (!names.has(op)) throw new Error(`Stale operation ${op}`)
  for (const op of names) if (!pending.has(op) && !covered.has(op)) throw new Error(`Missing compatibility declaration for ${op}`)

  return [
    '# Spark compatibility',
    '',
    `Blood ${blood} and Spark Connect ${spark}. The live suite covers ${covered.size} of ${names.size} public client functions in this inventory.`,
    '',
    'Matches means the listed inputs produce the expected values or errors. Unsupported means the client rejects that input. Other combinations and versions remain unverified.',
    '',
    'Blood builds plans locally. Spark resolves columns and runs the expressions. Reads require Net, Poll and Clock and can fail on the server, in transport or while decoding a bounded result. See the [API signatures](./) and [result limits](/project/limits).',
    '',
    '| Operations | Result | Tested inputs | Live test |',
    '| --- | --- | --- | --- |',
    ...rows,
    '',
    'Matching rows can have different logical plans. Spark distinguishes full-row deduplication from SQL UNION DISTINCT and count(1L) from count(*). The tests check rows independently.',
    '',
    '## Unverified in this inventory',
    '',
    'These functions have no input-specific declaration here yet. Some have separate unit or integration tests. Generated protocol functions, the CLI and local engines are outside this inventory.',
    '',
    [...pending].sort().map(code).join(', '),
    '',
  ].join('\n')
}
