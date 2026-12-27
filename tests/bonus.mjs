// Bonusspiele im Browser: Automaten antippen, mit zwei Fingern spielen, wieder hinaus. Ohne Paket nur der Flipper.
// Aufruf: [CODES=codes.json VORSPANN=vorspann.zip PAKET=drehbuch.zip] node tests/bonus.mjs
import { ablauf, befehl, bild, bis, datei, finger, js, knopf, laden, p, pause, pruefe, sende } from './chrome.mjs'
const b = async () => (await p()).bonus
const auf = (was, fn, ms) => bis(was, (w) => w.bonus && fn(w.bonus), ms)
const tasten = async (code) => { await knopf('stand'); await bis('Tasten', (w) => w.knoepfe.z_ok); for (const z of code.replaceAll('-', '')) await knopf('z_' + z); await knopf('z_ok') }
const zwei = (art, l) => sende('Input.dispatchTouchEvent', { type: art, touchPoints: l.map(([x, y]) => ({ x, y })) })
// Rahmengeschichte aus dem Paket: erst lesen, nach dem Spiel die Frage beantworten
async function vorher(name) {
  if (!process.env.PAKET) return
  await auf('Figur spricht', (x) => x.szene); await pause(500); await bild(`s-${name}-1`)
  for (let i = 0; i < 6 && (await b()).szene; i++) { await knopf('szene_weiter'); await pause(200) }
}
async function nachher(name, fehler) {
  if (!process.env.PAKET) return
  await auf('Figur spricht danach', (x) => x.szene, 8000); await pause(500)
  for (let i = 0; i < 6 && (await b()).szene.richtig < 0; i++) { await knopf('szene_weiter'); await pause(200) }
  await bild(`s-${name}-2`); const alt = (await p()).xp_summe, n = (await b()).szene.richtig
  for (let i = 0; i < fehler; i++) { await knopf('szene_' + [0, 1, 2].filter((k) => k !== n)[i]); await pause(300); await bild(`s-${name}-3`) }
  await knopf('szene_' + n); await pause(400); await bild(`s-${name}-4`)
  const plus = (await p()).xp_summe - alt; pruefe(`Frage zu ${name}: ${[50, 25, 10][fehler]} XP`, plus === [50, 25, 10][fehler], String(plus))
  await knopf('szene_weiter'); await pause(200); pruefe(`Szene ${name} zu Ende`, !(await b()).szene)
}
async function flipper() {
  await auf('Flipper offen', (x) => x.art === 'flipper'); await vorher('flipper')
  await auf('Flipper', (x) => x.art === 'flipper' && x.wartet); await pause(400); await bild('b-flipper')
  await finger(200, 500); await auf('Kugel rollt', (x) => !x.wartet)
  await zwei('touchStart', [[200, 600]]); await zwei('touchStart', [[200, 600], [900, 600]])
  await auf('Beide Flipper gleichzeitig', (x) => x.links && x.rechts, 5000); await bild('b-flipper2')
  await zwei('touchEnd', []); await auf('losgelassen', (x) => !x.links && !x.rechts, 5000)
  pruefe('Flipper: zwei Finger', true)
  for (let i = 0; i < 400 && !((await b()).aus && (await b()).punkte > 0); i++) {
    if ((await b()).aus) await knopf('bonus_neu')
    if ((await b()).wartet) await finger(200, 500); await pause(250) }
  pruefe('Flipper endet mit Punkten', (await b()).aus && (await b()).punkte > 0); await bild('b-flipper3'); await nachher('flipper', 1)
  await knopf('bonus_neu'); await auf('neu', (x) => !x.aus && x.kugeln === 3 && x.punkte === 0)
}
// Eigener Browser (TEIL=kicker): nach dem Neuladen schickt Chrome nur noch Mausklicks, der Kicker braucht zwei Finger
async function kicker() {
  await tasten('1874-02'.replace('1874', process.env.PASSER)); await bis('Schule', (w) => w.vorspann && !w.vorspann.beschaeftigt)
  await befehl({ vorspann: { szene: 'schule', station: 'escalier', gesehen: [] } }); await bis('Treppenhaus', (w) => w.vorspann?.station === 'escalier' && !w.vorspann.beschaeftigt && w.knoepfe.pfeil_kicker); await pause(700); await bild('b-schule')
  await knopf('pfeil_kicker'); await auf('Kicker', (x) => x.art === 'kicker'); await vorher('kicker'); await pause(400); await bild('b-kicker')
  await knopf('bonus_2'); await auf('zu zweit', (x) => x.spieler === 2)
  await zwei('touchStart', [[150, 250]]); await zwei('touchStart', [[150, 250], [950, 650]]); await pause(700)
  const s = (await b()).schub; pruefe('Kicker: zwei Finger, zwei Mannschaften', s[0] < -0.5 && s[1] > 0.5, JSON.stringify(s)); await bild('b-kicker2'); await zwei('touchEnd', [])
  await bis('Tor', (w) => w.bonus.tore[0] + w.bonus.tore[1] > 0, 60000); await bild('b-tor')
  await knopf('bonus_zu'); await nachher('kicker', 2); await knopf('bonus_zu'); await bis('Schule wieder da', (w) => !w.bonus && w.knoepfe.pfeil_kicker); pruefe('Zurück im Treppenhaus', true); await bild('b-schule2')
}
await ablauf(async () => {
  await laden('?probe', (w) => w.knoepfe.ohne)
  if (!process.env.PAKET) await knopf('ohne')
  else { await datei(process.env.VORSPANN); await bis('V', (w) => /geladen/.test(w.meldung)); await pause(300); await datei(process.env.PAKET) }
  await bis('Titel', (w) => w.knoepfe.stand)
  if (process.env.TEIL === 'kicker') return kicker()
  if (!process.env.PAKET) await knopf('neu')
  else await tasten('00G0-0000-0000-0000-006R')
  await bis('Spiel', (w) => w.im_spiel); if ((await p()).knoepfe.karte_zu) await knopf('karte_zu')
  const vor = JSON.stringify((await p()).e)
  await befehl({ blick: [7.5, 0.4, 10.05, -1.2], mit_ui: 1 }); await pause(700); await bild('b-flur');
  const w0 = await p(); await finger(...w0.geraete.flipper); await flipper()
  await knopf('bonus_zu'); await bis('zurück', (w) => !w.bonus && !w.karte); pruefe('Der Spielstand bleibt, wie er war', JSON.stringify((await p()).e) === vor)
  await pause(400); await bild('b-zurueck')
  await finger(540, 700); await pause(1500); const w1 = await p(); pruefe('Danach kann man wieder laufen', Math.hypot(w1.x - w0.x, w1.z - w0.z) > 0.2)
  if (!process.env.PAKET) return
  await laden('?probe', (w) => w.knoepfe.stand); await tasten('00ZZ-Y08E-00ZW-00HY-ZXVV'); await bis('Spiel', (w) => w.im_spiel); if ((await p()).knoepfe.karte_zu) await knopf('karte_zu')
  await befehl({ blick: [48.5, -2.6, 44.5, -3.6], mit_ui: 1 }); await pause(700); await bild('b-quai');
  await finger(...(await p()).geraete.kisten); await auf('Kisten', (x) => x.art === 'kisten'); await vorher('kisten'); await pause(600); await bild('b-kisten')
  for (let i = 0; i < 9 && !(await b()).aus; i++) {
    // Zeitpunkt aus der Seite heraus abpassen, der Test selbst ist zu langsam
    await js(`new Promise((r) => { const e = performance.now() + 9000, f = () => { const b = window.__probe?.bonus; if (performance.now() > e || (b && !b.faellt && Math.abs(b.kran - b.turm) < 45)) r(1); else requestAnimationFrame(f) }; f() })`)
    await finger(540, 500); await pause(500)
  }
  pruefe('Kisten stapeln', (await b()).kisten >= 3, JSON.stringify(await b())); await bild('b-kisten2'); await knopf('bonus_zu'); await nachher('kisten', 0); await knopf('bonus_zu'); await bis('zurück', (w) => !w.bonus)
  // Dritte Frage im Treppenhaus, dann der Stempel im Notizbuch
  await laden('?probe', (w) => w.knoepfe.stand); await tasten(process.env.PASSER + '02'); await bis('Schule', (w) => w.vorspann && !w.vorspann.beschaeftigt)
  await befehl({ vorspann: { szene: 'schule', station: 'escalier', gesehen: [] } }); await bis('Treppenhaus', (w) => w.vorspann?.station === 'escalier' && !w.vorspann.beschaeftigt && w.knoepfe.pfeil_kicker)
  await knopf('pfeil_kicker'); await vorher('kicker'); await knopf('bonus_2'); await bis('Tor', (w) => w.bonus.tore[0] + w.bonus.tore[1] > 0, 60000); await knopf('bonus_zu'); await nachher('kicker', 0); await knopf('bonus_zu'); await bis('zurück', (w) => !w.bonus)
  await knopf('pfeil_kicker'); await auf('Kicker', (x) => x.art === 'kicker'); pruefe('Die Geschichte kommt nur einmal', !(await b()).szene); await knopf('bonus_zu'); await bis('zurück', (w) => !w.bonus)
  pruefe('Bonus zusammen 125 XP', (await p()).xp_summe === 125, String((await p()).xp_summe))
  await laden('?probe', (w) => w.knoepfe.stand); await tasten('00ZZ-Y08E-00ZW-00HY-ZXVV'); await bis('Spiel', (w) => w.im_spiel); if ((await p()).knoepfe.karte_zu) await knopf('karte_zu')
  await knopf('carnet'); await pause(600); await bild('s-stempel')
})
