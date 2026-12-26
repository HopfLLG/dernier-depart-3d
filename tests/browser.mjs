// Spielt die Technikprobe in Chrome durch. Aufruf: node tests/browser.mjs [ordner fuer Bilder]
// Ein kleiner Nachbau des Servers prueft Klassencode, abgelaufene Links und Ausfall.
import { createServer } from 'node:http'
import { spawn } from 'node:child_process'
import { readFileSync, writeFileSync, mkdirSync, mkdtempSync, rmSync, existsSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { gzipSync, deflateRawSync, crc32 } from 'node:zlib'
import { join, extname, dirname } from 'node:path'
import { tmpdir } from 'node:os'
import { fileURLToPath } from 'node:url'

const WEB = join(dirname(fileURLToPath(import.meta.url)), '..', 'bau', 'web')
const BILDER = process.argv[2]
const CHROME = process.env.CHROME ?? ['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome'].find(existsSync)
const GPU = process.env.GPU === 'software' ? ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] : process.platform === 'darwin' ? ['--use-angle=metal'] : ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist']
const LANGSAM = GPU.includes('--use-angle=swiftshader') // ohne Grafikkarte: weniger Pixel, nur Stufe 2
const CODE = '12345678'
let fehler = 0
const pruefe = (name, ok, info = '') => { if (!ok) fehler++; console.log(ok ? 'ok     ' : 'FEHLER ', name, ok ? '' : info) }
const pause = (ms) => new Promise((r) => setTimeout(r, ms))

// winziges ZIP mit einem Satz als Demotext
function zip(name, inhalt) {
  const d = Buffer.from(inhalt), k = deflateRawSync(d), n = Buffer.from(name), c = crc32(d)
  const l = Buffer.alloc(30); l.writeUInt32LE(0x04034b50, 0); l.writeUInt16LE(20, 4); l.writeUInt16LE(8, 8); l.writeUInt32LE(c, 14); l.writeUInt32LE(k.length, 18); l.writeUInt32LE(d.length, 22); l.writeUInt16LE(n.length, 26)
  const z = Buffer.alloc(46); z.writeUInt32LE(0x02014b50, 0); z.writeUInt16LE(20, 4); z.writeUInt16LE(20, 6); z.writeUInt16LE(8, 10); z.writeUInt32LE(c, 16); z.writeUInt32LE(k.length, 20); z.writeUInt32LE(d.length, 24); z.writeUInt16LE(n.length, 28)
  const e = Buffer.alloc(22); e.writeUInt32LE(0x06054b50, 0); e.writeUInt16LE(1, 8); e.writeUInt16LE(1, 10); e.writeUInt32LE(46 + n.length, 12); e.writeUInt32LE(30 + n.length + k.length, 16)
  return Buffer.concat([l, n, k, z, n, e])
}
const paket = zip('texte.json', JSON.stringify({ saetze: ['Demotext aus dem Paket.'] }))
let serverAn = true, geholt = [], marke = null
const TYP = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json', '.png': 'image/png' }
const server = createServer(async (req, res) => {
  const u = new URL(req.url, 'http://x'); geholt.push(u.pathname)
  const json = (s, w) => { res.writeHead(s, { 'content-type': 'application/json' }); res.end(JSON.stringify(w)) }
  if (u.pathname === '/functions/v1/paket') {
    let t = ''; for await (const x of req) t += x
    if (!serverAn) return json(503, {})
    if (JSON.parse(t).code !== CODE) return json(403, {})
    marke = Math.random().toString(36).slice(2)
    return json(200, { url: `${basis}geheim.zip?token=${marke}`, sha256: createHash('sha256').update(paket).digest('hex') })
  }
  if (u.pathname === '/geheim.zip') {
    if (!marke || u.searchParams.get('token') !== marke) return json(400, {})
    marke = null; res.writeHead(200); return res.end(paket)
  }
  if (u.pathname === '/konfig.json') return json(200, { ...JSON.parse(readFileSync(join(WEB, 'konfig.json'))), supabase_url: basis, supabase_key: 'demo' })
  try {
    const d = readFileSync(join(WEB, u.pathname === '/' ? 'index.html' : u.pathname))
    const z = u.pathname.endsWith('.wasm') && (req.headers['accept-encoding'] ?? '').includes('gzip')
    res.writeHead(200, { 'content-type': TYP[extname(u.pathname) || '.html'] ?? 'application/octet-stream', ...(z ? { 'content-encoding': 'gzip' } : {}) }); res.end(z ? gzipSync(d, { level: 1 }) : d)
  } catch { res.writeHead(404); res.end() }
})
await new Promise((r) => server.listen(0, '127.0.0.1', r))
const basis = `http://127.0.0.1:${server.address().port}/`

const profil = mkdtempSync(join(tmpdir(), 'probe-'))
const chrome = spawn(CHROME, ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profil}`, '--no-first-run', '--window-size=1080,810', '--mute-audio', '--autoplay-policy=user-gesture-required', ...(process.env.CI ? ['--no-sandbox'] : []), ...GPU, 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] })
process.once('exit', () => { try { chrome.kill() } catch { /* schon beendet */ } })
const wsUrl = await new Promise((r) => { let s = ''; chrome.stderr.on('data', (d) => { s += d; const m = s.match(/ws:\/\/\S+/); if (m) r(m[0]) }) })
const seite = (await (await fetch(`http://127.0.0.1:${new URL(wsUrl).port}/json/list`)).json()).find((t) => t.type === 'page')
const ws = new WebSocket(seite.webSocketDebuggerUrl)
await new Promise((r) => ws.addEventListener('open', r))
let id = 0; const offen = new Map(), konsole = []
ws.addEventListener('message', (e) => {
  const m = JSON.parse(e.data)
  if (m.id) { offen.get(m.id)?.(m); offen.delete(m.id) }
  if (m.method === 'Runtime.exceptionThrown') konsole.push(m.params.exceptionDetails.exception?.description ?? m.params.exceptionDetails.text)
  if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error') konsole.push(m.params.args.map((a) => a.value ?? a.description).join(' '))
})
const sende = (method, params = {}) => new Promise((r) => { const n = ++id; offen.set(n, r); ws.send(JSON.stringify({ id: n, method, params })) })
const js = async (x) => (await sende('Runtime.evaluate', { expression: x, returnByValue: true, awaitPromise: true })).result?.result?.value
const p = () => js('window.__probe')
async function bis(was, fn, ms = LANGSAM ? 180000 : 60000) {
  const ende = Date.now() + ms
  for (;;) { const w = await p(); if (w && fn(w)) return w; if (Date.now() > ende) { await bild('fehler'); console.log(JSON.stringify(w), konsole.slice(-5).join('\n')); throw new Error('Nicht eingetreten: ' + was) } await pause(150) }
}
async function bild(name) {
  if (!BILDER) return
  mkdirSync(BILDER, { recursive: true })
  writeFileSync(join(BILDER, name + '.png'), Buffer.from((await sende('Page.captureScreenshot')).result.data, 'base64'))
}
// Finger statt Maus, wie auf dem iPad. Koordinaten im Spiel -> Seite
async function finger(x, y, nx = x, ny = y) {
  const w = await p(), g = await js('[innerWidth, innerHeight]'), fx = g[0] / w.breite, fy = g[1] / w.hoehe
  await sende('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: x * fx, y: y * fy }] })
  await pause(60)
  if (nx !== x || ny !== y) for (let i = 1; i <= 12; i++) { await sende('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: (x + (nx - x) * i / 12) * fx, y: (y + (ny - y) * i / 12) * fy }] }); await pause(25) }
  await sende('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] })
  await pause(200)
}
const knopf = async (n) => { const w = await bis('Knopf ' + n, (w) => w.knoepfe[n]); await finger(...w.knoepfe[n]) }
// so weit wischen, bis der Ort in der Bildmitte liegt
async function wende(ort) {
  for (let i = 0; i < 8; i++) {
    const w = await p(), z = ort(w)
    let d = Math.atan2(-(z[0] - w.x), -(z[1] - w.z)) - w.drehung
    d = Math.atan2(Math.sin(d), Math.cos(d))
    if (Math.abs(d) < 0.25) return
    const px = Math.max(-420, Math.min(420, d / 0.0032))
    await finger(540 - px / 2, 400, 540 + px / 2, 400); await pause(700)
  }
}
const laden = async (suche = '?probe') => { await sende('Page.navigate', { url: 'about:blank' }); await pause(300); await sende('Page.navigate', { url: basis + suche }); await bis('Titel', (w) => w.knoepfe.start, 120000) }

await sende('Runtime.enable'); await sende('Page.enable')
await sende('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 })
await sende('Emulation.setDeviceMetricsOverride', { width: 1080, height: 810, deviceScaleFactor: LANGSAM ? 0.5 : 2, mobile: true })
try {
  await laden()
  pruefe('Browserspeicher ist dauerhaft', (await p()).bestaendig)
  await pause(800); await bild('1-titel')
  await knopf('start')
  for (const z of '99999999') await knopf('taste_' + z)
  await bild('2-code')
  await knopf('taste_OK')
  await bis('Ablehnung', (w) => w.meldung.includes('stimmt nicht'))
  pruefe('Falscher Code wird abgelehnt', !geholt.includes('/geheim.zip'))
  serverAn = false
  for (const z of CODE) await knopf('taste_' + z)
  await knopf('taste_OK'); await bis('Ausfall', (w) => w.meldung.includes('antwortet nicht'))
  pruefe('Serverausfall wird gemeldet', true)
  serverAn = true
  for (const z of CODE) await knopf('taste_' + z)
  await knopf('taste_OK')
  await bis('Spiel', (w) => w.knoepfe.lauf)
  pruefe('Richtiger Code lädt das Paket', geholt.includes('/geheim.zip'))
  pruefe('Link gilt kein zweites Mal', (await fetch(basis + 'geheim.zip?token=alt')).status === 400)
  await pause(1500); await bild('3-raum')
  console.log('        ', JSON.stringify((await p()).grafik), 'fps', Math.round((await p()).fps))

  let v = await p()
  await finger(540, 400, 340, 400); let n = await bis('Drehung', (w) => Math.abs(w.drehung - v.drehung) > 0.3); await pause(600); n = await p()
  pruefe('Wischen nach links dreht nach rechts', n.drehung < v.drehung)
  pruefe('Wischen dreht im richtigen Maß (Finger zählt nur einmal)', Math.abs(v.drehung - n.drehung - 0.64) < 0.08, String(v.drehung - n.drehung))
  await finger(340, 400, 540, 400); await pause(600)
  v = await p(); await finger(540, 640); await bis('Gehen', (w) => w.geht); n = await bis('Ankunft', (w) => !w.geht)
  pruefe('Tippen auf den Boden geht hin', Math.hypot(n.x - v.x, n.z - v.z) > 0.5, JSON.stringify([v.x, v.z, n.x, n.z]))

  for (let i = 0; i < 12 && !(await p()).dialog; i++) {
    await wende((w) => w.figur_ort)
    const w = await p(); if (w.figur) { await finger(...w.figur); await pause(LANGSAM ? 12000 : 3500) }
  }
  n = await bis('Dialog', (w) => w.dialog)
  pruefe('Figur spricht den Text aus dem Paket', n.dialog === 'Demotext aus dem Paket.', n.dialog)
  await pause(900); await bild('4-dialog'); await knopf('weiter')

  for (let i = 0; i < 6 && !(await p()).offen; i++) {
    await wende(() => [12, 3.5])
    const w = await p(); if (w.tuer) { await finger(...w.tuer); await pause(LANGSAM ? 15000 : 5000) }
  }
  await bis('Tür offen', (w) => w.offen)
  pruefe('Kapitelpaket wird erst an der Tür geladen', geholt.includes('/kapitel2.pck'))
  await pause(1800); await bild('5-tuer')
  await finger(540, 460); await pause(300); await bis('Ankunft', (w) => !w.geht); await pause(400)
  await finger(540, 520); await pause(300); await bis('Ankunft', (w) => !w.geht); await pause(700); await bild('6-kapitel')
  pruefe('Kapitelraum ist begehbar', (await p()).x > 12, JSON.stringify(await p()))
  await pause(1500)

  geholt = []; serverAn = false
  await laden('?probe&lauf=12')
  await knopf('start'); await bis('Spiel', (w) => w.knoepfe.lauf); await bis('Tür wieder offen', (w) => w.offen)
  pruefe('Neuladen: Spielstand, Tür und Pakete aus dem Speicher, auch ohne Server', !geholt.includes('/geheim.zip') && !geholt.includes('/kapitel2.pck'), geholt.join(' '))

  for (let i = 2; i <= (LANGSAM ? 2 : 6); i++) {
    await knopf('mehr'); await bis('Stufe ' + i, (w) => w.stufe === i, 120000); await pause(2500)
    const w = await p(); console.log('         Stufe', i, JSON.stringify(w.grafik), 'fps', Math.round(w.fps)); if (i === 4) await bild('7-last')
  }
  for (let i = 0; i < (LANGSAM ? 1 : 5); i++) await knopf('weniger')
  await knopf('lauf'); await bis('Lauf', (w) => w.lauf); await pause(6000)
  await laden('?probe&lauf=12'); await pause(500); await bild('8-abbruch')
  await knopf('start'); await knopf('lauf'); await bis('Lauf', (w) => w.lauf); await bis('Bericht', (w) => w.knoepfe.zu, 60000)
  await pause(300); await bild('9-bericht'); pruefe('Messlauf endet mit Bericht', true)
  pruefe('keine Fehler in der Konsole', konsole.length === 0, konsole.join('\n'))
} catch (e) { fehler++; console.log('FEHLER ', e.message) }
ws.close(); server.close()
await new Promise((r) => { chrome.once('exit', r); chrome.kill() })
rmSync(profil, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 })
console.log(fehler ? `${fehler} Fehler` : 'Alles in Ordnung')
process.exit(fehler ? 1 : 0)
