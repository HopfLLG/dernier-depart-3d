// Gemeinsames Geruest der Browsertests: kleiner Server, Chrome ohne Fenster, Finger statt Maus.
// SAFARI=bau/safari nimmt statt Chrome den Browserkern von Safari (siehe safari.swift, nur macOS).
// BILDER=ordner speichert Bildschirmfotos, GPU=software rechnet ohne Grafikkarte.
import { createServer } from 'node:http'
import { spawn } from 'node:child_process'
import { createInterface } from 'node:readline'
import { readFileSync, writeFileSync, mkdirSync, mkdtempSync, rmSync, existsSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { gzipSync, deflateRawSync, crc32 } from 'node:zlib'
import { resolve, join, extname, dirname } from 'node:path'
import { tmpdir } from 'node:os'
import { fileURLToPath } from 'node:url'

const WEB = join(dirname(fileURLToPath(import.meta.url)), '..', 'bau', 'web')
const BILDER = process.env.BILDER
const CHROME = process.env.CHROME ?? ['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome'].find(existsSync)
const GPU = process.env.GPU === 'software' ? ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] : process.platform === 'darwin' ? ['--use-angle=metal'] : ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist']
export const LANGSAM = GPU.includes('--use-angle=swiftshader') // ohne Grafikkarte: weniger Pixel, nur Stufe 2
export const CODE = '12345678'
export let fehler = 0
export const pruefe = (name, ok, info = '') => { if (!ok) fehler++; console.log(ok ? 'ok     ' : 'FEHLER ', name, ok ? '' : info) }
export const pause = (ms) => new Promise((r) => setTimeout(r, ms))

// winziges ZIP aus {name: Inhalt}
function zip(dateien) {
  const vorn = [], hinten = []; let ort = 0
  for (const [name, inhalt] of Object.entries(dateien)) {
    const d = Buffer.from(inhalt), k = deflateRawSync(d), n = Buffer.from(name), c = crc32(d)
    const l = Buffer.alloc(30); l.writeUInt32LE(0x04034b50, 0); l.writeUInt16LE(20, 4); l.writeUInt16LE(8, 8); l.writeUInt32LE(c, 14); l.writeUInt32LE(k.length, 18); l.writeUInt32LE(d.length, 22); l.writeUInt16LE(n.length, 26)
    const z = Buffer.alloc(46); z.writeUInt32LE(0x02014b50, 0); z.writeUInt16LE(20, 4); z.writeUInt16LE(20, 6); z.writeUInt16LE(8, 10); z.writeUInt32LE(c, 16); z.writeUInt32LE(k.length, 20); z.writeUInt32LE(d.length, 24); z.writeUInt16LE(n.length, 28); z.writeUInt32LE(ort, 42)
    vorn.push(l, n, k); hinten.push(z, n); ort += 30 + n.length + k.length
  }
  const e = Buffer.alloc(22), h = Buffer.concat(hinten), m = Object.keys(dateien).length
  e.writeUInt32LE(0x06054b50, 0); e.writeUInt16LE(m, 8); e.writeUInt16LE(m, 10); e.writeUInt32LE(h.length, 12); e.writeUInt32LE(ort, 16)
  return Buffer.concat([...vorn, h, e])
}
const GODOT_ = join(WEB, '..', '..', 'godot'), DEMO = readFileSync(join(GODOT_, 'demo', 'drehbuch.json'))
// Stimmenpaket fuer die Demofassung: ein Stueck Musik statt einer Aufnahme, unter der Pruefsumme jedes Satzes
const schluessel = (q, t) => { let h = 0x811c9dc5; for (const c of `${q}|${t.replace(/\{([^|}]+)\|[^}]+\}/g, '$1')}`) h = Math.imul(h ^ c.codePointAt(0), 0x01000193) >>> 0; return h.toString(16).padStart(8, '0') }
const saetze = (x) => x && typeof x === 'object' ? [...('qui' in x && 'fr' in x ? [schluessel(x.qui, x.fr)] : []), ...Object.values(x).flatMap(saetze)] : []
const reden = [...new Set(saetze(JSON.parse(DEMO)))], stueck = readFileSync(join(GODOT_, 'ton', 'musik.mp3')).subarray(0, 21000)
export const PAKETE = {
  testpaket: zip({ 'texte.json': JSON.stringify({ saetze: ['Demotext aus dem Paket.'] }) }),
  drehbuch: zip({ 'drehbuch.json': DEMO }),
  stimmen: zip({ 'lippen.json': JSON.stringify(Object.fromEntries(reden.map((k) => [k, '0369'.repeat(18)]))), ...Object.fromEntries(reden.map((k) => [k + '.mp3', stueck])) }),
}
let paket
export const server_ = { an: true, geholt: [], pakete: [] }
let marke = null
const TYP = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json', '.png': 'image/png' }
const server = createServer(async (req, res) => {
  const u = new URL(req.url, 'http://x'); server_.geholt.push(u.pathname)
  if (server_.weg) return req.socket.destroy()
  // GitHub und Supabase komprimieren ihre Antworten. Der Browser packt sie aus, Godot darf es nicht noch einmal versuchen
  const json = (s, w) => { const z = (req.headers['accept-encoding'] ?? '').includes('gzip'); res.writeHead(s, { 'content-type': 'application/json', ...(z ? { 'content-encoding': 'gzip' } : {}) }); res.end(z ? gzipSync(JSON.stringify(w)) : JSON.stringify(w)) }
  if (u.pathname === '/functions/v1/paket') {
    let t = ''; for await (const x of req) t += x
    if (!server_.an) return json(503, {})
    const w = JSON.parse(t); if (w.code !== CODE) return json(403, {})
    if (server_.ohne?.includes(w.paket) || !PAKETE[w.paket]) return json(404, {})
    if (server_.bremse?.[w.paket]) await new Promise((r) => setTimeout(r, server_.bremse[w.paket]))
    if (server_.stoerung?.[w.paket] > 0 && server_.stoerung[w.paket]--) return json(502, {})
    paket = PAKETE[w.paket]; server_.pakete.push(w.paket)
    marke = Math.random().toString(36).slice(2)
    return json(200, { url: `${basis}geheim.zip?token=${marke}`, sha256: createHash('sha256').update(paket).digest('hex') })
  }
  if (u.pathname.startsWith('/rest/v1/rpc/')) {
    let t = ''; for await (const x of req) t += x
    return server_.an && server_.rpc ? json(200, server_.rpc(u.pathname.slice(13), JSON.parse(t))) : json(503, {})
  }
  if (u.pathname === '/__datei') { res.writeHead(200); return res.end(readFileSync(server_.datei)) }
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
export const basis = `http://127.0.0.1:${server.address().port}/`

const SAFARI = process.env.SAFARI
const profil = mkdtempSync(join(tmpdir(), 'probe-'))
const chrome = SAFARI ? spawn(SAFARI, [], { stdio: ['pipe', 'pipe', 'inherit'] }) : spawn(CHROME, ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profil}`, '--no-first-run', '--window-size=1080,810', '--mute-audio', '--disable-gpu-vsync', '--disable-frame-rate-limit', '--disable-backgrounding-occluded-windows', '--disable-renderer-backgrounding', '--autoplay-policy=user-gesture-required', ...(process.env.CI ? ['--no-sandbox'] : []), ...GPU, 'about:blank'], { stdio: ['ignore', 'ignore', 'pipe'] })
process.once('exit', () => { try { chrome.kill() } catch { /* schon beendet */ } })
const wsUrl = SAFARI ? '' : await new Promise((r) => { let s = ''; chrome.stderr.on('data', (d) => { s += d; const m = s.match(/ws:\/\/\S+/); if (m) r(m[0]) }) })
const seite = SAFARI ? null : (await (await fetch(`http://127.0.0.1:${new URL(wsUrl).port}/json/list`)).json()).find((t) => t.type === 'page')
const ws = SAFARI ? null : new WebSocket(seite.webSocketDebuggerUrl)
if (ws) await new Promise((r) => ws.addEventListener('open', r))
let id = 0; const offen = new Map()
export const konsole = []
ws?.addEventListener('message', (e) => {
  const m = JSON.parse(e.data)
  if (m.id) { offen.get(m.id)?.(m); offen.delete(m.id) }
  if (m.method === 'Runtime.exceptionThrown') konsole.push(m.params.exceptionDetails.exception?.description ?? m.params.exceptionDetails.text)
  if (m.method === 'Runtime.consoleAPICalled' && m.params.type === 'error') konsole.push(m.params.args.map((a) => a.value ?? a.description).join(' '))
})
// Dieselben Aufrufe fuer Safari: Zeile hin, Zeile zurueck. Der Finger wird dort zur Maus.
const wartend = []
if (SAFARI) createInterface({ input: chrome.stdout }).on('line', (z) => { if (z.startsWith('konsole ')) { if (/^konsole (error|js)/.test(z)) konsole.push(z.slice(8)) } else wartend.shift()?.(z.slice(3)) })
const zeile = (z) => new Promise((r) => { wartend.push(r); chrome.stdin.write(z.replaceAll('\n', ' ') + '\n') })
const zeiger = (art, q) => zeile(`js (() => { const c = document.querySelector('canvas'), e = new ${art === 'pointermove' ? 'PointerEvent' : 'MouseEvent'}('${art}', { pointerType: 'mouse', clientX: ${q.x}, clientY: ${q.y}, button: 0, buttons: ${art === 'mouseup' ? 0 : 1}, bubbles: true, cancelable: true, movementX: ${q.dx ?? 0}, movementY: ${q.dy ?? 0} }); c.dispatchEvent(e) })()`)
let wo = { x: 0, y: 0 }, anfang = wo
async function safari(method, w) {
  if (method === 'Runtime.evaluate') return { result: { result: { value: JSON.parse(await zeile('js ' + w.expression)) } } }
  if (method === 'Page.navigate') return zeile('lade ' + w.url)
  if (method === 'Page.captureScreenshot') return { result: { data: JSON.parse(await zeile(`js new Promise((r) => { window.__foto = r })`)).split(',')[1] } }
  if (method === 'Input.dispatchTouchEvent') {
    const q = w.touchPoints[0]
    if (w.type === 'touchStart') { await zeiger('pointermove', { ...q, buttons: 0 }); wo = anfang = q; return zeiger('mousedown', q) }
    if (w.type === 'touchMove') { const d = { ...q, dx: q.x - wo.x, dy: q.y - wo.y }; wo = q; return zeiger('pointermove', d) }
    await zeiger('mouseup', wo)
    // Mit der Maus rollt man Listen am Rad statt durch Ziehen
    const h = wo.y - anfang.y
    if (wo.x === anfang.x) for (let i = 0; i < Math.abs(h) / 40; i++) await zeile(`js document.querySelector('canvas').dispatchEvent(new WheelEvent('wheel', { deltaY: ${-Math.sign(h) * 40}, clientX: ${wo.x}, clientY: ${wo.y}, bubbles: true, cancelable: true })) `)
    return
  }
  if (method === 'DOM.getDocument') return { result: { root: { nodeId: 1 } } }
  if (method === 'DOM.querySelector') return { result: { nodeId: 1 } }
  if (method === 'DOM.setFileInputFiles') { server_.datei = w.files[0]; return zeile(`js fetch('/__datei').then((a) => a.blob()).then((b) => { const d = new DataTransfer(); d.items.add(new File([b], 'paket.zip')); const i = document.querySelector('#paketwahl input'); i.files = d.files; i.dispatchEvent(new Event('change')) })`) }
  return {}
}
export const sende = (method, params = {}) => SAFARI ? safari(method, params) : new Promise((r) => { const n = ++id; offen.set(n, r); ws.send(JSON.stringify({ id: n, method, params })) })
export const js = async (x) => (await sende('Runtime.evaluate', { expression: x, returnByValue: true, awaitPromise: true })).result?.result?.value
export const p = () => js('window.__probe')
export async function bis(was, fn, ms = LANGSAM ? 180000 : 60000) {
  const ende = Date.now() + ms
  for (;;) { const w = await p(); if (w && fn(w)) return w; if (Date.now() > ende) { await bild('fehler'); console.log(JSON.stringify(w)?.slice(0, 1500), konsole.slice(-5).join('\n')); throw new Error('Nicht eingetreten: ' + was) } await pause(150) }
}
export async function bild(name) {
  if (!BILDER) return
  mkdirSync(BILDER, { recursive: true })
  writeFileSync(join(BILDER, name + '.png'), Buffer.from((await sende('Page.captureScreenshot')).result.data, 'base64'))
}
// Finger statt Maus, wie auf dem iPad. Koordinaten im Spiel -> Seite
export async function finger(x, y, nx = x, ny = y) {
  const w = await p(), g = await js('[innerWidth, innerHeight]'), fx = g[0] / w.breite, fy = g[1] / w.hoehe
  await sende('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x: x * fx, y: y * fy }] })
  await pause(60)
  if (nx !== x || ny !== y) for (let i = 1; i <= 12; i++) { await sende('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [{ x: (x + (nx - x) * i / 12) * fx, y: (y + (ny - y) * i / 12) * fy }] }); await pause(25) }
  await sende('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] })
  await pause(200)
}
export const knopf = async (n) => { const w = await bis('Knopf ' + n, (w) => w.knoepfe[n]); await finger(...w.knoepfe[n]) }
// so weit wischen, bis der Ort in der Bildmitte liegt
export const auftakt = async () => { await bis('Auftakt', (w) => w.auftakt >= 0 || w.vorspann); await knopf('auftakt_weiter'); await bis('Vorspann', (w) => w.vorspann) }
export async function wende(ort) {
  for (let i = 0; i < 8; i++) {
    const w = await p(), z = ort(w)
    let d = Math.atan2(-(z[0] - w.x), -(z[1] - w.z)) - w.drehung
    d = Math.atan2(Math.sin(d), Math.cos(d))
    if (Math.abs(d) < 0.25) return
    const px = Math.max(-420, Math.min(420, d / 0.0032))
    await finger(540 - px / 2, 400, 540 + px / 2, 400); await pause(700)
  }
}
export const laden = async (suche, bereit) => { await sende('Page.navigate', { url: 'about:blank' }); await pause(300); await sende('Page.navigate', { url: basis + suche }); await bis('Start', bereit, 120000) }
export async function datei(pfad) {
  const { root } = (await sende('DOM.getDocument')).result
  const { nodeId } = (await sende('DOM.querySelector', { nodeId: root.nodeId, selector: '#paketwahl input' })).result
  await sende('DOM.setFileInputFiles', { files: [resolve(pfad)], nodeId })
}
export const befehl = (b) => js(`window.__befehl = ${JSON.stringify(b)}`)

await sende('Runtime.enable'); await sende('Page.enable')
// Safari auf dem iPad nummeriert die Finger fortlaufend mit grossen Zahlen, Chrome faengt immer bei 0 an
if (!SAFARI) await sende('Page.addScriptToEvaluateOnNewDocument', { source: `(() => {
  const nr = Object.getOwnPropertyDescriptor(Touch.prototype, 'identifier').get, neu = {}; let n = 481516
  addEventListener('touchstart', (e) => { for (const t of e.changedTouches) neu[nr.call(t)] = ++n }, true)
  Object.defineProperty(Touch.prototype, 'identifier', { get() { return neu[nr.call(this)] } })
})()` })
await sende('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 })
await sende('Emulation.setDeviceMetricsOverride', { width: 1080, height: 810, deviceScaleFactor: LANGSAM ? 0.5 : Number(process.env.DICHTE ?? 2), mobile: true })

export async function ende() {
  pruefe('keine Fehler in der Konsole', konsole.length === 0, konsole.join('\n'))
  ws?.close(); server.close(); server.closeAllConnections()
  await new Promise((r) => { chrome.once('exit', r); chrome.kill() })
  rmSync(profil, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 })
  console.log(fehler ? `${fehler} Fehler` : 'Alles in Ordnung')
  process.exit(fehler ? 1 : 0)
}
export async function ablauf(fn) { try { await fn() } catch (e) { fehler++; console.log('FEHLER ', e.message) } await ende() }
