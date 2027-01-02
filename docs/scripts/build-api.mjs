#!/usr/bin/env node
// Writes docs/api/index.md from the live `blood map --docs` output, so the published API
// reference can never say something the compiler itself disagrees with. Nothing this script
// writes is checked into git: it runs before every `vitepress dev` and `vitepress build`.
import { compatibilityPage } from './compatibility.mjs'
import { execFileSync } from 'node:child_process'
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../..', import.meta.url))
const out = join(root, 'docs/api/index.md')

const raw = execFileSync('blood', ['map', 'spark', 'apps/bspark', '--docs', '--json'], {
  maxBuffer: 8 * 1024 * 1024,
  cwd: root,
  encoding: 'utf8',
})

const { sigs, skipped } = JSON.parse(raw)
if (skipped) throw new Error(`Incomplete Blood map, skipped ${skipped} entries`)
const items = sigs.filter(item => item.visibility === 'pub' && !item.file.startsWith('spark/src/generated/'))

function versionNote() {
  const starter = readFileSync(join(root, 'examples/first_query/package.blood'), 'utf8')
  const tag = starter.match(/tag:\s*"(v[\d.]+)"/)?.[1]
  const compiler = starter.match(/toolchain:\s*"([\d.]+)"/)?.[1]
  if (!tag || !compiler) throw new Error('Review the standalone starter version in the API reference')

  // Source archives have no Git metadata. The signatures still come from the local files.
  const repo = 'https://github.com/com-vitthalmirji/blood-spark'
  let source = 'this source checkout'
  try {
    const sha = execFileSync('git', ['rev-parse', 'HEAD'], {
      cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'],
    }).trim()
    source = `[source revision ${sha.slice(0, 7)}](${repo}/tree/${sha})`
  } catch {
    // Keep the checkout description when Git is unavailable.
  }
  const notes = [
    `These signatures come from ${source}. The [standalone starter](/guide/getting-started#first-query) uses [${tag}](${repo}/tree/${tag}/spark) with Blood ${compiler}.`,
  ]
  if (tag === 'v0.3.0') {
    notes.push('', 'Both support `query` and `collect`. For `union_by_name` and `collect_projected`, use the [source build](/guide/installation#build-from-source).')
  }
  return notes
}

function renderPage(items) {
  const lines = [
    '# API reference',
    '',
    ...versionNote(),
    '',
    'See [Spark compatibility](./compatibility) for tested inputs and known limits.',
    '',
    'The compiler generates these signatures from the Spark client and CLI. Generated protocol modules are excluded.',
  ]
  let current
  for (const { file, sig, doc } of items) {
    if (file !== current) {
      current = file
      lines.push('', `## \`${file}\``)
    }
    lines.push('', '```blood', sig, '```')
    if (doc) lines.push('', doc)
  }
  return lines.join('\n') + '\n'
}

mkdirSync(dirname(out), { recursive: true })
const functions = items.filter(item => item.kind === 'fn' && item.file.startsWith('spark/'))
writeFileSync(join(dirname(out), 'compatibility.md'), compatibilityPage(root, functions))
writeFileSync(out, renderPage(items))
console.log(`wrote ${out}`)
