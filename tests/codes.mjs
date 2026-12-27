// Tippt jeden Code der Code-Liste ein und prueft, wo man landet. Nur mit den geschuetzten Dateien moeglich.
// Aufruf: CODES=codes.json VORSPANN=vorspann.zip STIMMEN=stimmen.zip PAKET=drehbuch.zip node tests/codes.mjs
import { readFileSync } from 'node:fs'
import { ablauf, befehl, bild, bis, datei, knopf, laden, p, pause, pruefe } from './chrome.mjs'
const gruppen = JSON.parse(readFileSync(process.env.CODES))
const VOR = [(w) => w.auftakt >= 0, ...['eingang', 'salle', 'fond'].map((s) => (w) => w.vorspann?.szene === 'schule' && w.vorspann.station === s),
  ...['artikel', 'bogen', 'guide', 'welches'].map((t) => (w) => w.vorspann?.szene === 'zeitung' && w.vorspann.tafel === 'zeitung_' + t),
  ...['intro', 'fragen', 'leiste', 'spuren', 'bericht'].map((t) => (w) => w.vorspann?.szene === 'zeugen' && w.vorspann.tafel.startsWith('zeugen_' + t)),
  (w) => w.vorspann?.szene === 'reise', (w) => w.vorspann?.szene === 'zurueck']
const tippe = async (code) => { await knopf('stand'); await bis('Tasten', (w) => w.knoepfe.z_ok); for (const z of code.replaceAll('-', '')) await knopf('z_' + z); await knopf('z_ok') }
const probiere = async (name, fn) => { try { await fn(); pruefe(name, true) } catch (e) { pruefe(name, false, e.message) } }
await ablauf(async () => {
  await laden('?probe', (w) => w.knoepfe.ohne)
  for (const f of ['VORSPANN', 'STIMMEN']) { await datei(process.env[f]); await bis(f, (w) => /geladen/.test(w.meldung)); await pause(300) }
  await datei(process.env.PAKET); await bis('Titel', (w) => w.knoepfe.neu)
  let nr = 0
  for (const [g, liste] of gruppen) for (const [i, x] of liste.entries()) {
    nr++
    await probiere(`${nr} ${x.code} ${x.de}`, async () => {
      if (nr > 1) await laden('?probe', (w) => w.knoepfe.stand)
      await tippe(x.code)
      if (!x.punkt) { await bis('Stelle im Vorspann', (w) => VOR[i](w), 20000); await pause(1800); await bild(`code-${String(nr).padStart(2, '0')}`); return }
      let w = await bis('Spiel', (w) => w.im_spiel && w.code === x.code, 20000)
      if (w.knoepfe.karte_zu) await knopf('karte_zu')
      await pause(400); await bild(`code-${nr}`)
      await befehl({ stelle: x.punkt, gehen: true }); await bis('Ziel erreichbar: ' + x.punkt, (w) => w.offen, 60000)
    })
  }
})
