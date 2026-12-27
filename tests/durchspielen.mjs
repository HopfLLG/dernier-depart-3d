// Spielt ein Paket nach vorgegebenen Handlungen im Browser durch, mit Laufen und Fingertipps.
// PAKET=drehbuch.zip [STIMMEN=stimmen.zip] WEGE=wege.json BILDER=ordner node tests/durchspielen.mjs   (Handlungen aus tests/wege.gd)
import { readFileSync } from 'node:fs'
import { js, ablauf, auftakt, bild, bis, befehl, datei, knopf, laden, p, pause, pruefe } from './chrome.mjs'
const wege = JSON.parse(readFileSync(process.env.WEGE, 'utf8'))
const zuHoch = new Set(), draussen = new Set(), fotos = new Set(), stumm = new Set()

function passt(w) {
  if (w.offen && w.oberkante < 0) zuHoch.add(w.knoten)
  if (process.env.STIMMEN && w.offen && w.zeile && !w.knoepfe.noch_einmal) stumm.add(w.zeile)
  for (const [n, [x, y]] of Object.entries(w.knoepfe)) if (x < 0 || y < 0 || x > w.breite || y > w.hoehe) draussen.add(`${w.knoten}:${n}`)
}
async function lesen() {
  for (let i = 0; i < 60; i++) {
    const w = await p(); passt(w)
    if (!w.offen || !w.knoepfe.weiter) return w
    await knopf('weiter'); await pause(160)
  }
  throw new Error('Dialog endet nicht')
}

await ablauf(async () => {
  let erst = true
  for (const [weg, schritte] of Object.entries(wege)) {
    await laden('?probe', (w) => w.knoepfe.ohne || w.knoepfe.neu)
    if (erst && process.env.STIMMEN) { await datei(process.env.STIMMEN); await bis('Stimmen', (w) => w.meldung?.includes('Stimmen sind')) }
    if (erst && process.env.VORSPANN) { await datei(process.env.VORSPANN); await bis('Vorspann', (w) => w.meldung?.includes('Vorspann ist')) }
    if (erst) { await datei(process.env.PAKET); await bis('Titel', (w) => w.knoepfe.neu); await bild('titel') }
    // Bilder, auf die man laenger als 90 ms wartet, mit dem Ort im Spiel
    await js(`(() => { let l = performance.now(); window.__ruck = []; const f = () => { const n = performance.now(), w = window.__probe; if (n - l > 90) window.__ruck.push([w?.vorspann?.station ?? (w?.auftakt >= 0 ? 'auftakt' : w?.knoten ?? Math.round(w?.x) + '/' + Math.round(w?.z)), Math.round(n - l)]); l = n; requestAnimationFrame(f) }; f() })()`)
    await knopf('neu'); await pause(300)
    if (!erst) await knopf('ja_neu')
    erst = false
    if (process.env.VORSPANN) { await auftakt(); await bis('Vorspann', (w) => w.vorspann && !w.vorspann.beschaeftigt); await knopf('passer'); for (const z of process.env.PASSER) await knopf('p_' + z) }
    await bis('Hilfe', (w) => w.im_spiel && w.knoepfe.karte_zu); await knopf('karte_zu'); await pause(200)
    // auf dem zweiten Weg mit deutscher Hilfe: Die Fenster sind dann am groessten
    if (weg !== Object.keys(wege)[0]) await knopf('deutsch')
    // XP nachrechnen: 100, 60, 30, 10 je nach Fehlern davor. Der Vorspann ist hier uebersprungen
    pruefe('XP beginnen bei null', (await p()).xp_summe === 0)
    let falsch = 0, i = 0
    for (const s of schritte) {
      i++
      let w = await lesen()
      if (s.stelle) {
        if (w.offen) throw new Error(`Schritt ${i}: Dialog noch offen (${w.knoten})`)
        await befehl({ stelle: s.stelle, mit: s.mit, gehen: true })
        w = await bis(`Schritt ${i}: ${s.stelle}`, (w) => w.offen, 90000)
      } else {
        const ziel = ['wahl_' + s.wahl, 'zone_' + s.wahl, ...'ABCD'.split('').filter((c) => s.wahl.endsWith(c)).map((c) => 'karte_' + c)].find((n) => w.knoepfe[n])
        if (!ziel) throw new Error(`Schritt ${i}: Antwort ${s.wahl} fehlt in ${w.knoten}`)
        if (process.env.BILDER && !fotos.has(weg + w.knoten)) { fotos.add(weg + w.knoten); await bild(`${weg}-${String(i).padStart(3, '0')}-${w.knoten}`) }
        await knopf(ziel); await pause(200)
      }
      w = await p()
      for (let j = 0; j < 10 && (w.code !== s.code || (w.knoten ?? null) !== s.knoten); j++) { await pause(150); w = await p() }
      if (w.code !== s.code || (w.knoten ?? null) !== s.knoten) { falsch++; console.log(`        Schritt ${i}: ${w.code} statt ${s.code}, ${w.knoten} statt ${s.knoten}`) }
    }
    await lesen(); await pause(200); await bild(`${weg}-ende`)
    { const w = await p(), x = Object.values(w.xp.fall), soll = x.reduce((s, [f, n]) => s + (n ? [100, 60, 30, 10][Math.min(f, 3)] : 0), 0)
      console.log('        XP', w.xp_summe, JSON.stringify(w.xp.fall)); pruefe('XP stimmen', w.xp_summe === soll && x.length > 10) }
    if (process.env.VORSPANN) pruefe('Am Ende geht es zum Zug', !!(await p()).knoepfe.wahl_zug)
    console.log('        Ruckler:', JSON.stringify(await js('window.__ruck')))
    pruefe(`Weg ${weg}: ${schritte.length} Handlungen bis zum Ende, jeder Spielstand stimmt`, falsch === 0)
  }
  pruefe('Kein Dialog ragt oben heraus', zuHoch.size === 0, [...zuHoch].join(' '))
  if (process.env.STIMMEN) pruefe('Jeder Satz hat eine Aufnahme', stumm.size === 0, [...stumm].slice(0, 5).join(' | '))
  pruefe('Alle Knöpfe liegen im Bild', draussen.size === 0, [...draussen].join(' '))
})
