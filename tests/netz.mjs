// Langsames und ausfallendes Netz. Aufruf: node tests/netz.mjs   (mit VORSPANN=vorspann.zip auch das Warten auf den Vorspann)
import { readFileSync } from 'node:fs'
import { CODE, PAKETE, ablauf, bild, bis, js, knopf, laden, p, pause, pruefe, server_ } from './chrome.mjs'
await ablauf(async () => {
  if (process.env.VORSPANN) { PAKETE.vorspann = readFileSync(process.env.VORSPANN); server_.bremse = { vorspann: 2500 }; server_.stoerung = { vorspann: 1 } }
  await laden('?probe', (w) => w.knoepfe.ohne)
  for (const z of CODE) await knopf('taste_' + z)
  await knopf('taste_OK'); await bis('Titel', (w) => w.knoepfe.neu)
  if (process.env.VORSPANN) {
    await knopf('neu'); await pause(500); let w = await p(); await bild('n-warten'); pruefe('Neue Ermittlung wartet auf den Vorspann', !w.im_spiel && w.auftakt < 0 && !w.vorspann)
    await bis('Auftakt', (w) => w.auftakt >= 0, 25000); pruefe('Nach einer Netzstörung kommt er von selbst', true)
    await pause(1500); w = await p(); pruefe('Keine Titelkarte über dem Auftakt', w.auftakt >= 0 && !w.knoepfe.neu)
  }
  await bis('Stimmen', () => server_.pakete.includes('stimmen'))
  for (let i = 0; i < 60 && !(await js(`navigator.serviceWorker.getRegistration().then((r) => !!r?.active)`)); i++) await pause(500)
  pruefe('Vorrat ist angelegt', await js(`caches.keys().then((k) => k.length === 1)`))
  await pause(500); server_.weg = true
  await laden('?probe', (w) => w.knoepfe.neu); pruefe('Start ganz ohne Netz', true); await bild('n-ohne')
})
