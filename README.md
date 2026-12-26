# Technikprobe

Testraum in Godot 4.8 für den Browser. Er prüft, ob ein 3D-Spiel auf älteren iPads flüssig läuft. Alle Texte sind Demotexte.

| Ordner | Inhalt |
|---|---|
| `blender/` | Python-Skripte, die Räume und Figur bauen und das Licht backen |
| `godot/` | Spielprojekt (GDScript, Compatibility-Renderer) |
| `werkzeuge/` | Build, Größengrenze, Sperre gegen geschützte Inhalte |
| `tests/` | Logiktest in Godot, Durchlauf in Chrome |

```bash
blender -b -P blender/raeume.py      # Räume, rechnet einige Minuten (Entwurf: -- entwurf)
blender -b -P blender/figur.py
GODOT=/Pfad/zu/Godot python3 werkzeuge/bauen.py
node tests/browser.mjs bilder
```

`konfig.json` enthält Adresse und öffentlichen Schlüssel des Servers für den Klassencode, nie den service_role-Schlüssel. Ohne Eintrag läuft die Probe ohne Code. `?probe` in der Adresse gibt den Zustand für die Tests aus, `?lauf=60` kürzt den Messlauf auf 60 Sekunden.
