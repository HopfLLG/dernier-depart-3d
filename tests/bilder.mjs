// Bildschirmfotos aller Raeume von festen Standpunkten.
// PAKET=drehbuch.zip STAND=code BILDER=ordner node tests/bilder.mjs   (ohne PAKET: Demofassung)
import { ablauf, befehl, bild, bis, datei, knopf, laden, p, pause } from './chrome.mjs'
const orte = {
  flur1: [1.2, 0.9, 14, -1], flur2: [16, -0.9, 28, 1], flur3: [43, 0.6, 24, -0.6], flur4: [24.8, 0.8, 31, -1.6],
  atelier1: [9, -2.8, 6.5, -11], atelier2: [3.4, -8.4, 13, -5], atelier3: [10.5, -10.6, 4, -3],
  ueberwachung1: [13.4, 2.9, 14.2, 9], ueberwachung2: [15.5, 7.4, 10.5, 3.5], nord1: [23, -2.8, 23, -11], nord2: [22.5, -8.6, 27.5, -4], nord3: [26.5, -3.2, 19, -8.5],
  transport1: [28, 2.9, 28, 9], transport2: [30.6, 5.4, 24.5, 5], quai1: [45.4, 1.2, 60, 0], quai2: [49.5, 8.6, 56, -8], quai3: [56, -4.6, 46, 9], quai4: [50.4, 0.6, 54, 1.2],
  p_a: [18.5, 0.7, 20, 0.6], p_b: [8.5, -6.0, 8.5, -7.5], p_c: [12.4, 5.9, 13.5, 7], p_d: [23, -6.1, 23, -7.5], p_e: [28, 4.9, 28, 6.3], p_f: [58, 6.5, 59.5, 6.5], p_h: [17.0, 1.0, 18.4, 1.35], p_ij: [20.8, 0.4, 21.1, -1.3], p_flur: [16.2, -0.2, 20, 0],
  nah_automat: [6.2, -0.3, 6, 1.6], nah_werkbank: [4.7, -8.6, 4.4, -10.6, -0.35], nah_radio: [4.6, -4, 2.4, -4], nah_pult: [14.5, 6.6, 14.5, 8.6, -0.25], nah_telefon: [28.9, 6.2, 28.9, 7.6, -0.35], nah_bons: [29.6, 5.5, 32, 5.5], nah_stapler: [56.6, -4.4, 59, -6.5], nah_guide: [48.3, -4.7, 46.5, -6.5], nah_plan: [2, 0, 0.2, 0], nah_affiche: [36, 0.2, 36, -2],
}
await ablauf(async () => {
  await laden('?probe', (w) => w.knoepfe.ohne)
  if (process.env.PAKET) await datei(process.env.PAKET); else await knopf('ohne')
  await bis('Titel', (w) => w.knoepfe.stand); await pause(400); await bild('titel')
  if (process.env.STAND) { await knopf('stand'); await pause(200); for (const z of process.env.STAND.replaceAll('-', '')) await knopf('z_' + z); await knopf('z_ok') } else { await knopf('neu'); await pause(300) }
  await bis('Spiel', (w) => w.im_spiel); if ((await p()).knoepfe.karte_zu) await knopf('karte_zu')
  for (const [n, o] of Object.entries(orte)) {
    if (process.env.NUR && !n.match(process.env.NUR)) continue
    await befehl({ blick: o }); await pause(700); await bild(n); const w = await p()
    console.log(n.padEnd(14), JSON.stringify(w.grafik), 'fps', w.fps)
  }
})
