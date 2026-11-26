"""Dibuja las texturas de los procs del chamán.

- orbs_glow.tga y orbs_core.tga: 16 fotogramas (4x4 de 256x128) de tres orbes de luz girando en un
  anillo en el suelo, cada uno con su estela, como las bolas del Escudo de relámpagos. En una vuelta
  de la animación giran un tercio: con tres orbes iguales, la vuelta empalma. Clearcasting.
- ring_base.tga: el anillo quieto en el suelo: un círculo fino y otro más fino por dentro.
- pips_empty.tga, pips_full.tga y pips_glow.tga: una tira de 256x64 con cinco rombos: vacíos (solo
  el borde), llenos (con su brillo) y un brillo ancho detrás de los cinco. Maelstrom Weapon: el juego
  llena la tira de los llenos con las cargas, y la del brillo solo con cinco.
- proc_spot.tga: un brillo redondo para el destello del anillo.
- wind_glow.tga y wind_core.tga: 16 fotogramas (4x4 de 64x256) de ráfagas que suben, las de HunterGod
  (Quick Shots). Aquí son el maná que sube a los dos lados con Improved Stormstrike.
- arc.tga: un tajo en media luna, fino y brillante, detrás de ti. Flurry.
- glint.tga: un destello de cuatro puntas. Elemental Devastation.
- aura.tga: un óvalo suave y alto detrás de ti. Lightning Mastery, Rage of the Farseer y Nature's
  Swiftness, cada uno de su color.

Todo en blanco: el color lo pone el juego (SetVertexColor) y la transparencia es la intensidad.
Uso: python -I make_procs.py <carpeta media del addon>
Necesita: pip install pillow
"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SS = 4  # se dibuja grande y se reduce para suavizar bordes
COLS, ROWS = 4, 4
FRAMES = COLS * ROWS

RFW, RFH = 256, 128  # un fotograma del anillo
SQUASH = 0.38  # un círculo en el suelo, visto desde la cámara: más ancho que alto
RX = 104  # radio del anillo en píxeles finales, a lo ancho
ORBS = 3

PW, PH = 256, 64  # la tira de las cargas
PIPS = 5


def stretch(img, gain):
    """Sube la intensidad sin pasar de 255"""
    return img.point(lambda v: min(255, int(v * gain)))


def white(alpha):
    img = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
    img.putalpha(alpha)
    return img


def ground(angle, radius):
    """Un punto del círculo del suelo, visto desde la cámara (y hacia abajo)"""
    return (RFW / 2 + RX * radius * math.cos(angle)) * SS, (RFH / 2 + RX * SQUASH * radius * math.sin(angle)) * SS


def depth(angle):
    """Lo de delante (abajo) un poco más grande y fuerte que lo de detrás"""
    return 0.72 + 0.28 * (1 + math.sin(angle))


def dot(d, x, y, r, power):
    d.ellipse((x - r, y - r, x + r, y + r), fill=int(255 * min(1.0, power)))


# ---------------------------------------------------------------- Orbes

def orbs_layer(turn, scale, power=1.0):
    """Tres orbes en el anillo, girados turn (0 a 1 de un tercio de vuelta), con su estela detrás"""
    img = Image.new("L", (RFW * SS, RFH * SS), 0)
    d = ImageDraw.Draw(img)
    step = math.tau / ORBS
    for i in range(ORBS):
        head = i * step + turn * step
        # La estela: puntos cada vez más pequeños y débiles hacia atrás
        trail = 22
        for k in range(trail, 0, -1):
            a = head - k * 0.045
            x, y = ground(a, 1.0)
            fade = 1 - k / (trail + 1)
            dot(d, x, y, 3.2 * scale * SS * depth(a) * (0.35 + 0.65 * fade), power * fade * 0.7)
        x, y = ground(head, 1.0)
        dot(d, x, y, 5.5 * scale * SS * depth(head), power)
    return img


def orbs_frame(turn):
    glow = ImageChops.add(stretch(orbs_layer(turn, 2.6).filter(ImageFilter.GaussianBlur(4 * SS)), 2.4),
                          stretch(orbs_layer(turn, 1.6).filter(ImageFilter.GaussianBlur(1.6 * SS)), 1.4))
    core = ImageChops.add(orbs_layer(turn, 0.8).filter(ImageFilter.GaussianBlur(0.4 * SS)),
                          orbs_layer(turn, 1.3, 0.4).filter(ImageFilter.GaussianBlur(0.9 * SS)))
    return [layer.resize((RFW, RFH), Image.LANCZOS) for layer in (glow, core)]


def orbs_sheets():
    glow_sheet = Image.new("L", (RFW * COLS, RFH * ROWS), 0)
    core_sheet = Image.new("L", (RFW * COLS, RFH * ROWS), 0)
    for n in range(FRAMES):
        glow, core = orbs_frame(n / FRAMES)
        x, y = (n % COLS) * RFW, (n // COLS) * RFH
        glow_sheet.paste(glow, (x, y))
        core_sheet.paste(core, (x, y))
    return white(glow_sheet), white(core_sheet)


def ring_base():
    """El anillo quieto: un círculo fino en el borde y otro más fino por dentro"""
    def layer(scale, power=1.0):
        img = Image.new("L", (RFW * SS, RFH * SS), 0)
        d = ImageDraw.Draw(img)
        for radius, width, strength in ((1.0, 1.4, 0.75), (0.62, 0.9, 0.5)):
            pts = [ground(math.tau * k / 180, radius) for k in range(181)]
            for (ax, ay), (bx, by), k in zip(pts, pts[1:], range(180)):
                a = math.tau * (k + 0.5) / 180
                w = width * scale * SS * depth(a)
                d.line((ax, ay, bx, by), fill=int(255 * power * strength), width=max(1, round(w)))
        return img
    glow = stretch(layer(3.0).filter(ImageFilter.GaussianBlur(3.5 * SS)), 1.6)
    core = layer(1.0).filter(ImageFilter.GaussianBlur(0.3 * SS))
    return white(ImageChops.add(glow, core).resize((RFW, RFH), Image.LANCZOS))


# ---------------------------------------------------------------- Cargas

def diamond(d, cx, cy, rx, ry, fill=None, outline=None, width=1):
    pts = [(cx, cy - ry), (cx + rx, cy), (cx, cy + ry), (cx - rx, cy)]
    if fill is not None:
        d.polygon(pts, fill=fill)
    if outline is not None:
        d.line(pts + [pts[0]], fill=outline, width=width, joint="curve")


def pip_centres():
    cell = PW / PIPS
    return [((i + 0.5) * cell * SS, PH / 2 * SS) for i in range(PIPS)]


def pips(kind):
    img = Image.new("L", (PW * SS, PH * SS), 0)
    d = ImageDraw.Draw(img)
    rx, ry = 15 * SS, 22 * SS
    for cx, cy in pip_centres():
        if kind == "empty":
            diamond(d, cx, cy, rx, ry, fill=60, outline=200, width=round(2.2 * SS))
        else:
            diamond(d, cx, cy, rx, ry, fill=255)
    if kind == "empty":
        return white(img.filter(ImageFilter.GaussianBlur(0.4 * SS)).resize((PW, PH), Image.LANCZOS))
    # Lleno: el rombo con un brillo alrededor y el centro aún más claro
    glow = stretch(img.filter(ImageFilter.GaussianBlur(5 * SS)), 1.5)
    inner = Image.new("L", img.size, 0)
    di = ImageDraw.Draw(inner)
    for cx, cy in pip_centres():
        diamond(di, cx, cy, rx * 0.45, ry * 0.45, fill=255)
    core = ImageChops.add(img.filter(ImageFilter.GaussianBlur(0.5 * SS)), inner.filter(ImageFilter.GaussianBlur(2 * SS)))
    return white(ImageChops.add(glow, core).resize((PW, PH), Image.LANCZOS))


def pips_glow():
    """Un brillo ancho y suave detrás de los cinco: las cargas al completo"""
    alpha = Image.new("L", (PW, PH))
    for y in range(PH):
        for x in range(PW):
            dx, dy = (x + 0.5) / PW * 2 - 1, (y + 0.5) / PH * 2 - 1
            bell = math.exp(-(dx * dx) / 0.45 - (dy * dy) / 0.25)
            edge = max(0.0, 1 - dx ** 8) * max(0.0, 1 - dy * dy)
            alpha.putpixel((x, y), int(255 * bell * edge))
    return white(alpha)


# ---------------------------------------------------------------- Viento (de HunterGod)

WFW, WFH = 64, 256  # un fotograma del viento: estrecho, las ráfagas juntas


def brush(d, pts, widths, power):
    """Una línea de grosor variable: tramos cortos con las puntas redondas"""
    fill = int(255 * power)
    for (ax, ay), (bx, by), w in zip(pts, pts[1:], widths):
        if w <= 0.2:
            continue
        d.line((ax, ay, bx, by), fill=fill, width=max(1, round(w)))
        r = w / 2
        d.ellipse((bx - r, by - r, bx + r, by + r), fill=fill)


def gusts(seed):
    """Las ráfagas de una columna: dónde, lo largas, lo gruesas y lo rápidas que van"""
    rng = random.Random(seed)
    out = []
    for i in range(7):
        out.append(dict(
            x=rng.uniform(-13, 13),
            length=rng.uniform(64, 132),
            width=rng.uniform(1.8, 3.4),
            laps=1 if i % 3 else 2,  # alturas enteras por vuelta: la animación empalma
            phase=rng.uniform(0, 1),
            sway=rng.uniform(2.5, 5.0),
            wobble=rng.uniform(0, math.tau),
            power=rng.uniform(0.55, 1.0),
        ))
    return out


def wind_layer(gs, t, scale, power=1.0):
    """Las ráfagas en el momento t (0 a 1 de la vuelta), con el grosor por scale"""
    w, h = WFW * SS, WFH * SS
    img = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(img)
    for g in gs:
        head = ((g["phase"] - g["laps"] * t) % 1.0) * h  # sube: la y baja con el tiempo
        length = g["length"] * SS
        for shift in (-h, 0, h):  # la que sale por arriba entra por abajo
            top = head + shift
            if top > h or top + length < 0:
                continue
            n = 28
            pts, widths = [], []
            for k in range(n + 1):
                q = k / n
                y = top + q * length
                x = w / 2 + g["x"] * SS + g["sway"] * SS * math.sin(math.tau * 1.5 * y / h + g["wobble"])
                pts.append((x, y))
                # Más gruesa cerca de la cabeza, afilada en la cola
                profile = (math.sin(math.pi * min(1.0, q * 1.15)) ** 0.7) * (1 - 0.55 * q)
                widths.append(g["width"] * scale * SS * profile)
            brush(d, pts, widths[1:], g["power"] * power)
    return img


def fade_ends(img, edge=0.2):
    """Se apaga suave arriba y abajo, para que las ráfagas aparezcan y se vayan sin corte"""
    mask = Image.new("L", (1, img.size[1]))
    for y in range(img.size[1]):
        t = y / (img.size[1] - 1)
        e = min(t, 1 - t) / edge
        mask.putpixel((0, y), int(255 * min(1.0, e) ** 1.6))
    return ImageChops.multiply(img, mask.resize(img.size))


def wind_frame(gs, t):
    glow = ImageChops.add(stretch(wind_layer(gs, t, 4.0).filter(ImageFilter.GaussianBlur(4 * SS)), 2.4),
                          stretch(wind_layer(gs, t, 2.2).filter(ImageFilter.GaussianBlur(1.8 * SS)), 1.4))
    core = ImageChops.add(wind_layer(gs, t, 1.0).filter(ImageFilter.GaussianBlur(0.3 * SS)),
                          wind_layer(gs, t, 1.9, 0.45).filter(ImageFilter.GaussianBlur(0.8 * SS)))
    return [fade_ends(layer).resize((WFW, WFH), Image.LANCZOS) for layer in (glow, core)]


def wind_sheets():
    gs = gusts(4242)
    glow_sheet = Image.new("L", (WFW * COLS, WFH * ROWS), 0)
    core_sheet = Image.new("L", (WFW * COLS, WFH * ROWS), 0)
    for n in range(FRAMES):
        glow, core = wind_frame(gs, n / FRAMES)
        x, y = (n % COLS) * WFW, (n // COLS) * WFH
        glow_sheet.paste(glow, (x, y))
        core_sheet.paste(core, (x, y))
    return white(glow_sheet), white(core_sheet)


# ---------------------------------------------------------------- Tajo, destello y aura

def arc():
    """Una media luna fina de izquierda a derecha, más gruesa en el centro y afilada en las puntas"""
    w, h = 256, 128
    def layer(scale, power=1.0):
        img = Image.new("L", (w * SS, h * SS), 0)
        d = ImageDraw.Draw(img)
        pts, widths = [], []
        n = 60
        for k in range(n + 1):
            q = k / n
            a = math.pi * (0.12 + 0.76 * q)
            pts.append(((w / 2 - 104 * math.cos(a)) * SS, (h * 0.78 - 72 * math.sin(a)) * SS))
            widths.append(5.5 * scale * SS * math.sin(math.pi * q) ** 0.8)
        brush(d, pts, widths[1:], power)
        return img
    glow = stretch(layer(2.8).filter(ImageFilter.GaussianBlur(4 * SS)), 2.0)
    core = layer(1.0).filter(ImageFilter.GaussianBlur(0.4 * SS))
    return white(ImageChops.add(glow, core).resize((w, h), Image.LANCZOS))


def glint():
    """Cuatro puntas finas en cruz, con un brillo redondo en el centro"""
    size = 128
    img = Image.new("L", (size * SS, size * SS), 0)
    d = ImageDraw.Draw(img)
    c = size / 2 * SS
    for angle, length in ((0, 60), (math.pi / 2, 60), (math.pi / 4, 26), (3 * math.pi / 4, 26)):
        for sign in (1, -1):
            pts = [(c + sign * math.cos(angle) * length * SS * q, c + sign * math.sin(angle) * length * SS * q)
                   for q in [k / 30 for k in range(31)]]
            widths = [6 * SS * (1 - k / 30) ** 1.3 for k in range(1, 31)]
            brush(d, pts, widths, 1.0)
    core = img.filter(ImageFilter.GaussianBlur(0.6 * SS))
    glow = stretch(img.filter(ImageFilter.GaussianBlur(6 * SS)), 1.8)
    spot = Image.new("L", img.size, 0)
    ImageDraw.Draw(spot).ellipse((c - 9 * SS, c - 9 * SS, c + 9 * SS, c + 9 * SS), fill=255)
    spot = spot.filter(ImageFilter.GaussianBlur(5 * SS))
    return white(ImageChops.add(ImageChops.add(glow, core), spot).resize((size, size), Image.LANCZOS))


# ---------------------------------------------------------------- Brillos

def soft(w, h, sx, sy):
    """Una campana suave que llega a cero en los bordes"""
    alpha = Image.new("L", (w, h))
    for y in range(h):
        for x in range(w):
            dx, dy = (x + 0.5) / w * 2 - 1, (y + 0.5) / h * 2 - 1
            bell = math.exp(-(dx * dx) / sx - (dy * dy) / sy)
            edge = max(0.0, 1 - dx * dx) * max(0.0, 1 - dy * dy)
            alpha.putpixel((x, y), int(255 * bell * edge))
    return white(alpha)


if __name__ == "__main__":
    media = Path(sys.argv[1])
    glow, core = orbs_sheets()
    glow.save(media / "orbs_glow.tga")
    core.save(media / "orbs_core.tga")
    ring_base().save(media / "ring_base.tga")
    pips("empty").save(media / "pips_empty.tga")
    pips("full").save(media / "pips_full.tga")
    pips_glow().save(media / "pips_glow.tga")
    soft(128, 128, 0.22, 0.22).save(media / "proc_spot.tga")
    glow, core = wind_sheets()
    glow.save(media / "wind_glow.tga")
    core.save(media / "wind_core.tga")
    arc().save(media / "arc.tga")
    glint().save(media / "glint.tga")
    soft(128, 256, 0.18, 0.3).save(media / "aura.tga")
    print("orbs_glow, orbs_core, ring_base, pips_empty, pips_full, pips_glow, proc_spot, wind_glow, wind_core, arc, "
          "glint, aura")
