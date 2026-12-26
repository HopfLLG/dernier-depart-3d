#!/usr/bin/env python3
"""Baut die Web-Fassung nach bau/web und prueft sie. Aufruf: python3 werkzeuge/bauen.py
Godot-Pfad ueber GODOT, sonst 'godot'."""
import gzip, hashlib, json, os, shutil, subprocess, sys

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WEB = os.path.join(WURZEL, "bau", "web")
GODOT = os.environ.get("GODOT", "godot")
MB = 1_000_000
# Oeffentlicher Anteil des Starts: 40 MB abzueglich 10 MB fuer das geschuetzte Startpaket
GRENZE_START, GRENZE_KAPITEL = 30 * MB, 25 * MB


def godot(*a):
    r = subprocess.run([GODOT, "--headless", "--path", os.path.join(WURZEL, "godot"), *a], capture_output=True, text=True)
    aus = r.stdout + r.stderr
    schlimm = [z for z in aus.splitlines() if "SCRIPT ERROR" in z or "Parse Error" in z or z.startswith("ERROR")]
    if r.returncode or schlimm:
        sys.exit("Godot meldet Fehler:\n" + aus[-4000:])
    return aus


shutil.rmtree(WEB, ignore_errors=True)
os.makedirs(WEB)
godot("--import")
print(godot("-s", os.path.join(WURZEL, "tests", "logik.gd")).split("godotengine.org")[-1].strip())
# Der Export selbst bemerkt Tippfehler in Skripten nicht
for n in sorted(os.listdir(os.path.join(WURZEL, "godot", "skripte"))):
    if n.endswith(".gd"):
        godot("--check-only", "--script", "res://skripte/" + n)
godot("--export-release", "Web", os.path.join(WEB, "index.html"))
godot("--export-pack", "Kapitel2", os.path.join(WEB, "kapitel2.pck"))
godot("--export-pack", "Technik", os.path.join(WEB, "technik.pck"))

os.environ["ZIEL"] = os.path.join(WEB, "LIZENZEN.txt")
godot("-s", os.path.join(WURZEL, "werkzeuge", "lizenzen.gd"))

konfig = json.load(open(os.path.join(WURZEL, "konfig.json")))
# konfig.json ist oeffentlich lesbar: nur eine echte Adresse mit dem oeffentlichen Schluessel darf hinein
url, schluessel = str(konfig.get("supabase_url", "")), str(konfig.get("supabase_key", ""))
if (url or schluessel) and not (url.startswith("https://") and schluessel.startswith("sb_publishable_")):
    print("ACHTUNG: konfig.json enthaelt keine gueltige Adresse mit sb_publishable_-Schluessel, der Build bleibt ohne Server")
    konfig["supabase_url"] = konfig["supabase_key"] = ""
konfig["kapitel"] = {}
for k in ("kapitel2", "technik"):
    daten = open(os.path.join(WEB, k + ".pck"), "rb").read()
    konfig["kapitel"][k] = {"sha256": hashlib.sha256(daten).hexdigest(), "groesse": len(daten)}
json.dump(konfig, open(os.path.join(WEB, "konfig.json"), "w"))
open(os.path.join(WEB, ".nojekyll"), "w").close()

# Vorrat fuer den Start ohne Netz
vorrat = [n for n in sorted(os.listdir(WEB)) if n not in (".nojekyll", "kapitel2.pck", "technik.pck", "LIZENZEN.txt")]
fassung = hashlib.sha256(b"".join(open(os.path.join(WEB, n), "rb").read() for n in vorrat)).hexdigest()[:16]
sw = open(os.path.join(WURZEL, "werkzeuge", "ohnenetz.js")).read().replace("%FASSUNG%", fassung).replace("%DATEIEN%", json.dumps(["./"] + vorrat))
open(os.path.join(WEB, "ohnenetz.js"), "w").write(sw)

start = 0
for n in sorted(os.listdir(WEB)):
    d = open(os.path.join(WEB, n), "rb").read()
    # GitHub Pages komprimiert Text und WebAssembly, .pck nicht
    g = len(gzip.compress(d, 6)) if n.endswith((".wasm", ".js", ".html", ".json")) else len(d)
    print(f"{n:42}{len(d) / MB:8.2f} MB  geladen {g / MB:6.2f} MB")
    if n not in ("kapitel2.pck", "technik.pck", "LIZENZEN.txt"):
        start += g
print(f"Start zusammen: {start / MB:.1f} MB (Grenze {GRENZE_START / MB:.0f})")
if start > GRENZE_START or len(daten) > GRENZE_KAPITEL:
    sys.exit("Downloadziel ueberschritten")
sys.exit(subprocess.run([sys.executable, os.path.join(WURZEL, "werkzeuge", "sperre.py")]).returncode)
