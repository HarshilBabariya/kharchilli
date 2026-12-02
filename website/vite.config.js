import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import { createHash } from 'node:crypto'
import { existsSync, readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

const pubspec = readFileSync(new URL('../pubspec.yaml', import.meta.url), 'utf8')
const version = pubspec.match(/^version: ([^+\s]+)/m)[1].replace(/\.0$/, '')
const repo = process.env.GITHUB_REPOSITORY ?? 'HarshilBabariya/housequest'
const [owner, name] = repo.split('/')
const downloads = new URL('./public/downloads/', import.meta.url)
const apk = (existsSync(downloads) ? readdirSync(downloads) : []).find((file) => file.endsWith('.apk'))
const apkPath = apk ? new URL(apk, downloads) : null
const megabytes = apkPath ? Math.round(statSync(apkPath).size / 1048576) : 0
const apkSha256 = apkPath ? createHash('sha256').update(readFileSync(apkPath)).digest('hex') : ''

// Link previews (WhatsApp, Telegram, X) only follow full addresses, so index.html writes %SITE% where it needs one.
const site = `https://${owner.toLowerCase()}.github.io/${name}/`
const fullAddresses = {
  name: 'full-addresses',
  transformIndexHtml: {
    order: 'pre',
    handler: (html) => html.replaceAll('%SITE%', site)
  }
}

const emitReleaseMeta = {
  name: 'emit-release-meta',
  writeBundle(options) {
    const outDir = options.dir || 'dist'
    const meta = {
      version,
      downloadUrl: `${site}downloads/${apk ?? 'Gharcha.apk'}`,
      pageUrl: `${site}#download`,
      megabytes,
      sha256: apkSha256
    }
    writeFileSync(join(outDir, 'version.json'), JSON.stringify(meta, null, 2))
    const today = new Date().toISOString().slice(0, 10)
    const sitemap = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
  <url>
    <loc>${site}</loc>
    <lastmod>${today}</lastmod>
    <changefreq>weekly</changefreq>
    <priority>1.0</priority>
  </url>
  <url>
    <loc>${site}privacy.html</loc>
    <lastmod>${today}</lastmod>
    <changefreq>monthly</changefreq>
    <priority>0.4</priority>
  </url>
</urlset>
`
    writeFileSync(join(outDir, 'sitemap.xml'), sitemap)
  }
}

export default defineConfig({
  base: `/${name}/`,
  plugins: [react(), fullAddresses, emitReleaseMeta],
  define: {
    __APP_VERSION__: JSON.stringify(version),
    __REPO__: JSON.stringify(repo),
    __APK__: JSON.stringify(apk ?? 'Gharcha.apk'),
    __APK_MB__: megabytes,
    __APK_SHA__: JSON.stringify(apkSha256)
  }
})
