# Lernabenteuer in Godot

3D-Lernspiel für den Browser, gebaut mit Godot 4.8 (Compatibility-Renderer) für ältere iPads. Dieser öffentliche Teil enthält das Programm und eine kleine Demofassung. Drehbuch, Bilder und Ton kommen als Datenpaket nach Eingabe des Klassencodes.

| Ordner | Inhalt |
|---|---|
| `godot/skripte/kern.gd` | Spielregeln und Spielstand-Codes, ohne Grafik und ohne Inhalt |
| `godot/skripte/welt.gd`, `gitter.gd` | Räume, Türen und Stellen aus den Paketdaten, Wegsuche |
| `godot/skripte/fenster.gd`, `spiel.gd` | Oberfläche und Ablauf |
| `godot/skripte/klang.gd` | Stimmen, Musik, Raumklang, Mundbewegung |
| `godot/demo/` | Demofassung im selben Datenformat |
| `blender/` | Python-Skripte, die Räume und Figur bauen und das Licht backen: `flaechen.py` und `schilder.py` (Materialbilder), `bau.py` (Baukasten), `untergeschoss.py` (Einrichtung der sechs Räume, mit `-- entwurf` als schnelle Vorschau), `figuren.py` (zehn Personen und ihre Bewegungen), `pastell.py` (Farbpalette für alles), `toene.py` (Raumklänge und Signale) |
| `werkzeuge/` | Build, Größengrenze, Sperre gegen geschützte Inhalte |
| `tests/` | Logik, Vergleich, Durchläufe in Chrome |

```bash
GODOT=/Pfad/zu/Godot python3 werkzeuge/bauen.py
node tests/spiel.mjs       # Demofassung durchspielen
node tests/technik.mjs     # Technikprobe (?technik)
```

Mit einem eigenen Paket: `tests/wege.gd` sucht die Handlungen bis zum Ende, `tests/durchspielen.mjs` spielt sie im Browser nach, `tests/vergleich.gd` prüft den Kern gegen eine Referenzdatei. Aufrufe stehen in den Dateien.

`konfig.json` enthält Adresse und öffentlichen Schlüssel des Servers für den Klassencode, nie den service_role-Schlüssel. Ohne Eintrag lässt sich ein Paket über „Paketdatei öffnen“ laden. `?probe` in der Adresse gibt den Zustand für die Tests aus.
