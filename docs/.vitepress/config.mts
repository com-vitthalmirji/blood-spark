import { readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { defineConfig } from 'vitepress'
import { withMermaid } from 'vitepress-plugin-mermaid'

const site = 'https://blood-spark.dev/'
const preview = `${site}social-preview.png`
const previewAlt = 'blood-spark. Apache Spark, straight from Blood. No JVM gateway. No subprocess.'
const repo = 'https://github.com/com-vitthalmirji/blood-spark'

// Shiki matches a fenced code block's language against this grammar's `name`, lowercase,
// so a ```blood fence needs it lowercase even though the TextMate file's display name is "Blood".
const bloodGrammar = {
  ...JSON.parse(readFileSync(fileURLToPath(new URL('./languages/blood.tmLanguage.json', import.meta.url)), 'utf8')),
  name: 'blood',
}

export default withMermaid(defineConfig({
  title: 'blood-spark',
  description: 'A pure Blood client for Apache Spark Connect: no subprocess, no other language in the path.',
  cleanUrls: true,
  lastUpdated: true,
  srcExclude: ['project/roadmap-issues.md'],
  head: [
    ['link', { rel: 'icon', type: 'image/svg+xml', media: '(prefers-color-scheme: light)', href: '/favicon.svg' }],
    ['link', { rel: 'icon', type: 'image/svg+xml', media: '(prefers-color-scheme: dark)', href: '/favicon-dark.svg' }],
  ],
  transformHead({ pageData, title, description }) {
    if (pageData.isNotFound) return
    const path = pageData.relativePath.replace(/(^|\/)index\.md$/, '$1').replace(/\.md$/, '')
    return [
      ['link', { rel: 'canonical', href: site + path }],
      ['meta', { property: 'og:type', content: 'website' }],
      ['meta', { property: 'og:site_name', content: 'blood-spark' }],
      ['meta', { property: 'og:url', content: site + path }],
      ['meta', { property: 'og:title', content: title }],
      ['meta', { property: 'og:description', content: description }],
      ['meta', { property: 'og:image', content: preview }],
      ['meta', { property: 'og:image:width', content: '1280' }],
      ['meta', { property: 'og:image:height', content: '640' }],
      ['meta', { property: 'og:image:alt', content: previewAlt }],
      ['meta', { name: 'twitter:card', content: 'summary_large_image' }],
      ['meta', { name: 'twitter:title', content: title }],
      ['meta', { name: 'twitter:description', content: description }],
      ['meta', { name: 'twitter:image', content: preview }],
      ['meta', { name: 'twitter:image:alt', content: previewAlt }],
    ]
  },
  markdown: {
    languages: [bloodGrammar],
  },
  themeConfig: {
    logo: { light: '/favicon.svg', dark: '/favicon-dark.svg' },
    nav: [
      { text: 'Guide', link: '/guide/getting-started' },
      { text: 'API reference', link: '/api/' },
      { text: 'Scripts', link: '/reference/scripts' },
      { text: 'Sponsor', link: '/sponsor' },
      {
        text: 'Project',
        items: [
          { text: 'Architecture', link: '/project/architecture' },
          { text: 'Testing', link: '/project/testing' },
          { text: 'Limits', link: '/project/limits' },
          { text: 'Contributing', link: '/project/contributing' },
          { text: 'Website', link: '/project/website' },
          { text: 'Roadmap', link: '/project/roadmap' },
        ],
      },
      { text: 'Source', link: repo },
    ],
    sidebar: {
      '/guide/': [
        {
          text: 'Guide',
          items: [
            { text: 'Try it in 5 minutes', link: '/guide/getting-started' },
            { text: 'Installation', link: '/guide/installation' },
            { text: 'Running queries', link: '/guide/queries' },
            { text: 'Examples', link: '/guide/examples' },
            { text: 'Sessions', link: '/guide/sessions' },
            { text: 'Configuration', link: '/guide/configuration' },
          ],
        },
      ],
      '/project/': [
        {
          text: 'Project',
          items: [
            { text: 'Architecture', link: '/project/architecture' },
            { text: 'Testing', link: '/project/testing' },
            { text: 'Limits', link: '/project/limits' },
            { text: 'Contributing', link: '/project/contributing' },
            { text: 'Website', link: '/project/website' },
            { text: 'Roadmap', link: '/project/roadmap' },
          ],
        },
      ],
      '/reference/': [
        {
          text: 'Reference',
          items: [{ text: 'Scripts', link: '/reference/scripts' }],
        },
      ],
    },
    socialLinks: [{ icon: 'github', link: repo }],
    search: { provider: 'local' },
    footer: {
      message: 'Not affiliated with, endorsed by, or sponsored by the Apache Software Foundation or Anomaly. Apache Spark and Blood are trademarks of their respective owners.',
      copyright: 'Built with ❤️ by <a href="https://vitthalmirji.com/" target="_blank" rel="noopener">Vitthal Mirji</a>',
    },
  },
}))
