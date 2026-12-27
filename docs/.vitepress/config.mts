import { readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { defineConfig } from 'vitepress'

// GitHub Pages serves a project site under its repository name.
const base = '/blood-spark/'
const repo = 'https://github.com/com-vitthalmirji/blood-spark'

// Shiki matches a fenced code block's language against this grammar's `name`, lowercase,
// so a ```blood fence needs it lowercase even though the TextMate file's display name is "Blood".
const bloodGrammar = {
  ...JSON.parse(readFileSync(fileURLToPath(new URL('./languages/blood.tmLanguage.json', import.meta.url)), 'utf8')),
  name: 'blood',
}

export default defineConfig({
  base,
  title: 'blood-spark',
  description: 'A pure Blood client for Apache Spark Connect: no subprocess, no other language in the path.',
  cleanUrls: true,
  lastUpdated: true,
  head: [
    ['link', { rel: 'icon', type: 'image/svg+xml', media: '(prefers-color-scheme: light)', href: `${base}favicon.svg` }],
    ['link', { rel: 'icon', type: 'image/svg+xml', media: '(prefers-color-scheme: dark)', href: `${base}favicon-dark.svg` }],
  ],
  markdown: {
    languages: [bloodGrammar],
  },
  themeConfig: {
    logo: { light: '/favicon.svg', dark: '/favicon-dark.svg' },
    nav: [
      { text: 'Guide', link: '/guide/getting-started' },
      { text: 'API reference', link: '/api/' },
      { text: 'Roadmap', link: '/project/roadmap' },
      { text: 'Source', link: repo },
    ],
    sidebar: {
      '/guide/': [
        {
          text: 'Guide',
          items: [
            { text: 'Getting started', link: '/guide/getting-started' },
            { text: 'Running queries', link: '/guide/queries' },
            { text: 'Word count across Python, Scala and Blood', link: '/guide/word-count' },
            { text: 'Sessions', link: '/guide/sessions' },
            { text: 'Configuration', link: '/guide/configuration' },
            { text: 'Wiring', link: '/guide/wiring' },
            { text: 'Testing', link: '/guide/testing' },
            { text: 'Errors and scope', link: '/guide/errors' },
          ],
        },
      ],
      '/project/': [
        {
          text: 'Project',
          items: [{ text: 'Roadmap', link: '/project/roadmap' }],
        },
      ],
    },
    socialLinks: [{ icon: 'github', link: repo }],
    search: { provider: 'local' },
    footer: {
      message: 'Not affiliated with, endorsed by, or sponsored by the Apache Software Foundation or Anomaly. Apache Spark and Blood are trademarks of their respective owners.',
      copyright: 'Made with ❤️ by <a href="https://vitthalmirji.com/" target="_blank" rel="noopener">Vitthal Mirji</a>',
    },
  },
})
