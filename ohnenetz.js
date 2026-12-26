// Startet das Spiel auch dann, wenn das Netz ausfaellt. Mit Netz kommt immer alles frisch vom Server.
// Der Vorrat wird erst angelegt, wenn das Spiel schon laeuft (siehe spiel.gd), und dann als Ganzes ersetzt.
const FASSUNG = 'e9ca17aa5b495351', DATEIEN = ["./", "index.apple-touch-icon.png", "index.audio.position.worklet.js", "index.audio.worklet.js", "index.html", "index.icon.png", "index.js", "index.pck", "index.png", "index.wasm", "konfig.json"], NAME = 'spiel-' + FASSUNG
self.addEventListener('install', (e) => e.waitUntil((async () => {
  const c = await caches.open(NAME)
  for (const d of DATEIEN) {
    const a = await fetch(new Request(d, { cache: 'no-cache' }))
    if (!a.ok) throw new Error(d)
    await c.put(new URL(d, self.registration.scope).href, a)
  }
  await self.skipWaiting()
})()))
self.addEventListener('activate', (e) => e.waitUntil((async () => {
  for (const n of await caches.keys()) if (n.startsWith('spiel-') && n !== NAME) await caches.delete(n)
  await self.clients.claim()
})()))
self.addEventListener('fetch', (e) => {
  const u = new URL(e.request.url)
  if (e.request.method !== 'GET' || !u.href.startsWith(self.registration.scope)) return
  e.respondWith(fetch(e.request).catch(async () => {
    u.search = ''; u.hash = ''
    return (await (await caches.open(NAME)).match(u.href)) ?? Response.error()
  }))
})
