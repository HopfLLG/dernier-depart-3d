// Klassenmodus gegen einen nachgebauten Server: anmelden, Karten teilen, Freigabe, Spuren, Bericht, Netzausfall.
// Aufruf: VORSPANN=vorspann.zip DATEN=vorspann.json PAKET=drehbuch.zip WEGE=wege.json node tests/klasse.mjs
import { readFileSync } from 'node:fs'
import { ablauf, auftakt, basis, befehl, bild, bis, datei, finger, knopf, laden, p, pause, pruefe, server_ } from './chrome.mjs'
const D = JSON.parse(readFileSync(process.env.DATEN)), T = D.zeugen, ich = T.wer[0], andere = T.wer[3]
// Spielstaende aus dem kuerzesten Weg: vor und nach dem Ende von Kapitel 1, vor und nach dem Oeffnen der Kiste
const weg = Object.values(JSON.parse(readFileSync(process.env.WEGE)))[0], nach = (w) => weg.find((x) => x.wahl === w).code
const STAND = { vorher: weg.find((x) => x.wahl && !x.knoten).code, kapitel2: nach('chapitre2_neu'), rampe: nach('chapitre2'), fund: nach('bords_ok') }
const s = { offen: false, karten: new Set(), rufe: [], bericht: null }
server_.rpc = (fn, a) => {
  s.rufe.push(fn)
  if (!/^[0-9a-f]{32}$/.test(a.p_jeton)) return 'session'
  if (fn === 'orsay_rejoindre') return a.p_session === '4711' ? 'ok' : 'session'
  if (fn === 'orsay_carte') { s.karten.add(a.p_carte); return true }
  if (fn === 'orsay_etat') return { ouverte: s.offen, equipe: 'Monet', role: ich, roles: [ich, andere], cartes: [...s.karten, ...(s.offen ? Object.values(T.karten).filter((k) => k.temoin === andere).map((k) => k.id) : [])], pistes: [], rapport: false }
  if (fn === 'orsay_piste') return a.p_choix === T.spuren[a.p_piste - 1].bonne ? 'juste' : 'faux'
  if (fn === 'orsay_rapport') { s.bericht = a; return 'ok' }
}
const auf = (was, fn, ms) => bis(was, (w) => w.vorspann && fn(w.vorspann, w), ms)
const tippe = async (n) => {
  for (let i = 0; i < 14; i++) {
    const w = await bis('Knopf ' + n, (w) => w.knoepfe[n]), [x, y] = w.knoepfe[n], unten = (w.oberkante || w.hoehe) - 30
    if (y > 90 && y < unten) { await finger(x, y); return pause(250) }
    const m = (90 + unten) / 2, weg = Math.max(-220, Math.min(220, m - y)); await finger(300, m - weg / 2, 300, m + weg / 2); await pause(500)
  }
  throw new Error('nicht erreichbar: ' + n)
}
await ablauf(async () => {
  await laden('?probe', (w) => w.knoepfe.ohne); await datei(process.env.VORSPANN); await bis('Vorspann', (w) => /geladen/.test(w.meldung)); await datei(process.env.PAKET); await bis('Titel', (w) => w.knoepfe.neu)
  await knopf('neu'); await auftakt(); await auf('Schule', (x) => !x.beschaeftigt)
  await befehl({ klasse: basis.slice(0, -1), vorspann: { szene: 'zeugen', station: D.schule.tisch, gesehen: [], t: { teil: 'modus', klasse: false, sitzung: '', team: '', rolle: '', rang: 0, fragen: [], karten: [], spuren: [] } } })
  await auf('Zeugen', (x) => x.szene === 'zeugen' && x.tafel); await pause(800)
  await tippe('klasse'); for (const z of '1111') await tippe('s_' + z); await tippe('team_0'); await tippe('rolle_' + ich); await tippe('beitreten'); await pause(600); await bild('k-falsch')
  pruefe('Falscher Sitzungscode wird abgelehnt', (await p()).vorspann.t.teil === 'anmelden')
  for (let i = 0; i < 4; i++) await tippe('s_weg'); for (const z of '4711') await tippe('s_' + z); await tippe('beitreten'); await auf('Befragung', (x) => x.t.teil === 'fragen')
  let n = 0
  for (const q of T.fragen[ich]) { await tippe('frage_' + q.id); for (const id of q.indices) { server_.an = n++ !== 1; await tippe(`art_${id}_${T.karten[id].type}`); await pause(300); server_.an = true } }
  await tippe('habe'); await auf('Warten', (x) => x.t.teil === 'warten'); await pause(1500); await bild('k-warten')
  pruefe('Vor der Freigabe geht es nicht weiter', !(await p()).knoepfe.zum_team)
  await pause(5000); pruefe('Bei Netzausfall verlorene Karte wird nachgereicht', s.karten.size === n, `${s.karten.size} von ${n}`)
  s.offen = true; await bis('Freigabe', (w) => w.knoepfe.zum_team, 15000); await tippe('zum_team'); await pause(500); await bild('k-leiste')
  await tippe('zu_spuren'); for (const x of T.spuren) { await tippe('spur_' + x.bonne); await tippe('spur_weiter') }
  const m = Object.values(T.karten).filter((k) => k.temoin === ich)[0].id, f = Object.values(T.karten).filter((k) => k.temoin === andere)[0].id
  await tippe('verdacht_' + T.vermutungen[1].id); await tippe('karte_' + m); await tippe('karte_' + f); await tippe('form_0'); await tippe('offen_' + T.unbekannt[1].id)
  // Server weg: Weitermachen auf eigene Faust wird angeboten und verschwindet wieder
  server_.an = false; await bis('Ausweg', (w) => w.knoepfe.ohne_klasse, 20000); await bild('k-ausfall'); server_.an = true; await bis('Server wieder da', (w) => !w.knoepfe.ohne_klasse, 20000); pruefe('Ausweg bei Serverausfall kommt und geht', true)
  server_.an = false; await tippe('senden'); await pause(700); pruefe('Ohne Netz bleibt der Bericht stehen', (await p()).vorspann.t.teil === 'bericht'); server_.an = true
  await tippe('senden'); await auf('Ende', (x) => x.t.teil === 'ende'); await bild('k-ende')
  pruefe('Bericht kommt beim Server an', s.bericht?.p_carte1 === m && s.bericht?.p_carte2 === f && s.bericht?.p_session === '4711')
  // Fertig: auf die anderen warten, spielen oder weiterfahren
  const lies = async () => { for (let i = 0; i < 8 && (await p()).knoepfe.weiter; i++) { await knopf('weiter'); await pause(200) } }
  await lies(); await pause(500); let w = await p(); await bild('k-pause')
  pruefe('Nach dem Bericht wartet das Team, statt loszufahren', w.vorspann.szene === 'zeugen' && !!w.knoepfe.pause_kicker && !!w.knoepfe.zum_bahnhof)
  await tippe('pause_kicker'); await bis('Kicker', (w) => w.bonus?.art === 'kicker'); await pause(500); await bild('k-kicker')
  for (let i = 0; i < 6 && (await p()).bonus.szene; i++) { await knopf('szene_weiter'); await pause(200) }
  await knopf('bonus_zu'); await bis('zurück', (w) => !w.bonus && w.knoepfe.zum_bahnhof); await bild('k-pause2')
  await tippe('zum_bahnhof'); await lies(); await auf('Zugfahrt', (x) => x.szene === 'reise'); pruefe('Danach fährt der Zug', true)
  // Im Museum: Flipper und Kisten erst nach der Aufgabe davor
  const tasten = async (code) => { await knopf('stand'); await bis('Tasten', (w) => w.knoepfe.z_ok); for (const z of code.replaceAll('-', '')) await knopf('z_' + z); await knopf('z_ok') }
  const hin = async (code, ort, geraet) => {
    await laden('?probe', (w) => w.knoepfe.stand); await tasten(code); await bis('Spiel', (w) => w.im_spiel); if ((await p()).knoepfe.karte_zu) await knopf('karte_zu')
    await befehl({ blick: ort, mit_ui: 1 }); await pause(700); await finger(...(await p()).geraete[geraet]); return bis('Antwort', (w) => w.bonus || w.offen)
  }
  const flur = [7.5, 0.4, 10.05, -1.2], rampe = [48.5, -2.6, 44.5, -3.6]
  w = await hin(STAND.vorher, flur, 'flipper'); await bild('k-flipper-zu'); pruefe('Flipper ist vor dem Geständnis zu', !w.bonus && w.offen, w.zeile)
  w = await hin(STAND.kapitel2, flur, 'flipper'); pruefe('Flipper ist nach dem Geständnis offen', w.bonus?.art === 'flipper')
  w = await hin(STAND.rampe, rampe, 'kisten'); await bild('k-kisten-zu'); pruefe('Kisten sind vor dem Fund zu', !w.bonus && w.offen, w.zeile)
  w = await hin(STAND.fund, rampe, 'kisten'); pruefe('Kisten sind nach dem Fund offen', w.bonus?.art === 'kisten')
  // Neue Ermittlung allein: alles offen
  await laden('?probe', (w) => w.knoepfe.neu); await knopf('neu'); await pause(400); if ((await p()).knoepfe.ja_neu) await knopf('ja_neu'); await auftakt(); await pause(2500)  // der Browser sichert mit Verzoegerung
  w = await hin(STAND.vorher, flur, 'flipper'); pruefe('Allein ist der Flipper immer offen', w.bonus?.art === 'flipper')
  await laden('?probe', (w) => w.knoepfe.neu); await knopf('neu'); await pause(400); if ((await p()).knoepfe.ja_neu) await knopf('ja_neu'); await auftakt()
  // Zweiter Durchgang: Ausfall in der Teamphase, alleine zu Ende
  await befehl({ klasse: basis.slice(0, -1), vorspann: { szene: 'zeugen', station: D.schule.tisch, gesehen: [], t: { teil: 'leiste', klasse: true, sitzung: '4711', team: 'Monet', rolle: ich, rang: 0, fragen: [], karten: Object.values(T.karten).filter((k) => k.temoin === ich).map((k) => k.id), spuren: [] } } })
  await bis('Teamkarten', (w) => w.vorspann?.t?.teil === 'leiste' && w.vorspann.tafel); await pause(5000); server_.an = false
  await tippe('ohne_klasse'); await pause(500); const z = (await p()).vorspann.t; pruefe('Nach dem Ausfall geht es mit den Teamkarten allein weiter', !z.klasse && z.teil === 'leiste' && z.karten.some((k) => T.karten[k].temoin === andere))
  await tippe('zu_spuren'); for (const x of T.spuren) { await tippe('spur_' + x.bonne); await tippe('spur_weiter') }
  pruefe('Spuren lassen sich ohne Server lösen', (await p()).vorspann.t.teil === 'bericht')
})
