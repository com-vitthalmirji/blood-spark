#!/usr/bin/env node
// Writes docs/api/index.md from the live `blood map --docs` output, so the published API
// reference can never say something the compiler itself disagrees with. Nothing this script
// writes is checked into git: it runs before every `vitepress dev` and `vitepress build`.
import { compatibilityPage } from './compatibility.mjs'
import { execFileSync } from 'node:child_process'
import { mkdirSync, writeFileSync } from 'node:fs'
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

function renderPage(items) {
  const lines = [
    '# API reference',
    '',
    'See [Spark compatibility](./compatibility) for tested inputs and known limits.',
    '',
    'Every public function, type and constant in the Spark client and ' +
      '`apps/bspark/main.blood`. If this ever disagrees with what Blood itself reports for ' +
      'your checkout, trust the compiler and open an issue.',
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
