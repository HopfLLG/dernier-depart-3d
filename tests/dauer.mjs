// Dauerlauf: immer wieder neue Ermittlung, Auftakt, Vorspann, Spiel, Titel. Der Speicher darf dabei nicht wachsen.
// PAKET=drehbuch.zip VORSPANN=vorspann.zip STIMMEN=stimmen.zip RUNDEN=8 node tests/dauer.mjs
import { readFileSync } from 'node:fs'
import { ablauf, auftakt, befehl, bis, datei, js, knopf, laden, p, pause, pruefe, sende } from './chrome.mjs'
import { execFileSync } from 'node:child_process'
const D = JSON.parse(execFileSync('unzip', ['-p', process.env.VORSPANN, 'vorspann.json'], { maxBuffer: 1e8 }))
const RUNDEN = Number(process.env.RUNDEN ?? 8)
await ablauf(async () => {
  await sende('Page.addScriptToEvaluateOnNewDocument', { source: `for (const n of ['instantiate', 'instantiateStreaming']) { const o = WebAssembly[n]; WebAssembly[n] = async (...a) => { const r = await o.apply(WebAssembly, a), e = (r.instance ?? r).exports; for (const k in e) if (e[k] instanceof WebAssembly.Memory) window.__heap = e[k]; return r } }` })
  await laden('?probe', (w) => w.knoepfe.ohne)
  await datei(process.env.VORSPANN); await bis('Vorspann', (w) => /Vorspann/.test(w.meldung))
  if (process.env.STIMMEN) { await datei(process.env.STIMMEN); await bis('Stimmen', (w) => /Stimmen/.test(w.meldung)) }
  await datei(process.env.PAKET); await bis('Titel', (w) => w.knoepfe.neu)
  const werte = []
  for (let i = 0; i < RUNDEN; i++) {
    await knopf('neu'); await pause(300); if ((await p()).knoepfe.ja_neu) await knopf('ja_neu')
    await auftakt(); await bis('Schule', (w) => w.vorspann && !w.vorspann.beschaeftigt); await pause(600)
    await knopf('passer'); for (const z of D.passer) await knopf('p_' + z)
    await bis('Spiel', (w) => w.im_spiel && !w.vorspann); await knopf('karte_zu'); await pause(200)
    await befehl({ stelle: 'temoin_1' in (await p()).stellen ? 'temoin_1' : Object.keys((await p()).stellen)[0], gehen: true }); await pause(2500)
    for (let j = 0; j < 12 && (await p()).knoepfe.weiter; j++) { await knopf('weiter'); await pause(200) }
    if ((await p()).knoepfe.schliessen) await knopf('schliessen')
    const w = await p(); werte.push({ heap: await js('Math.round((window.__heap?.buffer.byteLength ?? 0) / 1e6)'), knoten: w.grafik.knoten, objekte: w.grafik.objekte, betriebsmittel: w.grafik.betriebsmittel, bilder: w.grafik.textur_mb })
    console.log('        Runde', i + 1, JSON.stringify(werte.at(-1)))
    if (w.offen) break
    await knopf('menue'); await pause(200); await knopf('zum_titel'); await bis('Titel', (w) => w.knoepfe.neu)
  }
  const a = werte[1], z = werte.at(-1)
  pruefe('Alle Runden geschafft', werte.length === RUNDEN)
  pruefe('Texturspeicher wächst nicht', z.bilder <= a.bilder + 2); pruefe('Knoten wachsen nicht', z.knoten <= a.knoten + 5); pruefe('Arbeitsspeicher wächst nicht', z.heap <= a.heap * 1.1, `${a.heap} -> ${z.heap} MB`)
})
