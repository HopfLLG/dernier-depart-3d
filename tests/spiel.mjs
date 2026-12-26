// Spielt die Demofassung im Browser durch: Klassencode, Dialog, Carnet, Taschen, Suche, Spielstand-Code.
// Aufruf: node tests/spiel.mjs
import { CODE, ablauf, bild, bis, befehl, finger, js, knopf, laden, p, pause, pruefe, server_ } from './chrome.mjs'

const stelle = async (n, mit = '') => { await befehl({ stelle: n, mit, gehen: true }); return bis('Dialog bei ' + n, (w) => w.offen) }
const lesen = async () => { for (let i = 0; i < 12; i++) { const w = await p(); if (!w.offen || !w.knoepfe.weiter) return w; await knopf('weiter'); await pause(250) } }

await ablauf(async () => {
  await laden('?probe&suche=3', (w) => w.knoepfe.ohne)
  pruefe('Knopf für eine Paketdatei ist da', await js(`!!document.querySelector('#paketwahl input')`))
  await bild('s1-code')
  for (const z of '11111111') await knopf('taste_' + z)
  await knopf('taste_OK'); await bis('Ablehnung', (w) => w.meldung?.includes('stimmt nicht'))
  pruefe('Falscher Code wird abgelehnt', true)
  for (const z of CODE) await knopf('taste_' + z)
  await knopf('taste_OK'); await bis('Titel', (w) => w.knoepfe.neu)
  pruefe('Richtiger Code lädt das Drehbuch', server_.geholt.includes('/geheim.zip'))
  await bis('Stimmen', () => server_.pakete.includes('stimmen')); pruefe('Stimmen kommen nach dem Drehbuch', server_.pakete.join() === 'drehbuch,stimmen')
  pruefe('Dateiknopf ist weg', await js(`!document.querySelector('#paketwahl')`))
  await knopf('neu'); await bis('Hilfe', (w) => w.im_spiel && w.knoepfe.karte_zu); await bild('s2-hilfe'); await knopf('karte_zu')
  let w = await bis('Welt', (w) => !w.karte); await pause(500); await bild('s3-flur')

  // Verschlossene Tuer, dann die Person: beides mit dem Finger
  await finger(320, 420); w = await bis('Tür', (w) => w.offen)
  pruefe('Tür antippen: hingehen, sie ist zu', w.knoten === null && w.zeile.includes('porte'), w.zeile)
  await knopf('weiter'); await bis('Welt', (w) => !w.offen)
  await knopf('menue'); await pause(300); await knopf('zum_titel'); await pause(300); await knopf('neu'); await bis('Neu', (w) => w.im_spiel && w.knoepfe.karte_zu); await knopf('karte_zu'); await pause(500)
  w = await p(); await finger(...w.stellen.temoin_1)
  w = await bis('Gespräch', (w) => w.offen)
  pruefe('Gespräch beginnt', w.knoten === 'gruss')
  w = await bis('Stimme', (w) => w.stimme && w.mund > 0.3); pruefe('Der Satz wird gesprochen, der Mund geht mit', true)
  await bis('Satzende', (w) => !w.stimme, 9000); await knopf('noch_einmal'); await bis('Wiederholung', (w) => w.stimme); pruefe('Réécouter spricht den Satz noch einmal', true)
  const u = await p()
  // das orange Wort in der Zeile suchen
  let wort = ''
  for (let x = 200; x < 620 && !wort; x += 14) for (const y of [u.oberkante + 88, u.oberkante + 100, u.oberkante + 112]) { if (wort) break; await finger(x, y); wort = (await p()).wort }
  pruefe('Orange Wörter zeigen die Übersetzung', wort === 'Kiste', wort)
  await bild('s4-dialog')
  await knopf('wahl_noter'); await bis('Aufgabe', (w) => w.knoten === 'notieren'); await knopf('wahl_falsch'); await pause(300); await bild('s5-hinweis')
  w = await lesen(); pruefe('Falsche Antwort gibt Hilfe und zählt', w.e.essais.satz === 1 && w.knoten === 'notieren')
  await knopf('wahl_richtig'); await lesen(); w = await bis('Ende des Gesprächs', (w) => !w.offen)
  pruefe('Richtige Antwort schreibt ins Carnet und öffnet die Tür', w.e.notes.includes('N1') && w.e.flags.includes('auftrag'))
  pruefe('Suchaufgabe: Raute kommt erst später', !w.raute); await bis('Raute', (w) => w.raute, 20000)

  await knopf('deutsch'); await pause(300); await knopf('carnet'); await bis('Carnet', (w) => w.karte); await pause(200); await bild('s6-carnet'); await knopf('karte_zu')
  await stelle('temoin_2'); await lesen(); await bis('Schlüssel', (w) => w.knoepfe.objet_schluessel)
  w = await p(); pruefe('Weg führt durch die Tür ins Lager', w.z < -2, String(w.z)); await pause(300); await bild('s7-lager')
  // Gegenstand in die Hand nehmen, dann die Kiste antippen
  await knopf('objet_schluessel'); await stelle('boite', 'schluessel'); await lesen(); await knopf('wahl_weiter')
  w = await bis('Kapitelende', (w) => w.knoten === 'ende'); await lesen(); await pause(300); await bild('s8-code')
  await knopf('wahl_fermer'); w = await bis('Welt', (w) => !w.offen)
  const code = w.code

  server_.geholt = []; server_.an = false
  await laden('?probe', (w) => w.knoepfe.fortsetzen)
  pruefe('Neuladen ohne Server: Paket und Spielstand sind noch da', !server_.geholt.includes('/geheim.zip'))
  await knopf('stand'); for (const z of 'ABCD1234') await knopf('z_' + z)
  await bild('s9-stand'); await knopf('z_ok'); await pause(300); pruefe('Falscher Spielstand-Code wird abgelehnt', !(await p()).im_spiel)
  for (let i = 0; i < 8; i++) await knopf('z_loeschen')
  for (const z of code.replaceAll('-', '')) await knopf('z_' + z)
  await knopf('z_ok'); w = await bis('Spiel', (w) => w.im_spiel)
  pruefe('Spielstand-Code stellt den Stand her', w.code === code && w.e.flags.includes('fertig'))
  // Klassencode im Feld fuer Spielstaende: holt das Drehbuch neu
  server_.an = true; await laden('?probe', (w) => w.knoepfe.stand); server_.geholt = []
  await knopf('stand'); for (const z of CODE) await knopf('z_' + z)
  await knopf('z_ok'); await bis('Titel', (w) => w.knoepfe.fortsetzen && !w.knoepfe.z_ok)
  pruefe('Klassencode geht auch im Feld für Spielstände', server_.geholt.includes('/geheim.zip'))
  await knopf('fortsetzen'); await bis('Spiel', (w) => w.im_spiel && w.stellen.temoin_1 !== undefined); await pause(600)
  await finger(540, 600); await bis('Gehen', (w) => w.geht); pruefe('Tippen auf den Boden geht hin', true)
})
