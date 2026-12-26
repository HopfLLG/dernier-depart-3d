// Technikprobe aus M1 (?technik). Aufruf: node tests/technik.mjs
import { CODE, LANGSAM, ablauf, basis, bild, bis, finger, knopf, laden, p, pause, pruefe, server_, wende } from './chrome.mjs'
const titel = (w) => w.knoepfe.start

await ablauf(async () => {
  await laden('?probe&technik', titel)
  pruefe('Browserspeicher ist dauerhaft', (await p()).bestaendig)
  await pause(800); await bild('1-titel')
  await knopf('start')
  for (const z of '99999999') await knopf('taste_' + z)
  await bild('2-code')
  await knopf('taste_OK')
  await bis('Ablehnung', (w) => w.meldung.includes('stimmt nicht'))
  pruefe('Falscher Code wird abgelehnt', !server_.geholt.includes('/geheim.zip'))
  server_.an = false
  for (const z of CODE) await knopf('taste_' + z)
  await knopf('taste_OK'); await bis('Ausfall', (w) => w.meldung.includes('antwortet nicht'))
  pruefe('Serverausfall wird gemeldet', true)
  server_.an = true
  for (const z of CODE) await knopf('taste_' + z)
  await knopf('taste_OK')
  await bis('Spiel', (w) => w.knoepfe.lauf)
  pruefe('Richtiger Code lädt das Paket', server_.geholt.includes('/geheim.zip'))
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
  pruefe('Kapitelpaket wird erst an der Tür geladen', server_.geholt.includes('/kapitel2.pck'))
  await pause(1800); await bild('5-tuer')
  await finger(540, 460); await pause(300); await bis('Ankunft', (w) => !w.geht); await pause(400)
  await finger(540, 520); await pause(300); await bis('Ankunft', (w) => !w.geht); await pause(700); await bild('6-kapitel')
  pruefe('Kapitelraum ist begehbar', (await p()).x > 12, JSON.stringify(await p()))
  await pause(1500)

  server_.geholt = []; server_.an = false
  await laden('?probe&technik&lauf=12', titel)
  await knopf('start'); await bis('Spiel', (w) => w.knoepfe.lauf); await bis('Tür wieder offen', (w) => w.offen)
  pruefe('Neuladen: Spielstand, Tür und Pakete aus dem Speicher, auch ohne Server', !server_.geholt.includes('/geheim.zip') && !server_.geholt.includes('/kapitel2.pck'), server_.geholt.join(' '))

  for (let i = 2; i <= (LANGSAM ? 2 : 6); i++) {
    await knopf('mehr'); await bis('Stufe ' + i, (w) => w.stufe === i, 120000); await pause(2500)
    const w = await p(); console.log('         Stufe', i, JSON.stringify(w.grafik), 'fps', Math.round(w.fps)); if (i === 4) await bild('7-last')
  }
  for (let i = 0; i < (LANGSAM ? 1 : 5); i++) await knopf('weniger')
  await knopf('lauf'); await bis('Lauf', (w) => w.lauf); await pause(6000)
  await laden('?probe&technik&lauf=12', titel); await pause(500); await bild('8-abbruch')
  await knopf('start'); await knopf('lauf'); await bis('Lauf', (w) => w.lauf); await bis('Bericht', (w) => w.knoepfe.zu, 60000)
  await pause(300); await bild('9-bericht'); pruefe('Messlauf endet mit Bericht', true)
})
