"""Pastellpalette: hebt die Helligkeit und nimmt Saettigung weg, der Farbton bleibt (gerechnet in OkLab).
Gemeinsam fuer Raeume, Materialbilder und Kleidung. STAERKE 0 = Ausgangsfarben, 1 = volle Pastelltoene."""
import functools, math

STAERKE = 1.0


def _lin(v): return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
def _srgb(v): v = min(1, max(0, v)); return v * 12.92 if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055


def oklab(r, g, b):
    r, g, b = _lin(r), _lin(g), _lin(b)
    l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


def rgb(L, a, b):
    l, m, s = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3, (L - 0.1055613458 * a - 0.0638541728 * b) ** 3, (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    return (_srgb(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s), _srgb(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s), _srgb(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s))


@functools.lru_cache(200000)
def pastell(r, g, b, staerke=1.0):
    """sRGB 0..1 -> sRGB 0..1"""
    L, a, c = oklab(r, g, b); C = math.hypot(a, c)
    bunt = min(1, C / 0.08); t = staerke * STAERKE
    L2 = L + max(0, 0.94 - L) * (0.26 + 0.34 * bunt) * t
    f = 1 + ((0.105 * math.tanh(C * 0.60 / 0.105) / C if C > 1e-6 else 1) - 1) * t
    return rgb(L2, a * f, c * f)


def hexfarbe(h, staerke=1.0):
    return "#%02x%02x%02x" % tuple(round(v * 255) for v in pastell(*(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)), staerke))


def bild(i, staerke):
    """Pillow-Bild umfaerben, Alpha bleibt."""
    p = [tuple(round(v * 255) for v in pastell(r / 255, g / 255, b / 255, staerke)) for r, g, b in i.convert("RGB").getdata()]
    n = i.convert("RGB"); n.putdata(p)
    if i.mode == "RGBA": n.putalpha(i.getchannel("A"))
    return n
