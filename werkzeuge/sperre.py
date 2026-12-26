#!/usr/bin/env python3
"""Bricht ab, wenn geschuetzte Dateien, Namen oder Saetze im oeffentlichen Teil stehen.
sperrliste.txt enthaelt nur Pruefsummen, keine Inhalte. Erzeugt wird sie im privaten Teil.
d = Datei, n = Name, s = sechs Woerter in Folge."""
import hashlib, os, re, sys

WURZEL = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FOLGE = 6


def h(b):
    return hashlib.sha256(b if isinstance(b, bytes) else b.encode()).hexdigest()[:16]


def woerter(text):
    return re.findall(r"[a-zà-öø-ÿœßäöü]+", text.lower().replace("’", "'"))


def dateien():
    for ordner, unter, namen in os.walk(WURZEL):
        unter[:] = [u for u in unter if u not in (".git", ".godot", "__pycache__")]
        for n in namen:
            if n not in ("sperrliste.txt", ".DS_Store"):
                yield os.path.join(ordner, n)


def main():
    liste = {"d": set(), "n": set(), "s": set()}
    for z in open(os.path.join(WURZEL, "werkzeuge", "sperrliste.txt")):
        art, wert = z.split()
        liste[art].add(wert)
    if not all(liste.values()):
        sys.exit("Sperrliste ist unvollstaendig")
    funde = []
    for p in dateien():
        kurz, d = os.path.relpath(p, WURZEL), open(p, "rb").read()
        if h(d) in liste["d"]:
            funde.append(f"{kurz}: geschuetzte Datei")
        w = woerter(os.path.basename(p) + " ")
        if not p.endswith((".wasm", ".png", ".wav", ".glb", ".pck")):
            w += woerter(d.decode("utf-8", "replace"))
        else:  # lesbare Zeichenfolgen aus Binaerdateien
            w += woerter(" ".join(x.decode("utf-8", "replace") for x in re.findall(rb"[\x20-\x7e\xc3\xa0-\xbf]{5,}", d))) if not p.endswith((".wasm", ".png", ".wav")) else []
        for x in set(w):
            if h(x) in liste["n"]:
                funde.append(f"{kurz}: geschuetzter Name")
        for i in range(len(w) - FOLGE + 1):
            if h(" ".join(w[i:i + FOLGE])) in liste["s"]:
                funde.append(f"{kurz}: geschuetzter Satz")
                break
    print("\n".join(sorted(set(funde))) or "Sperre: nichts Geschuetztes gefunden")
    return 1 if funde else 0


if __name__ == "__main__":
    sys.exit(main())
