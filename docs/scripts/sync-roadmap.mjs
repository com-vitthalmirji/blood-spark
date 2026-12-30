#!/usr/bin/env node
// Regenerates the roadmap tables in docs/project/roadmap.md from the repository's open
// GitHub issues. The page keeps its hand-written intro and notes; only the region between
// the roadmap markers is replaced. Run by .github/workflows/roadmap-sync.yml twice a day.
import { execFileSync } from 'node:child_process'
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../..', import.meta.url))
const repo = 'com-vitthalmirji/blood-spark'
const roadmapPath = join(root, 'docs/project/roadmap.md')
const startMarker = '<!-- roadmap:start -->'
const endMarker = '<!-- roadmap:end -->'

const token =
  process.env.GITHUB_TOKEN ||
  process.env.GH_TOKEN ||
  execFileSync('gh', ['auth', 'token'], { encoding: 'utf8' }).trim()

async function fetchOpenIssues() {
  const issues = []
  for (let page = 1; ; page++) {
    const url = `https://api.github.com/repos/${repo}/issues?state=open&per_page=100&page=${page}`
    const res = await fetch(url, {
      headers: {
        Accept: 'application/vnd.github+json',
        Authorization: `Bearer ${token}`,
        'X-GitHub-Api-Version': '2022-11-28',
      },
    })
    if (!res.ok) throw new Error(`GitHub API ${res.status} for ${url}`)
    const batch = await res.json()
    issues.push(...batch.filter((issue) => !issue.pull_request))
    if (batch.length < 100) break
  }
  return [...new Map(issues.map((issue) => [issue.number, issue])).values()]
}

const groups = [
  {
    key: 'trust',
    title: 'Correctness and trust',
    badge: 'danger',
    description: 'Bugs, correctness gaps and high-priority fixes.',
  },
  {
    key: 'client',
    title: 'Spark client and query surface',
    badge: 'tip',
    description: 'The Blood API, query builder, reads, writes and bspark CLI.',
  },
  {
    key: 'engine',
    title: 'Local engine and accelerator',
    badge: 'info',
    description: 'Running queries locally in Blood and speeding up Spark with Blood operators.',
  },
  {
    key: 'delivery',
    title: 'Build and maintenance',
    badge: 'info',
    description: 'Build tooling, CI, documentation and project housekeeping.',
  },
]

function groupOf(issue) {
  const labels = new Set(issue.labels.map((label) => label.name))
  if (
    labels.has('bug') ||
    labels.has('priority: urgent') ||
    labels.has('priority: high') ||
    labels.has('stack-safety')
  ) {
    return 'trust'
  }
  if (labels.has('engine')) return 'engine'
  if (
    labels.has('spark') ||
    labels.has('bspark') ||
    labels.has('architecture') ||
    labels.has('api-contract')
  ) {
    return 'client'
  }
  return 'delivery'
}

function escapeCell(text) {
  return String(text).replaceAll('|', '\\|').replaceAll('\n', ' ')
}

function renderTable(issues) {
  const rows = issues
    .sort((a, b) => a.number - b.number)
    .map((issue) => `| [#${issue.number}](${issue.html_url}) | ${escapeCell(issue.title)} |`)
  return ['| Issue | Title |', '|---|---|', ...rows].join('\n')
}

function renderGrid(issues) {
  const byGroup = new Map(groups.map((group) => [group.key, []]))
  for (const issue of issues) byGroup.get(groupOf(issue)).push(issue)

  return groups
    .filter((group) => byGroup.get(group.key).length > 0)
    .map((group) => {
      const items = byGroup.get(group.key)
      const count = `${items.length} ${items.length === 1 ? 'issue' : 'issues'}`
      return [
        `### ${group.title} <Badge type="${group.badge}" text="${count}" />`,
        '',
        group.description,
        '',
        renderTable(items),
      ].join('\n')
    })
    .join('\n\n')
}

const issues = await fetchOpenIssues()
const generated = renderGrid(issues)

const page = readFileSync(roadmapPath, 'utf8')
const start = page.indexOf(startMarker)
const end = page.indexOf(endMarker)
if (start === -1 || end === -1 || end < start) {
  throw new Error(`missing ${startMarker} / ${endMarker} markers in docs/project/roadmap.md`)
}

const next =
  page.slice(0, start + startMarker.length) + '\n' + generated + '\n' + page.slice(end)

writeFileSync(roadmapPath, next)
console.log(`roadmap: ${issues.length} open issues across ${groups.length} groups`)
