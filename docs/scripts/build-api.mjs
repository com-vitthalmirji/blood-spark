#!/usr/bin/env node
// Writes docs/api/index.md from the live `blood map --docs` output, so the published API
// reference can never say something the compiler itself disagrees with. Nothing this script
// writes is checked into git: it runs before every `vitepress dev` and `vitepress build`.
import { execFileSync } from 'node:child_process'
import { mkdirSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../..', import.meta.url))
const out = join(root, 'docs/api/index.md')

const raw = execFileSync('blood', ['map', 'spark/relation.blood', 'spark/analysis.blood',
  'spark/transform.blood', 'spark/rows.blood', 'spark/write.blood', 'apps/bspark/main.blood', '--docs'], {
  cwd: root,
  encoding: 'utf8',
})

/** One `blood map --docs` output file section: its heading and each `pub` item under it. */
function parseSections(text) {
  const sections = []
  let current = null
  for (const line of text.split('\n')) {
    const heading = /^([\w./-]+\.blood):$/.exec(line)
    if (heading) {
      current = { file: heading[1], items: [] }
      sections.push(current)
      continue
    }
    const item = current && /^ {2}(.+)$/.exec(line)
    if (!item) continue
    const text = item[1]
    const commentAt = text.indexOf('  // ')
    const signature = commentAt === -1 ? text : text.slice(0, commentAt)
    const doc = commentAt === -1 ? null : text.slice(commentAt + 5)
    current.items.push({ signature, doc })
  }
  return sections
}

function renderPage(sections) {
  const lines = [
    '# API reference',
    '',
    'Every public function, type and constant in the Spark client and ' +
      '`apps/bspark/main.blood`. If this ever disagrees with what Blood itself reports for ' +
      'your checkout, trust the compiler and open an issue.',
  ]
  for (const { file, items } of sections) {
    lines.push('', `## \`${file}\``)
    for (const { signature, doc } of items) {
      lines.push('', '```blood', signature, '```')
      if (doc) lines.push('', doc)
    }
  }
  return lines.join('\n') + '\n'
}

mkdirSync(dirname(out), { recursive: true })
writeFileSync(out, renderPage(parseSections(raw)))
console.log(`wrote ${out}`)
