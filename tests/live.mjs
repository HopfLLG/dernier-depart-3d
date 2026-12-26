// Die veroeffentlichte Seite mit echten Servern, ohne Klassencode. Nach jeder Veroeffentlichung: node tests/live.mjs
import { ablauf, befehl, bild, bis, knopf, pruefe, sende } from './chrome.mjs'
await ablauf(async()=>{ const t=Date.now(); await sende('Page.navigate',{url:'https://hopfllg.github.io/dernier-depart-3d/?probe'}); await bis('Start',(w)=>w.knoepfe.ohne,120000); console.log('Start nach',(Date.now()-t)/1000,'s')
pruefe('Tastenfeld für den Klassencode ist da', !!(await bis('Start',(w)=>w.knoepfe.ohne)).knoepfe.taste_1)
await knopf('ohne'); await bis('T',(w)=>w.knoepfe.neu); await knopf('neu'); await bis('S',(w)=>w.im_spiel&&w.knoepfe.karte_zu); await knopf('karte_zu'); await befehl({stelle:'temoin_1',gehen:true}); await bis('D',(w)=>w.offen); pruefe('Echte Seite spielt die Demo',true); await bild('live') })
