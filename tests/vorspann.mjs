// Spielt den Vorspann mit dem echten Paket durch, mit absichtlichen Fehlern. Nur mit den geschuetzten Dateien moeglich.
// Aufruf: VORSPANN=vorspann.zip DATEN=vorspann.json PAKET=drehbuch.zip [STIMMEN=stimmen.zip] node tests/vorspann.mjs
import { readFileSync } from 'node:fs'
import { ablauf, auftakt, befehl, bild, bis, datei, finger, knopf, laden, p, pause, pruefe } from './chrome.mjs'
const D = JSON.parse(readFileSync(process.env.DATEN)), S = D.schule, Z = D.zeitung, T = D.zeugen
const v = async () => (await p()).vorspann
const auf = (was, fn, ms) => bis(was, (w) => w.vorspann && fn(w.vorspann, w), ms)
const lies = async () => { for (let i = 0; i < 12; i++) { const w = await p(); if (!w.knoepfe.weiter) return; await knopf('weiter'); await pause(120) } }
// Knopf erst ins Bild rollen
const tippe = async (n) => {
  for (let i = 0; i < 14; i++) {
    const w = await bis('Knopf ' + n, (w) => w.knoepfe[n]), [x, y] = w.knoepfe[n], unten = (w.oberkante || w.hoehe) - 30
    if (y > 90 && y < unten) { await finger(x, y); return }
    const m = (90 + unten) / 2, weg = Math.max(-220, Math.min(220, m - y)); await finger(300, m - weg / 2, 300, m + weg / 2); await pause(500)
  }
  throw new Error('nicht erreichbar: ' + n)
}
await ablauf(async () => {
  await laden('?probe', (w) => w.knoepfe.ohne)
  for (const f of ['VORSPANN', 'STIMMEN']) if (process.env[f]) { await datei(process.env[f]); await bis(f, (w) => /geladen/.test(w.meldung)); await pause(300) }
  await datei(process.env.PAKET); await bis('Titel', (w) => w.knoepfe.neu)
  await knopf('neu'); await auftakt()
  for (const id of Object.keys(S.stationen)) {
    if (id === S.tisch) break
    const s = S.stationen[id]
    // Wer beim Hereinkommen wischt, muss den Anruf trotzdem sehen
    if (id === S.anruf) {
      await auf(id, (x) => x.station === id); for (let i = 0; i < 6; i++) await finger(700, 400, 500, 400)
      await auf('Anruf', (x) => x.offen && !x.beschaeftigt); await pause(1500)
      const blick = async () => { const d = (await v()).lon - S.tafel_mitte.u * 2 * Math.PI; return Math.abs(Math.atan2(Math.sin(d), Math.cos(d))) }
      pruefe('Wischen beim Hereinkommen: Blick geht zum Anruf', await blick() < 0.1, await blick())
      await finger(700, 300, 300, 300); await finger(700, 300, 300, 300); await bild('v-weggewischt'); await knopf('weiter'); await pause(2000)
      pruefe('Weggewischt: Beim nächsten Satz ist der Anruf wieder im Bild', await blick() < 0.1, await blick())
    }
    await auf(id, (x) => x.station === id && !x.beschaeftigt); await pause(700)
    await bild('v-' + id); await lies()
    if (id === S.anruf) {
      await auf('Anruf', (x) => x.offen && !x.beschaeftigt, 20000); await pause(2500); await bild('v-anruf')
      await lies(); await knopf('wahl_' + S.antwort.id); await pause(300); await lies(); break
    }
    // falsche Tuer zuerst, dann der richtige Weg
    for (const f of [...s.pfeile.filter((x) => !x.nach), ...s.pfeile.filter((x) => x.nach)]) {
      let w = await p()
      for (let i = 0; i < 6 && !w.knoepfe['pfeil_' + f.id]; i++) { if (w.knoepfe['rand_' + f.id]) await knopf('rand_' + f.id); else await finger(700, 500, 300, 500); await pause(1800); w = await p() }
      await bild('v-pfeil-' + f.id); await knopf('pfeil_' + f.id); await pause(200); if (!f.nach) { await auf('Hinweis', (x) => x.offen); await lies() }
    }
  }
  pruefe('Weg durch die Schule bis zum Anruf', true)
  await auf('Tisch', (x) => x.station === S.tisch && !x.beschaeftigt); await pause(900); await bild('v-tisch')
  { const f = S.stationen[S.tisch].pfeile[0].id; if (!(await p()).knoepfe['pfeil_' + f]) { await knopf('rand_' + f); await pause(1800) } await bild('v-tisch2'); await knopf('pfeil_' + f) }
  // Zeitungen: beim ersten Artikel dreimal daneben
  await auf('Zeitung', (x) => x.tafel.startsWith('zeitung')); await pause(300)
  await bild('v-artikel-still');
  await tippe('hoeren'); await pause(600); pruefe('Hörtext läuft', (await v()).ton === 'artikel-1'); await bild('v-artikel')
  for (const a of Z.artikel) {
    if (a.n === 1) for (let i = 0; i < 3; i++) { await tippe('artikel_4'); await pause(250) }
    if (a.n === 1) await bild('v-artikel-hilfe')
    await tippe('artikel_' + a.n); await pause(250)
  }
  await auf('Bogen', (x) => x.z.teil === 'bogen'); await bild('v-bogen')
  for (const f of Z.bogen) { if (f.id === 'ou') { await tippe('antwort_0'); await pause(200); await tippe('antwort_0'); await pause(200); await bild('v-bogen-hilfe') } await tippe('antwort_' + f.bonne); await pause(200) }
  await lies(); await auf('Guide', (x) => x.z.teil === 'guide'); await pause(300); await bild('v-guide')
  for (const b of Z.bilder) { await tippe('bild_' + b.id); await pause(250) }
  await auf('Welches', (x) => x.z.teil === 'welches'); await tippe('bild_manet'); await pause(200); await bild('v-welches')
  const richtig = Z.bilder.find((b) => !b.pasCelui).id; await tippe('bild_' + richtig); await pause(200); await lies(); await pause(300)
  pruefe('Zeitungen, Bogen und Bilder gelöst', (await v()).szene === 'zeugen'); await bild('v-zeugen')
  // Neu laden: Der Vorspann geht an derselben Stelle weiter
  await laden('?probe', (w) => w.knoepfe.fortsetzen); await knopf('fortsetzen'); await auf('Zeugen', (x) => x.szene === 'zeugen' && x.tafel); pruefe('Neuladen setzt den Vorspann fort', true); await pause(600)
  await lies(); await tippe('los'); await pause(300); await bild('v-modus'); await tippe('klasse'); await pause(300); await bild('v-anmelden'); await tippe('allein')
  let erste = true
  for (const wer of T.wer) {
    for (const q of T.fragen[wer]) {
      await tippe('frage_' + q.id); await pause(250)
      if (erste) { await pause(1200); await bild('v-frage') }
      for (const id of q.indices) {
        if (erste) { const falsch = Object.keys(T.arten).find((a) => a !== T.karten[id].type); await tippe(`art_${id}_${falsch}`); await pause(200); await bild('v-art-falsch'); await lies(); erste = false }
        await tippe(`art_${id}_${T.karten[id].type}`); await pause(150)
      }
    }
    await bild('v-zeuge-' + T.wer.indexOf(wer)); await tippe('habe'); await pause(300)
  }
  await auf('Leiste', (x) => x.t.teil === 'leiste'); await bild('v-leiste'); await tippe('zu_spuren'); await pause(300)
  await tippe('spur_A'); await pause(250); await tippe('nochmal'); await pause(200); await bild('v-spur')
  for (const s of T.spuren) { await tippe('spur_' + s.bonne); await pause(250); await tippe('spur_weiter'); await pause(300) }
  await auf('Bericht', (x) => x.t.teil === 'bericht')
  await tippe('verdacht_' + T.vermutungen[0].id); await pause(200); await tippe('karte_g2'); await pause(200); await bild('v-bericht-karten'); await tippe('karte_g4'); await pause(200); await tippe('karte_y4'); await pause(200)
  await tippe('form_1'); await pause(200); await bild('v-bericht-form'); await tippe('form_0'); await pause(200); await tippe('offen_' + T.unbekannt.find((u) => u.connu).id); await pause(200); await tippe('offen_' + T.unbekannt[0].id); await pause(200); await bild('v-bericht'); await tippe('senden')
  await auf('Ende', (x) => x.t.teil === 'ende'); pruefe('Zeugen, Spuren und Bericht fertig', true); await pause(200)
  for (let i = 0; i < 4 && (await v()).szene !== 'reise'; i++) { await knopf('weiter'); await pause(200) }
  await auf('Reise', (x) => x.szene === 'reise'); await pause(400); await bild('v-bahnhof'); await knopf('weiter'); await pause(4500); await bild('v-karte'); await knopf('weiter'); await pause(500); await bild('v-paris'); await knopf('wahl_ankommen')
  const w = await bis('Spiel', (w) => w.im_spiel && !w.vorspann, 20000); pruefe('Nach der Zugfahrt beginnt das Spiel', w.e.flags.length === 0)
  await pause(500)  // der Browser sichert den Stand erst kurz nach dem Schreiben
  await laden('?probe', (w) => w.knoepfe.neu); pruefe('Nach dem Neuladen muss niemand den Vorspann wiederholen', !!(await p()).knoepfe.fortsetzen)
  await knopf('fortsetzen'); await bis('Spiel', (w) => w.im_spiel && !w.vorspann)
  // Ueberspringen mit Code
  await knopf('karte_zu'); await knopf('menue'); await pause(200); await knopf('zum_titel'); await pause(300); await knopf('neu'); await pause(300)
  if ((await p()).knoepfe.ja_neu) await knopf('ja_neu'); await auftakt()
  await auf('Vorspann', (x) => !x.beschaeftigt); await knopf('passer'); for (const z of '0000') await knopf('p_' + z); await bild('v-passer')
  pruefe('Falscher Code überspringt nicht', !!(await v())); for (const z of D.passer) await knopf('p_' + z)
  await bis('Spiel', (w) => w.im_spiel && !w.vorspann); pruefe('Überspringen mit dem Code der Lehrkraft', true)
  // Rueckfahrt und Brief
  await befehl({ rueckfahrt: true }); await auf('Rückfahrt', (x) => x.szene === 'zurueck' && x.offen); await pause(500); await bild('v-r1'); await knopf('weiter'); await pause(4000); await bild('v-r2'); await knopf('weiter'); await pause(400); await bild('v-r3'); await knopf('wahl_ankommen'); await pause(1200); await bild('v-r4'); await knopf('weiter'); await pause(300)
  await knopf('pfeil_brief'); await pause(400); await bild('v-brief'); await knopf('deutsch'); await pause(300); await bild('v-brief-de'); await tippe('brief_carnet'); await pause(300); await bild('v-brief-carnet'); await knopf('karte_zu'); await tippe('brief_ende')
  await bis('Titel', (w) => w.knoepfe.neu); pruefe('Rückfahrt und Brief führen zum Titel', true)
})
