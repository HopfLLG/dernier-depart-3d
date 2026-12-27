# Lernabenteuer in Godot

3D-Lernspiel für den Browser, gebaut mit Godot 4.8 (Compatibility-Renderer) für ältere iPads. Dieser öffentliche Teil enthält das Programm und eine kleine Demofassung. Drehbuch, Bilder und Ton kommen als Datenpaket nach Eingabe des Klassencodes.

| Ordner | Inhalt |
|---|---|
| `godot/skripte/kern.gd` | Spielregeln und Spielstand-Codes, ohne Grafik und ohne Inhalt |
| `godot/skripte/welt.gd`, `gitter.gd` | Räume, Türen und Stellen aus den Paketdaten, Wegsuche |
| `godot/skripte/fenster.gd`, `spiel.gd` | Oberfläche und Ablauf |
| `godot/skripte/klang.gd` | Stimmen, Musik, Raumklang, Mundbewegung |
| `godot/skripte/auftakt.gd`, `vorspann.gd`, `stationen.gd` | Fahrt durch den Saal, Rundumfotos, Stationen und Klassenmodus. Laufen nur, wenn das passende Paket geladen ist |
| `godot/demo/` | Demofassung im selben Datenformat |
| `blender/` | Python-Skripte, die Räume und Figur bauen und das Licht backen: `flaechen.py` und `schilder.py` (Materialbilder), `bau.py` (Baukasten), `untergeschoss.py` (Einrichtung der sechs Räume und des Ausstellungssaals, mit `-- entwurf` als schnelle Vorschau), `figuren.py` (dreizehn Personen und ihre Bewegungen), `pastell.py` (Farbpalette für alles), `toene.py` (Raumklänge und Signale) |
| `werkzeuge/` | Build, Größengrenze, Sperre gegen geschützte Inhalte |
| `tests/` | Logik, Vergleich, Durchläufe in Chrome |

```bash
GODOT=/Pfad/zu/Godot python3 werkzeuge/bauen.py
node tests/spiel.mjs       # Demofassung durchspielen
node tests/technik.mjs     # Technikprobe (?technik)
node tests/netz.mjs        # langsames Netz, Start ohne Netz
node tests/live.mjs        # nach dem Veröffentlichen: die echte Seite
PAKET=… VORSPANN=… node tests/dauer.mjs   # Speicher darf bei Wiederholung nicht wachsen
swiftc -O tests/safari.swift -o bau/safari && SAFARI=bau/safari node tests/spiel.mjs   # im Browserkern von Safari (macOS)
```

Mit einem eigenen Paket: `tests/wege.gd` sucht die Handlungen bis zum Ende, `tests/durchspielen.mjs` spielt sie im Browser nach, `tests/vergleich.gd` prüft den Kern gegen eine Referenzdatei. Aufrufe stehen in den Dateien.

`tests/vorspann.mjs` und `tests/klasse.mjs` brauchen das Vorspann-Paket, der Klassenmodus läuft dabei gegen einen nachgebauten Server.

`werkzeuge/ohnenetz.js` wird beim Build zum Service Worker: Mit Netz kommt alles frisch vom Server, ohne Netz aus dem Vorrat des Browsers.

Lizenzen der Engine und ihrer Bestandteile schreibt der Build nach `LIZENZEN.txt`.

`konfig.json` enthält Adresse und öffentlichen Schlüssel des Servers für den Klassencode, nie den service_role-Schlüssel. Ohne Eintrag lässt sich ein Paket über „Paketdatei öffnen“ laden. `?probe` in der Adresse gibt den Zustand für die Tests aus.

## Bonusspiele und XP

- `skripte/bonus.gd` (Flipper, Kicker, Kisten stapeln) und `skripte/geraete.gd` (Automaten im Raum). Freiwillig, ohne Einfluss auf den Spielstand. Tests: `tests/bonus.gd`, `tests/bonus.mjs`, Kicker mit `TEIL=kicker`.
- `skripte/bonusszene.gd`: Szene und Frage zum Bonusspiel. Texte nur im geschützten Paket (`bonus` in `drehbuch.json`), ohne sie laufen die Spiele für sich.
- `skripte/erfahrung.gd`: XP je Aufgabe 100, 60, 30, 10 nach Zahl der Fehler. Nur auf dem Gerät gespeichert, nicht im Spielstand-Code. Test: `tests/xp.mjs`, dazu `tests/durchspielen.mjs`.
