// XP: Fehler kosten, Loesen zaehlt einmal, der Stand uebersteht das Neuladen, eine neue Ermittlung beginnt bei null.
// Aufruf: PASSER=.... VORSPANN=vorspann.zip PAKET=drehbuch.zip node tests/xp.mjs
import { ablauf, bild, befehl, bis, datei, knopf, laden, p, pause, pruefe } from './chrome.mjs'
const tasten = async (c) => { await knopf('stand'); await bis('Tasten', (w) => w.knoepfe.z_ok); for (const z of c) await knopf('z_' + z); await knopf('z_ok') }
const summe = async () => (await p()).xp_summe
const ruhe = () => bis('bereit', (w) => w.vorspann && !w.vorspann.beschaeftigt && w.knoepfe.artikel_1 && !w.knoepfe.weiter, 20000)
const satz = async () => { for (let i = 0; i < 12 && (await p()).knoepfe.weiter; i++) { await knopf('weiter'); await pause(250) } }
await ablauf(async () => {
  await laden('?probe', (w) => w.knoepfe.ohne); await datei(process.env.VORSPANN); await bis('V', (w) => /geladen/.test(w.meldung)); await pause(300); await datei(process.env.PAKET); await bis('Titel', (w) => w.knoepfe.stand)
  await tasten(process.env.PASSER + '05'); await bis('Zeitung', (w) => w.vorspann && !w.vorspann.beschaeftigt); await pause(800); await satz(); await ruhe()
  await knopf('artikel_4'); await pause(300); await satz(); pruefe('Ein Fehler bringt nichts', await summe() === 0)
  await knopf('artikel_1'); await pause(450); await bild('x-plus'); pruefe('Zweiter Versuch: 60 XP', await summe() === 60, String(await summe()))
  await pause(300); await satz(); await bis('bereit', (w) => !w.vorspann.beschaeftigt); pruefe('Der Hinweis auf den Fehler ist weg', !(await p()).vorspann.offen); await knopf('artikel_2'); await pause(450); await bild('x-plus2'); pruefe('Erster Versuch: 100 XP', await summe() === 160, String(await summe()))
  await pause(2500); await laden('?probe', (w) => w.knoepfe.stand); await pause(500); pruefe('XP bleiben nach dem Neuladen', await summe() === 160)
  await befehl({ rueckfahrt: true }); await bis('Rückfahrt', (w) => w.vorspann?.szene === 'zurueck'); for (let i = 0; i < 40 && !(await p()).knoepfe.brief_ende; i++) { const k = (await p()).knoepfe, n = ['weiter', ...Object.keys(k).filter((x) => x.startsWith('pfeil_') || x === 'wahl_ankommen')].find((x) => k[x]); if (n) await knopf(n); await pause(900) }
  await bild('x-brief'); await knopf('deutsch'); await pause(500); await bild('x-brief-de'); await knopf('deutsch')
  await laden('?probe', (w) => w.knoepfe.neu); await knopf('neu'); await pause(400); if ((await p()).knoepfe.ja_neu) await knopf('ja_neu')
  await bis('Auftakt', (w) => w.auftakt >= 0 || w.vorspann); if ((await p()).auftakt >= 0) await knopf('auftakt_weiter'); await bis('Vorspann', (w) => w.vorspann); pruefe('Neue Ermittlung beginnt bei null', await summe() === 0)
})
