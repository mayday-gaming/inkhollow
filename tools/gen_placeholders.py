#!/usr/bin/env python3
"""Genera i placeholder "dipinti" del gioco.

Ogni file prodotto è un segnaposto sostituibile: un'illustrazione vera con lo
stesso nome e le stesse dimensioni lo rimpiazza senza toccare il codice.

Uso:  python3 tools/gen_placeholders.py [--out assets/art]
"""
import argparse
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

TAU = math.tau


# ---------------------------------------------------------------- utilità ---

def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def mix(a, b, t):
    return a * (1.0 - t) + b * t


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def value_noise(w, h, cells_x, cells_y, rng, wrap_x=True, wrap_y=False):
    """Rumore morbido in [0,1]; periodico in x (e opzionalmente in y)."""
    grid = rng.random((cells_y + 1, cells_x + 1))
    if wrap_x:
        grid[:, -1] = grid[:, 0]
    if wrap_y:
        grid[-1, :] = grid[0, :]
    img = Image.fromarray((grid * 255).astype(np.uint8), "L")
    big = img.resize((w + w // cells_x, h + h // max(cells_y, 1)), Image.BICUBIC)
    arr = np.asarray(big, dtype=np.float32)[:h, :w] / 255.0
    return arr


def fbm(w, h, base_cells, octaves, rng, wrap_y=False, aspect=1.0):
    out = np.zeros((h, w), np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        cx = base_cells * (2 ** o)
        cy = max(1, int(round(cx * h / w * aspect)))
        out += value_noise(w, h, cx, cy, rng, True, wrap_y) * amp
        total += amp
        amp *= 0.5
    return out / total


def brush(w, h, rng, strokes_x=64, strokes_y=6):
    """Texture a pennellate orizzontali: rumore stirato lungo x."""
    small = rng.random((strokes_x * 2, strokes_y * 6)).astype(np.float32).T
    img = Image.fromarray((small * 255).astype(np.uint8), "L")
    img = img.resize((w, h), Image.BICUBIC).filter(ImageFilter.GaussianBlur(1.2))
    return np.asarray(img, dtype=np.float32) / 255.0


def periodic_ridge(w, rng, base, harmonics):
    """Profilo periodico: lista di (frequenza_intera, ampiezza)."""
    x = np.arange(w) / w
    y = np.full(w, float(base))
    for f, a in harmonics:
        y += a * np.sin(TAU * f * x + rng.random() * TAU)
    return y


def to_rgba(rgb, alpha):
    a = np.clip(alpha, 0, 1)[..., None]
    arr = np.concatenate([np.clip(rgb, 0, 1), a], axis=2)
    return Image.fromarray((arr * 255).astype(np.uint8), "RGBA")


def painterly_fill(h, w, top, bottom, rng, haze=None, haze_amt=0.0, brush_amt=0.10):
    ys = np.linspace(0, 1, h)[:, None, None]
    rgb = mix(top[None, None, :], bottom[None, None, :], ys)
    rgb = np.broadcast_to(rgb, (h, w, 3)).copy()
    b = brush(w, h, rng)
    n = fbm(w, h, 6, 3, rng)
    rgb *= (1.0 + brush_amt * (b[..., None] - 0.5) * 2.0 + 0.06 * (n[..., None] - 0.5))
    if haze is not None:
        rgb = mix(rgb, haze[None, None, :], haze_amt)
    return rgb


def soft_mask_from_draw(w, h, draw_fn, blur=2.0, rng=None, edge_noise=0.0, wrap=True):
    """Disegna una maschera a 2x, la ammorbidisce e la sfrangia con rumore."""
    s = 2
    big_w = w * s * (3 if wrap else 1)
    m = Image.new("L", (big_w, h * s), 0)
    d = ImageDraw.Draw(m)
    offsets = (-w, 0, w) if wrap else (0,)
    for off in offsets:
        draw_fn(d, s, (off + (w if wrap else 0)) * s)
    m = m.filter(ImageFilter.GaussianBlur(blur * s))
    m = m.resize((big_w // s, h), Image.LANCZOS)
    arr = np.asarray(m, dtype=np.float32) / 255.0
    if wrap:
        arr = arr[:, w:2 * w]
    if edge_noise > 0 and rng is not None:
        n = fbm(w, h, 24, 2, rng)
        arr = smoothstep(0.5 - edge_noise, 0.5 + edge_noise, arr + (n - 0.5) * edge_noise * 1.6)
    return arr


def clear_edges(img, top=3, bottom=2):
    """Righe trasparenti in alto e in basso: con la ripetizione attiva il filtro
    bilineare non "pesca" più il bordo opposto (niente filo chiaro in cima)."""
    a = np.asarray(img).copy()
    a[:top, :, 3] = 0
    a[-bottom:, :, 3] = 0
    return Image.fromarray(a, "RGBA")


AREA = "primalba"


def save(img, out, rel):
    if AREA != "primalba" and rel.startswith("environments/primalba/"):
        rel = rel.replace("environments/primalba/", "environments/%s/" % AREA)
    if "environments/" in rel and img.size[0] == W:
        img = clear_edges(img)
    path = os.path.join(out, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    print(f"  {rel:46s} {img.size[0]}x{img.size[1]}")


# ------------------------------------------------------------ palette ------

P = {
    "sky_top": hexc("#5e4e86"),
    "sky_mid": hexc("#c98aa0"),
    "sky_low": hexc("#f2a98a"),
    "horizon": hexc("#ffd6a0"),
    "haze": hexc("#f6c6a6"),
    "island": hexc("#b48fb0"),
    "island_rock": hexc("#8f6f98"),
    "mount": hexc("#a688a8"),
    "hill": hexc("#9a9a8c"),
    "far_forest": hexc("#6f8a76"),
    "near_forest": hexc("#3f5e50"),
    "moss": hexc("#4f7656"),
    "moss_light": hexc("#86a86a"),
    "dirt": hexc("#5b4436"),
    "dirt_dark": hexc("#3a2b26"),
    "fg": hexc("#1b2621"),
    "cream": hexc("#f3e2cb"),
    "cloak": hexc("#5f8f8a"),
    "cloak_dark": hexc("#46706d"),
    "trousers": hexc("#433848"),
    "hair": hexc("#6a3f30"),
    "coral": hexc("#e2674f"),
    "cap": hexc("#e07a5f"),
    "stone": hexc("#8a8598"),
}

W = 2048  # larghezza dei livelli di parallasse (ripetibili)


# ------------------------------------------------------------- livelli -----

def gen_sky(out, rng):
    w, h = 1280, 720
    ys = np.linspace(0, 1, h)[:, None]
    stops = [(0.0, P["sky_top"]), (0.42, P["sky_mid"]), (0.72, P["sky_low"]), (1.0, P["horizon"])]
    rgb = np.zeros((h, w, 3), np.float32)
    for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
        m = ((ys >= t0) & (ys <= t1))[..., None]
        t = ((ys - t0) / (t1 - t0))[..., None]
        rgb = np.where(m, mix(c0, c1, np.clip(t, 0, 1)), rgb)
    # Nuvole a pennellate: bande morbide colorate dal tramonto
    clouds = fbm(w, h, 4, 3, rng, aspect=0.25)
    clouds = np.asarray(Image.fromarray((clouds * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(18)),
                        dtype=np.float32) / 255.0
    band = smoothstep(0.52, 0.75, clouds) * smoothstep(0.05, 0.25, ys) * (1 - smoothstep(0.55, 0.8, ys))
    rgb = mix(rgb, hexc("#ffd2b8")[None, None, :], (band * 0.55)[..., None])
    b = brush(w, h, rng, 40, 10)
    rgb *= 1.0 + 0.05 * (b[..., None] - 0.5)
    save(to_rgba(rgb, np.ones((h, w))), out, "environments/primalba/sky.png")


def gen_islands(out, rng):
    """Isole fluttuanti lontane, con castello (finestra della sorpresa) e una
    cascata che cade verso l'alto."""
    h = 420
    color = mix(P["island"], P["haze"], 0.35)
    rock = mix(P["island_rock"], P["haze"], 0.45)
    islands = [(520, 190, 300, 70), (1180, 120, 170, 50), (1640, 230, 220, 60), (1960, 95, 110, 34)]
    castle = {"x": 520, "base": 172}

    def draw(d, s, ox):
        for cx, cy, iw, depth in islands:
            pts = []
            for i in range(41):
                t = i / 40
                x = cx - iw / 2 + iw * t
                bump = math.sin(t * math.pi) * 10 + math.sin(t * 17 + cx) * 3
                pts.append((x, cy - bump))
            for i in range(41):
                t = 1 - i / 40
                x = cx - iw / 2 + iw * t
                k = abs(t - 0.5) * 2
                pts.append((x, cy + depth * (1 - k ** 1.6) ** 0.8 + math.sin(t * 23) * 4))
            d.polygon([(ox + x * s, y * s) for x, y in pts], fill=255)
        # Castello: torri e tetti conici
        cx, base = castle["x"], castle["base"]
        for tx, tw, th in [(-46, 26, 70), (-14, 34, 104), (24, 24, 62), (52, 18, 44)]:
            x0 = cx + tx
            d.rectangle([ox + x0 * s, (base - th) * s, ox + (x0 + tw) * s, base * s], fill=255)
            d.polygon([(ox + (x0 - 4) * s, (base - th) * s), (ox + (x0 + tw + 4) * s, (base - th) * s),
                       (ox + (x0 + tw / 2) * s, (base - th - tw * 1.4) * s)], fill=255)

    mask = soft_mask_from_draw(W, h, draw, blur=0.8, rng=rng, edge_noise=0.12)
    ys = np.linspace(0, 1, h)[:, None]
    rgb = painterly_fill(h, W, color * 1.08, rock, rng, brush_amt=0.08)
    # Luce del tramonto sul bordo superiore delle isole
    rim = np.clip(mask - np.roll(mask, 6, axis=0), 0, 1)
    rgb = mix(rgb, hexc("#ffd9b0")[None, None, :], (rim * 0.7)[..., None])
    # Finestre spente del castello (tutte tranne quella della sorpresa)
    img = to_rgba(rgb, mask)
    d = ImageDraw.Draw(img)
    for wx, wy in [(-36, 130), (-1, 98), (30, 140)]:
        d.rectangle([castle["x"] + wx, wy, castle["x"] + wx + 4, wy + 7], fill=(120, 92, 130, 255))
    # Cascata che cade verso il cielo dall'isola più a destra
    fall = Image.new("RGBA", (W, h), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fall)
    fx, fy = 1640, 225
    for i in range(60):
        t = i / 60
        fd.line([(fx - 8 + rng.random() * 16, fy - t * 220), (fx - 8 + rng.random() * 16, fy - t * 220 - 14)],
                fill=(255, 240, 230, int(150 * (1 - t))), width=2)
    fall = fall.filter(ImageFilter.GaussianBlur(1.5))
    img = Image.alpha_composite(fall, img)
    save(img, out, "environments/primalba/islands.png")
    return {"window": [castle["x"] - 14 + 17 - 2, castle["base"] - 104 + 34]}


def ridge_layer(out, rng, rel, h, base, harmonics, top, bottom, haze_amt, rim_amt=0.4, edge=0.08, trees=None):
    ridge = periodic_ridge(W, rng, base, harmonics)

    def draw(d, s, ox):
        pts = [(ox + x * s, ridge[x] * s) for x in range(0, W, 4)] + [(ox + W * s, ridge[0] * s)]
        pts += [(ox + W * s, h * s), (ox, h * s)]
        d.polygon(pts, fill=255)
        if trees:
            trees(d, s, ox, ridge)

    mask = soft_mask_from_draw(W, h, draw, blur=1.0, rng=rng, edge_noise=edge)
    rgb = painterly_fill(h, W, top, bottom, rng, P["haze"], haze_amt)
    rim = np.clip(mask - np.roll(mask, 5, axis=0), 0, 1)
    rgb = mix(rgb, hexc("#ffd2a8")[None, None, :], (rim * rim_amt)[..., None])
    save(to_rgba(rgb, mask), out, rel)


def tree_drawer(rng, count, size, trunk, jitter=0.3, y_off=6):
    specs = [(rng.random() * W, size * (1 - jitter + rng.random() * jitter * 2)) for _ in range(count)]

    def draw(d, s, ox, ridge):
        for x, sz in specs:
            gy = ridge[int(x) % W] + y_off
            if trunk:
                d.rectangle([ox + (x - sz * 0.06) * s, (gy - sz * 0.9) * s, ox + (x + sz * 0.06) * s, gy * s], fill=255)
            for k in range(7):
                a = k / 7 * TAU
                r = sz * (0.32 + 0.12 * math.sin(a * 3 + x))
                bx = x + math.cos(a) * sz * 0.22
                by = gy - sz * 1.0 + math.sin(a) * sz * 0.25
                d.ellipse([ox + (bx - r) * s, (by - r) * s, ox + (bx + r) * s, (by + r) * s], fill=255)
            # cima appuntita in stile abete per alcune piante
            if int(x) % 3 == 0:
                d.polygon([(ox + (x - sz * 0.35) * s, (gy - sz * 0.9) * s), (ox + (x + sz * 0.35) * s, (gy - sz * 0.9) * s),
                           (ox + x * s, (gy - sz * 1.75) * s)], fill=255)
    return draw


def gen_foreground(out, rng):
    """Erba e foglie scure in primo piano, sfocate (profondità di campo)."""
    h = 300

    def draw(d, s, ox):
        for _ in range(170):
            x = rng.random() * W
            bh = 30 + rng.random() * 120 * (1.6 if rng.random() < 0.12 else 1.0)
            lean = (rng.random() - 0.5) * 60
            wdt = 4 + rng.random() * 8
            d.polygon([(ox + (x - wdt) * s, h * s), (ox + (x + wdt) * s, h * s),
                       (ox + (x + lean) * s, (h - bh) * s)], fill=255)
        d.rectangle([ox, (h - 26) * s, ox + W * s, h * s], fill=255)

    mask = soft_mask_from_draw(W, h, draw, blur=3.5)
    rgb = painterly_fill(h, W, P["fg"] * 1.25, P["fg"] * 0.8, rng, brush_amt=0.12)
    rgb = mix(rgb, hexc("#4a3a40")[None, None, :], 0.15)
    save(to_rgba(rgb, mask * 0.97), out, "environments/primalba/foreground.png")


# --------------------------------------------------------------- terreno ---

def gen_ground_tiles(out, rng):
    s = 256
    n = fbm(s, s, 4, 4, rng, wrap_y=True)
    n2 = fbm(s, s, 16, 2, rng, wrap_y=True)
    rgb = mix(P["dirt"][None, None, :], P["dirt_dark"][None, None, :], (n * 0.9 + n2 * 0.3)[..., None])
    stones = smoothstep(0.68, 0.74, n2) * 0.35
    rgb = mix(rgb, P["stone"][None, None, :] * 0.75, stones[..., None])
    save(to_rgba(rgb, np.ones((s, s))), out, "environments/primalba/dirt.png")

    # Striscia d'erba per il bordo superiore del terreno (ripetibile in x)
    gw, gh = 256, 64
    img = Image.new("RGBA", (gw * 3, gh * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    base = gh * 2 * 0.55
    d.rectangle([0, base, gw * 3, gh * 2], fill=255)
    blades = [(rng.random() * gw, 10 + rng.random() * 34, (rng.random() - 0.5) * 14) for _ in range(90)]
    for off in (0, gw, 2 * gw):
        for x, bh, lean in blades:
            d.polygon([((off + x - 3) * 2 / 2 * 1, base), ((off + x + 3), base), ((off + x + lean), base - bh * 2)], fill=255)
    img = img.filter(ImageFilter.GaussianBlur(1.2)).resize((gw * 3, gh), Image.LANCZOS)
    a = np.asarray(img, dtype=np.float32)[:, gw:2 * gw, 3] / 255.0
    ys = np.linspace(0, 1, gh)[:, None]
    rgb = mix(P["moss_light"][None, None, :], P["moss"][None, None, :] * 0.7, smoothstep(0.2, 1.0, ys)[..., None])
    rgb = np.broadcast_to(rgb, (gh, gw, 3)) * (1 + 0.1 * (brush(gw, gh, rng, 30, 4)[..., None] - 0.5))
    save(to_rgba(rgb, a), out, "environments/primalba/grass_strip.png")


def capsule_sprite(w, h, top, bottom, rng, radius=None, moss=None):
    r = radius if radius is not None else min(w, h) // 2
    m = Image.new("L", (w * 2, h * 2), 0)
    ImageDraw.Draw(m).rounded_rectangle([2, 2, w * 2 - 3, h * 2 - 3], radius=r * 2, fill=255)
    m = m.filter(ImageFilter.GaussianBlur(1.5)).resize((w, h), Image.LANCZOS)
    a = np.asarray(m, dtype=np.float32) / 255.0
    rgb = painterly_fill(h, w, top, bottom, rng, brush_amt=0.14)
    if moss is not None:
        ys = np.linspace(0, 1, h)[:, None]
        n = fbm(w, h, 8, 2, rng)
        cover = smoothstep(0.42, 0.30, ys + (n - 0.5) * 0.25)
        rgb = mix(rgb, moss[None, None, :], cover[..., None])
    return to_rgba(rgb, a)


def gen_props(out, rng):
    save(capsule_sprite(256, 56, hexc("#7a5a44"), hexc("#4a3428"), rng, radius=22, moss=P["moss_light"]),
         out, "environments/primalba/ledge.png")

    # Fungo: cappello e gambo separati (il cappello si schiaccia al rimbalzo)
    cw, ch = 180, 96
    m = Image.new("L", (cw * 2, ch * 2), 0)
    d = ImageDraw.Draw(m)
    d.pieslice([4, 8, cw * 2 - 4, ch * 4 - 30], 180, 360, fill=255)
    d.ellipse([20, ch * 2 - 46, cw * 2 - 20, ch * 2 - 4], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(1.5)).resize((cw, ch), Image.LANCZOS)
    a = np.asarray(m, dtype=np.float32) / 255.0
    rgb = painterly_fill(ch, cw, hexc("#f08f6a"), hexc("#b5503f"), rng, brush_amt=0.12)
    img = to_rgba(rgb, a)
    d = ImageDraw.Draw(img)
    for sx, sy, r in [(50, 32, 9), (92, 20, 11), (132, 36, 8), (72, 56, 6), (116, 60, 7)]:
        d.ellipse([sx - r, sy - r * 0.8, sx + r, sy + r * 0.8], fill=(250, 232, 210, 235))
    img = img.filter(ImageFilter.GaussianBlur(0.4))
    save(img, out, "environments/primalba/mushroom_cap.png")
    save(capsule_sprite(46, 120, hexc("#f4e6cf"), hexc("#cdb59a"), rng, radius=18),
         out, "environments/primalba/mushroom_stem.png")

    # Rampicante (ripetibile in verticale)
    vw, vh = 56, 128
    img = Image.new("RGBA", (vw * 2, vh * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for off in (-vh * 2, 0, vh * 2):
        pts = [(vw + math.sin((y / (vh * 2)) * TAU) * 10, y + off) for y in range(0, vh * 2 + 1, 4)]
        d.line(pts, fill=(64, 92, 58, 255), width=7)
        for i in range(6):
            y = i * vh * 2 / 6 + off + 10
            x = vw + math.sin((y - off) / (vh * 2) * TAU) * 10
            side = 1 if i % 2 else -1
            d.ellipse([x + side * 6 - 13, y - 8, x + side * 6 + 13, y + 8], fill=(104, 146, 84, 255))
    img = img.filter(ImageFilter.GaussianBlur(1.0)).resize((vw, vh), Image.LANCZOS)
    save(img, out, "environments/primalba/vine.png")

    # Pietra-segnalibro (checkpoint) con nastro inciso
    sw, sh = 84, 120
    st = capsule_sprite(sw, sh, hexc("#a29cae"), hexc("#625d72"), rng, radius=30, moss=P["moss"])
    d = ImageDraw.Draw(st)
    d.polygon([(34, 26), (50, 26), (50, 78), (42, 70), (34, 78)], fill=(226, 103, 79, 200))
    save(st.filter(ImageFilter.GaussianBlur(0.4)), out, "environments/primalba/bookmark_stone.png")

    # Albero solitario del belvedere
    tw, th = 340, 440
    def draw_tree(d, s, ox):
        d.polygon([(ox + 150 * s, th * s), (ox + 190 * s, th * s), (ox + 182 * s, 200 * s), (ox + 160 * s, 200 * s)], fill=255)
        d.line([(ox + 172 * s, 260 * s), (ox + 236 * s, 190 * s)], fill=255, width=12 * s)
        d.line([(ox + 168 * s, 280 * s), (ox + 108 * s, 214 * s)], fill=255, width=10 * s)
        for _ in range(26):
            a = rng.random() * TAU
            rr = 30 + rng.random() * 40
            bx = 170 + math.cos(a) * 110 * rng.random()
            by = 150 + math.sin(a) * 80 * rng.random()
            d.ellipse([ox + (bx - rr) * s, (by - rr) * s, ox + (bx + rr) * s, (by + rr) * s], fill=255)
    mask = soft_mask_from_draw(tw, th, draw_tree, blur=1.2, rng=rng, edge_noise=0.1, wrap=False)
    rgb = painterly_fill(th, tw, hexc("#5f8a5e"), hexc("#2f4a3c"), rng, brush_amt=0.15)
    xs = np.linspace(0, 1, tw)[None, :]
    rgb = mix(rgb, hexc("#ffc89a")[None, None, :], (smoothstep(0.55, 1.0, xs) * 0.25)[..., None])
    save(to_rgba(rgb, mask), out, "environments/primalba/lone_tree.png")

    # Ciuffo d'erba mosso dal vento
    tw2, th2 = 96, 72
    img = Image.new("L", (tw2 * 2, th2 * 2), 0)
    d = ImageDraw.Draw(img)
    for _ in range(14):
        x = 40 + rng.random() * 110
        d.polygon([(x - 6, th2 * 2), (x + 6, th2 * 2), (x + (rng.random() - 0.5) * 70, 10 + rng.random() * 60)], fill=255)
    img = img.filter(ImageFilter.GaussianBlur(1.6)).resize((tw2, th2), Image.LANCZOS)
    a = np.asarray(img, dtype=np.float32) / 255.0
    rgb = painterly_fill(th2, tw2, hexc("#9bbb72"), hexc("#3f6648"), rng)
    save(to_rgba(rgb, a), out, "environments/primalba/tuft.png")


# --------------------------------------------------------------- effetti ---

def gen_fx(out, rng):
    s = 256
    ys, xs = np.mgrid[0:s, 0:s] / (s - 1) * 2 - 1
    r = np.sqrt(xs ** 2 + ys ** 2)
    a = np.clip(1 - r, 0, 1) ** 2.2
    save(to_rgba(np.ones((s, s, 3)), a), out, "fx/glow.png")
    s2 = 32
    ys, xs = np.mgrid[0:s2, 0:s2] / (s2 - 1) * 2 - 1
    a = np.clip(1 - np.sqrt(xs ** 2 + ys ** 2), 0, 1) ** 1.6
    save(to_rgba(np.ones((s2, s2, 3)), a), out, "fx/mote.png")

    # Goccia di pioggia: un filo sfumato
    w, h = 6, 48
    ys = np.linspace(0, 1, h)[:, None]
    xs = np.abs(np.linspace(-1, 1, w))[None, :]
    a = (1 - xs) ** 2 * smoothstep(0.0, 0.4, ys) * (1 - smoothstep(0.8, 1.0, ys))
    save(to_rgba(np.ones((h, w, 3)) * hexc("#dfe8ff"), a * 0.8), out, "fx/raindrop.png")

    # Foglia (per vento e petali)
    img = Image.new("L", (64, 40), 0)
    d = ImageDraw.Draw(img)
    d.ellipse([4, 8, 60, 32], fill=255)
    img = img.filter(ImageFilter.GaussianBlur(1.2)).resize((32, 20), Image.LANCZOS)
    a = np.asarray(img, dtype=np.float32) / 255.0
    save(to_rgba(np.ones((20, 32, 3)), a), out, "fx/leaf.png")

    # Nuvole dipinte (ripetibili), tinte dal cielo in tempo reale: grappoli di sbuffi
    # ellittici sfumati, schiacciati in orizzontale.
    cw, ch = 2048, 420
    m = Image.new("L", (cw * 3, ch), 0)
    d = ImageDraw.Draw(m)
    clouds = [(rng.random() * cw, 50 + rng.random() * 220, 0.3 + rng.random() * 0.55) for _ in range(20)]
    for off in (0, cw, 2 * cw):
        for cx, cy, sz in clouds:
            for _ in range(6):
                ex = cx + off + (rng.random() - 0.5) * 260 * sz
                ey = cy + (rng.random() - 0.5) * 30 * sz
                rx = (50 + rng.random() * 70) * sz
                ry = rx * (0.35 + rng.random() * 0.15)
                d.ellipse([ex - rx, ey - ry, ex + rx, ey + ry], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(10))
    a = (np.asarray(m, dtype=np.float32) / 255.0)[:, cw:2 * cw]
    a = smoothstep(0.1, 0.9, a)
    # Pancia delle nuvole più scura: la luce arriva dall'alto.
    under = np.clip(a - np.roll(a, -10, axis=0), 0, 1)
    shade = 0.92 - 0.25 * under + 0.06 * (brush(cw, ch, rng, 60, 10) - 0.5)
    rgb = np.ones((ch, cw, 3)) * shade[..., None]
    save(to_rgba(rgb, a * 0.7), out, "fx/clouds.png")

    # Banco di nebbia (ripetibile in orizzontale)
    fw, fh = 1024, 256
    n = fbm(fw, fh, 4, 4, rng, aspect=0.4)
    n = np.asarray(Image.fromarray((n * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14)), dtype=np.float32) / 255.0
    ys = np.linspace(0, 1, fh)[:, None]
    a = smoothstep(0.35, 0.7, n) * np.sin(np.pi * ys) ** 1.5
    save(to_rgba(np.ones((fh, fw, 3)), a * 0.9), out, "fx/fog.png")

    # Arcobaleno
    rw, rh = 1024, 520
    yy, xx = np.mgrid[0:rh, 0:rw]
    r = np.sqrt((xx - rw / 2) ** 2 + (yy - rh) ** 2) / (rw / 2)
    bands = [hexc("#ff6b6b"), hexc("#ffb36b"), hexc("#ffe58a"), hexc("#8fe39a"), hexc("#7ec8ff"), hexc("#b38cff")]
    rgb = np.zeros((rh, rw, 3))
    a = np.zeros((rh, rw))
    for i, c in enumerate(bands):
        lo = 0.82 + i * 0.025
        m = smoothstep(lo - 0.012, lo, r) * (1 - smoothstep(lo + 0.025, lo + 0.037, r))
        rgb += m[..., None] * c
        a = np.maximum(a, m)
    fade = smoothstep(0.0, 0.5, 1 - yy / rh)
    save(to_rgba(rgb / np.maximum(a[..., None], 1e-3), a * fade * 0.8), out, "fx/rainbow.png")


def gen_lantern(out, rng):
    w, h = 60, 180
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([27, 40, 33, 180], fill=(70, 50, 44, 255))
    d.line([(30, 44), (46, 44), (46, 54)], fill=(70, 50, 44, 255), width=4)
    d.polygon([(36, 54), (56, 54), (52, 84), (40, 84)], fill=(90, 66, 52, 255))
    d.rectangle([40, 58, 52, 80], fill=(255, 220, 150, 255))
    d.polygon([(34, 54), (58, 54), (46, 44)], fill=(70, 50, 44, 255))
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    save(img, out, "environments/primalba/lantern_post.png")


# ------------------------------------------------------------- personaggio -

def gen_hero(out, rng):
    """Parti del protagonista a doppia risoluzione (il rig le scala a 0.5).
    Perni: in alto al centro per gli arti, centro per testa e torso."""
    SS = 3  # sovracampionamento della maschera

    def sprite(rel, w, h, draw_fn, top, bottom, brush_amt=0.10, shade=None):
        m = Image.new("L", (w * SS, h * SS), 0)
        d = ImageDraw.Draw(m)
        draw_fn(d, SS)
        m = m.filter(ImageFilter.GaussianBlur(SS * 0.6)).resize((w, h), Image.LANCZOS)
        a = np.asarray(m, dtype=np.float32) / 255.0
        rgb = painterly_fill(h, w, top, bottom, rng, brush_amt=brush_amt)
        if shade is not None:
            rgb = shade(rgb, w, h)
        img = to_rgba(rgb, a)
        save(img, out, f"characters/hero/{rel}.png")
        return img

    def poly(d, s, pts):
        d.polygon([(x * s, y * s) for x, y in pts], fill=255)

    def ell(d, s, x0, y0, x1, y1):
        d.ellipse([x0 * s, y0 * s, x1 * s, y1 * s], fill=255)

    def rrect(d, s, x0, y0, x1, y1, r):
        d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], radius=r * s, fill=255)

    def side_light(rgb, w, h):
        xs = np.linspace(0, 1, w)[None, :, None]
        return rgb * (0.9 + 0.2 * xs)

    skin_t, skin_b = hexc("#f6e4cc"), hexc("#e4c4a6")
    cloak_t, cloak_b = hexc("#6a9d93"), hexc("#3f6a68")
    hood_t, hood_b = hexc("#5a8b83"), hexc("#355a5a")
    trou_t, trou_b = hexc("#4d4057"), hexc("#342b3d")
    hair_t, hair_b = hexc("#7a4634"), hexc("#4a2a22")
    leather_t, leather_b = hexc("#8a5a3a"), hexc("#5a3826")

    sprite("head", 92, 96, lambda d, s: ell(d, s, 6, 8, 86, 92), skin_t, skin_b, 0.06, side_light)
    sprite("hair_back", 104, 100, lambda d, s: (ell(d, s, 2, 0, 100, 80),
           poly(d, s, [(4, 50), (22, 98), (40, 70), (60, 96), (78, 66), (98, 86), (100, 40)])), hair_t, hair_b, 0.14)
    sprite("fringe", 84, 46, lambda d, s: (ell(d, s, 0, 0, 84, 40),
           poly(d, s, [(30, 20), (52, 46), (58, 22), (74, 42), (82, 18)])), hair_t * 1.08, hair_b, 0.14)

    def torso(d, s):
        poly(d, s, [(18, 6), (70, 6), (84, 92), (60, 102), (28, 102), (4, 92)])
        rrect(d, s, 14, 0, 74, 18, 9)
    def torso_shade(rgb, w, h):
        ys = np.linspace(0, 1, h)[:, None, None]
        belt = ((ys > 0.62) & (ys < 0.72)).astype(np.float32)
        rgb = mix(rgb, leather_b[None, None, :] * 1.1, belt * 0.95)
        hem = smoothstep(0.88, 0.98, ys)
        rgb = mix(rgb, cloak_b[None, None, :] * 0.75, hem * 0.6)
        return side_light(rgb, w, h)
    img = sprite("torso", 88, 104, torso, cloak_t, cloak_b, 0.12, torso_shade)
    dd = ImageDraw.Draw(img)
    dd.rounded_rectangle([52, 64, 64, 74], radius=2, outline=(240, 205, 140, 255), width=2)
    save(img, out, "characters/hero/torso.png")

    sprite("hood", 84, 46, lambda d, s: (ell(d, s, 0, 6, 84, 46), poly(d, s, [(8, 20), (42, 0), (76, 20)])), hood_t, hood_b, 0.12)
    sprite("upper_arm", 28, 48, lambda d, s: rrect(d, s, 2, 0, 26, 46, 11), cloak_t, cloak_b, 0.1, side_light)

    def forearm(d, s):
        rrect(d, s, 3, 0, 23, 34, 9)
    def forearm_shade(rgb, w, h):
        ys = np.linspace(0, 1, h)[:, None, None]
        cuff = smoothstep(0.5, 0.56, ys) * (1 - smoothstep(0.62, 0.66, ys))
        return side_light(mix(rgb, cloak_b[None, None, :] * 0.8, cuff), w, h)
    img = sprite("forearm", 26, 48, forearm, cloak_t, cloak_b, 0.1, forearm_shade)
    hand = Image.new("L", (26 * SS, 48 * SS), 0)
    ImageDraw.Draw(hand).ellipse([3 * SS, 28 * SS, 23 * SS, 47 * SS], fill=255)
    hand = hand.filter(ImageFilter.GaussianBlur(SS * 0.6)).resize((26, 48), Image.LANCZOS)
    ha = np.asarray(hand, dtype=np.float32) / 255.0
    hand_img = to_rgba(painterly_fill(48, 26, skin_t, skin_b, rng, brush_amt=0.05), ha)
    save(Image.alpha_composite(hand_img, img), out, "characters/hero/forearm.png")

    sprite("thigh", 30, 48, lambda d, s: rrect(d, s, 2, 0, 28, 46, 12), trou_t, trou_b, 0.1, side_light)

    def shin(d, s):
        rrect(d, s, 4, 0, 26, 40, 10)
        poly(d, s, [(2, 32), (28, 32), (40, 46), (40, 54), (2, 54)])
    def shin_shade(rgb, w, h):
        ys = np.linspace(0, 1, h)[:, None, None]
        boot = smoothstep(0.52, 0.58, ys)
        rgb = mix(rgb, leather_t[None, None, :] * 0.85, boot)
        sole = smoothstep(0.9, 0.95, ys)
        return mix(rgb, hexc("#2e2420")[None, None, :], sole * 0.9)
    sprite("shin", 42, 56, shin, trou_t, trou_b, 0.1, shin_shade)

    def satchel(d, s):
        rrect(d, s, 2, 6, 34, 32, 7)
    img = sprite("satchel", 36, 34, satchel, leather_t, leather_b, 0.15)
    dd = ImageDraw.Draw(img)
    dd.pieslice([2, -6, 34, 22], 0, 180, fill=(110, 70, 46, 255))
    dd.ellipse([16, 14, 21, 19], fill=(240, 205, 140, 255))
    save(img, out, "characters/hero/satchel.png")


def gen_cast(out, rng):
    """Lumo, il Gufo Grisaglia, Nonna Ghianda, Bruno il riccio e i loro ritratti."""
    SS = 3

    def part(rel, w, h, draw_fn, top, bottom, brush_amt=0.12, post=None):
        m = Image.new("L", (w * SS, h * SS), 0)
        draw_fn(ImageDraw.Draw(m), SS)
        m = m.filter(ImageFilter.GaussianBlur(SS * 0.6)).resize((w, h), Image.LANCZOS)
        a = np.asarray(m, dtype=np.float32) / 255.0
        rgb = painterly_fill(h, w, top, bottom, rng, brush_amt=brush_amt)
        img = to_rgba(rgb, a)
        if post:
            img = post(img)
        save(img, out, rel)
        return img

    def P(d, s, pts):
        d.polygon([(x * s, y * s) for x, y in pts], fill=255)

    def E(d, s, x0, y0, x1, y1):
        d.ellipse([x0 * s, y0 * s, x1 * s, y1 * s], fill=255)

    fox_t, fox_b = hexc("#ee8a4a"), hexc("#c45a2c")
    cream = (250, 238, 222, 255)

    # --- Lumo (parti a doppia risoluzione) ---
    def body_post(img):
        d = ImageDraw.Draw(img)
        d.ellipse([30, 34, 92, 62], fill=cream)  # pancia chiara
        return img.filter(ImageFilter.GaussianBlur(0.5))
    part("characters/lumo/body.png", 120, 70, lambda d, s: E(d, s, 4, 6, 116, 66), fox_t, fox_b, 0.12, body_post)

    def head_draw(d, s):
        E(d, s, 10, 22, 74, 78)
        P(d, s, [(60, 40), (104, 58), (98, 66), (60, 72)])      # muso
        P(d, s, [(18, 34), (22, 0), (42, 26)])                    # orecchio dietro
        P(d, s, [(36, 28), (48, 0), (62, 28)])                    # orecchio davanti
    def head_post(img):
        d = ImageDraw.Draw(img)
        d.polygon([(52, 56), (100, 60), (96, 66), (58, 74), (40, 70)], fill=cream)
        d.ellipse([96, 55, 106, 63], fill=(52, 36, 34, 255))     # naso
        d.polygon([(41, 24), (48, 8), (55, 24)], fill=(70, 40, 40, 255))
        return img.filter(ImageFilter.GaussianBlur(0.5))
    part("characters/lumo/head.png", 110, 84, head_draw, fox_t, fox_b, 0.1, head_post)
    part("characters/lumo/leg.png", 16, 40, lambda d, s: d.rounded_rectangle([2 * s, 0, 14 * s, 39 * s], radius=6 * s, fill=255),
         hexc("#c46a3a"), hexc("#4a2a24"), 0.08)

    def tail_draw(d, s):
        P(d, s, [(0, 26), (30, 8), (80, 4), (124, 14), (140, 30), (120, 44), (70, 46), (24, 40)])
        E(d, s, 96, 6, 146, 46)
    def tail_post(img):
        d = ImageDraw.Draw(img)
        d.ellipse([118, 12, 146, 42], fill=cream)
        return img.filter(ImageFilter.GaussianBlur(0.8))
    part("characters/lumo/tail.png", 150, 52, tail_draw, fox_t * 1.05, fox_b, 0.16, tail_post)

    # --- Gufo Grisaglia (dipinto a colori: il gioco lo sbiadisce e poi lo ricolora) ---
    def owl_draw(d, s):
        E(d, s, 20, 40, 180, 230)
        P(d, s, [(40, 60), (34, 10), (76, 46)])
        P(d, s, [(160, 60), (166, 10), (124, 46)])
    def owl_post(img):
        d = ImageDraw.Draw(img)
        d.ellipse([46, 120, 154, 228], fill=(236, 214, 178, 255))
        for i in range(5):
            for j in range(3):
                x = 70 + j * 24 + (i % 2) * 12
                y = 140 + i * 16
                d.arc([x, y, x + 16, y + 12], 20, 160, fill=(170, 130, 96, 255), width=3)
        for cx in (72, 128):
            d.ellipse([cx - 30, 58, cx + 30, 118], fill=(246, 232, 206, 255))
            d.ellipse([cx - 13, 75, cx + 13, 101], fill=(242, 176, 60, 255))
            d.ellipse([cx - 6, 82, cx + 6, 94], fill=(40, 28, 30, 255))
        d.polygon([(92, 106), (108, 106), (100, 128)], fill=(214, 150, 70, 255))
        return img.filter(ImageFilter.GaussianBlur(0.6))
    part("characters/owl/body.png", 200, 240, owl_draw, hexc("#9c7350"), hexc("#5e4232"), 0.16, owl_post)
    part("characters/owl/wing.png", 150, 200, lambda d, s: P(d, s, [(20, 4), (140, 60), (130, 190), (70, 170), (10, 120)]),
         hexc("#8e6a4c"), hexc("#4a3428"), 0.2)

    # --- Nonna Ghianda: tonda, scialle, cappello a cupola di ghianda ---
    def nonna_draw(d, s):
        E(d, s, 14, 70, 126, 200)
        E(d, s, 40, 36, 100, 96)
        E(d, s, 30, 20, 110, 62)
        P(d, s, [(66, 22), (70, 6), (76, 22)])
    def nonna_post(img):
        d = ImageDraw.Draw(img)
        d.ellipse([30, 20, 110, 62], fill=(150, 104, 62, 255))
        for i in range(8):
            d.arc([32 + i * 9, 26, 46 + i * 9, 40], 0, 180, fill=(120, 80, 46, 255), width=2)
        d.ellipse([44, 52, 96, 98], fill=(246, 226, 206, 255))
        d.polygon([(16, 110), (124, 110), (112, 150), (28, 150)], fill=(176, 96, 112, 255))
        for i in range(6):
            d.line([(24 + i * 18, 150), (28 + i * 18, 160)], fill=(176, 96, 112, 255), width=3)
        return img.filter(ImageFilter.GaussianBlur(0.6))
    part("characters/nonna/body.png", 140, 204, nonna_draw, hexc("#7b8a6a"), hexc("#4c5a46"), 0.12, nonna_post)

    # --- Bruno il riccio postino: aculei, borsa e berretto ---
    def bruno_draw(d, s):
        E(d, s, 10, 40, 130, 150)
        for i in range(14):
            a = math.pi * (0.95 + i / 13 * 1.1)
            cx, cy = 66 + math.cos(a) * 52, 92 + math.sin(a) * 52
            d.polygon([((cx - 8) * s, (cy) * s), ((cx + 8) * s, cy * s), ((66 + math.cos(a) * 78) * s, (92 + math.sin(a) * 72) * s)], fill=255)
        P(d, s, [(100, 76), (150, 96), (102, 116)])
    def bruno_post(img):
        d = ImageDraw.Draw(img)
        d.ellipse([84, 66, 136, 126], fill=(220, 190, 160, 255))
        d.polygon([(110, 82), (152, 96), (114, 112)], fill=(224, 196, 166, 255))
        d.ellipse([146, 91, 156, 101], fill=(50, 34, 34, 255))
        d.rectangle([40, 112, 84, 146], fill=(150, 96, 60, 255))
        d.line([(84, 70), (48, 114)], fill=(110, 70, 44, 255), width=5)
        d.polygon([(80, 60), (128, 58), (126, 70), (82, 72)], fill=(70, 90, 140, 255))
        d.rectangle([60, 120, 76, 132], fill=(250, 240, 220, 255))
        return img.filter(ImageFilter.GaussianBlur(0.6))
    part("characters/bruno/body.png", 160, 160, bruno_draw, hexc("#7a5a48"), hexc("#46342c"), 0.2, bruno_post)

    # --- Ritratti (cerchio 128): composizione dalle parti ---
    def portrait(rel, layers, bg):
        size = 256
        c = Image.new("RGBA", (size, size), bg)
        for path, pos, scale in layers:
            im = Image.open(os.path.join(out, path)).convert("RGBA")
            im = im.resize((int(im.size[0] * scale), int(im.size[1] * scale)), Image.LANCZOS)
            c.alpha_composite(im, pos)
        mask = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mask).ellipse([4, 4, size - 4, size - 4], fill=255)
        mask = mask.filter(ImageFilter.GaussianBlur(1.5))
        r = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        r.paste(c, (0, 0), mask)
        r = r.resize((128, 128), Image.LANCZOS)
        save(r, out, rel)
    portrait("ui/portraits/tilde.png", [("characters/hero/hair_back.png", (56, 40), 1.6), ("characters/hero/head.png", (60, 70), 1.6),
             ("characters/hero/fringe.png", (88, 52), 1.6)], (120, 160, 150, 255))
    portrait("ui/portraits/lumo.png", [("characters/lumo/head.png", (30, 60), 1.9)], (90, 70, 110, 255))
    portrait("ui/portraits/nonna.png", [("characters/nonna/body.png", (40, 20), 1.25)], (150, 120, 90, 255))
    portrait("ui/portraits/bruno.png", [("characters/bruno/body.png", (-60, 0), 1.6)], (110, 130, 160, 255))
    portrait("ui/portraits/gufo.png", [("characters/owl/body.png", (28, 10), 1.0)], (80, 70, 100, 255))

    # Lettera e braciere del guardiano
    img = Image.new("RGBA", (64, 44), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([4, 6, 60, 40], fill=(250, 240, 220, 255))
    d.line([(4, 6), (32, 26), (60, 6)], fill=(200, 170, 140, 255), width=3)
    d.ellipse([27, 20, 37, 30], fill=(190, 60, 60, 255))
    save(img.filter(ImageFilter.GaussianBlur(0.4)), out, "environments/primalba/letter.png")
    part("environments/primalba/brazier.png", 70, 110, lambda d, s: (P(d, s, [(6, 10), (64, 10), (52, 36), (18, 36)]),
         d.rectangle([28 * s, 34 * s, 42 * s, 104 * s], fill=255), E(d, s, 14, 96, 56, 110)), hexc("#9a95a8"), hexc("#55506a"), 0.14)


# ------------------------------------------------------------------ UI -----

def gen_ui(out):
    s = 160

    def button(rel, glyph):
        img = Image.new("RGBA", (s * 2, s * 2), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse([8, 8, s * 2 - 8, s * 2 - 8], fill=(255, 244, 228, 70), outline=(255, 244, 228, 170), width=5)
        c = s
        g = [(c + x * 2, c + y * 2) for x, y in glyph]
        d.polygon(g, fill=(255, 248, 238, 220))
        img = img.filter(ImageFilter.GaussianBlur(0.8)).resize((s, s), Image.LANCZOS)
        save(img, out, f"ui/{rel}.png")

    button("touch_left", [(-26, 0), (14, -26), (14, 26)])
    button("touch_right", [(26, 0), (-14, -26), (-14, 26)])
    button("touch_up", [(0, -26), (-26, 14), (26, 14)])
    button("touch_jump", [(0, -30), (-30, 4), (-12, 4), (-12, 28), (12, 28), (12, 4), (30, 4)])
    # Interagisci (fumetto) e chiama Lumo (zampa)
    for rel, kind in (("touch_interact", "bubble"), ("touch_paw", "paw"), ("touch_song", "note")):
        img = Image.new("RGBA", (s * 2, s * 2), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse([8, 8, s * 2 - 8, s * 2 - 8], fill=(255, 244, 228, 70), outline=(255, 244, 228, 170), width=5)
        ink = (255, 248, 238, 220)
        if kind == "note":
            d.ellipse([s - 50, s + 10, s - 6, s + 46], fill=ink)
            d.rectangle([s - 16, s - 50, s - 4, s + 30], fill=ink)
            d.polygon([(s - 16, s - 50), (s + 40, s - 30), (s + 40, s - 14), (s - 4, s - 30)], fill=ink)
        elif kind == "bubble":
            d.rounded_rectangle([s - 60, s - 46, s + 60, s + 30], radius=26, fill=ink)
            d.polygon([(s - 30, s + 24), (s - 44, s + 56), (s - 4, s + 26)], fill=ink)
        else:
            d.ellipse([s - 34, s - 4, s + 34, s + 50], fill=ink)
            for dx, dy in ((-46, -22), (-18, -50), (18, -50), (46, -22)):
                d.ellipse([s + dx - 15, s + dy - 18, s + dx + 15, s + dy + 18], fill=ink)
        img = img.filter(ImageFilter.GaussianBlur(0.8)).resize((s, s), Image.LANCZOS)
        save(img, out, f"ui/{rel}.png")
    img = Image.new("RGBA", (s * 2, s * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([8, 8, s * 2 - 8, s * 2 - 8], fill=(255, 244, 228, 60), outline=(255, 244, 228, 160), width=5)
    d.rounded_rectangle([s - 34, s - 44, s - 10, s + 44], radius=6, fill=(255, 248, 238, 220))
    d.rounded_rectangle([s + 10, s - 44, s + 34, s + 44], radius=6, fill=(255, 248, 238, 220))
    save(img.filter(ImageFilter.GaussianBlur(0.8)).resize((s // 2, s // 2), Image.LANCZOS), out, "ui/touch_pause.png")


# ---------------------------------------------------------------- main -----

def gen_layers(out, rng):
    ridge_layer(out, rng, "environments/primalba/mountains.png", 420, 150,
                [(2, 50), (3, 36), (7, 14), (13, 6)], mix(P["mount"], P["haze"], 0.15), P["mount"] * 0.9, 0.45)
    ridge_layer(out, rng, "environments/primalba/hills.png", 380, 120,
                [(1, 30), (3, 22), (5, 10)], P["hill"], P["hill"] * 0.85, 0.35, rim_amt=0.35)
    ridge_layer(out, rng, "environments/primalba/forest_far.png", 400, 210,
                [(2, 18), (5, 8)], P["far_forest"], P["far_forest"] * 0.8, 0.28, rim_amt=0.3,
                trees=tree_drawer(rng, 70, 70, False))
    ridge_layer(out, rng, "environments/primalba/forest_near.png", 560, 400,
                [(1, 14), (4, 9)], P["near_forest"] * 1.12, P["near_forest"] * 0.75, 0.14, rim_amt=0.5, edge=0.06,
                trees=tree_drawer(rng, 30, 135, True, jitter=0.3))


def gen_area(out, name, palette, seed, extra):
    """Un set completo di livelli e oggetti per un'altra area, con la sua palette."""
    global AREA
    saved = dict(P)
    P.update({k: hexc(v) for k, v in palette.items()})
    AREA = name
    rng = np.random.default_rng(seed)
    gen_islands(out, rng)
    gen_layers(out, rng)
    gen_foreground(out, rng)
    gen_ground_tiles(out, rng)
    gen_props(out, rng)
    gen_lantern(out, rng)
    extra(out, rng)
    AREA = "primalba"
    P.clear()
    P.update(saved)


def gen_fungaia_extra(out, rng):
    for i, (cap, cap_b) in enumerate([("#e07a5f", "#a8483a"), ("#5f9f9a", "#3a6a6a"), ("#e0b25f", "#a8783a")]):
        w, h = 300, 360
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        stem = capsule_sprite(170, 230, hexc("#f4e6cf"), hexc("#cdb59a"), rng, radius=50)
        img.alpha_composite(stem, (65, 128))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle([125, 250, 175, 358], radius=24, fill=(92, 60, 44, 255))
        d.ellipse([160, 300, 168, 308], fill=(230, 190, 110, 255))
        d.ellipse([90, 190, 130, 230], fill=(255, 214, 140, 255), outline=(120, 84, 60, 255), width=5)
        d.ellipse([175, 170, 210, 205], fill=(255, 214, 140, 255), outline=(120, 84, 60, 255), width=5)
        m = Image.new("L", (w * 2, 300), 0)
        ImageDraw.Draw(m).pieslice([0, 20, w * 2, 520], 180, 360, fill=255)
        m = m.filter(ImageFilter.GaussianBlur(2)).resize((w, 150), Image.LANCZOS)
        a = np.asarray(m, dtype=np.float32) / 255.0
        capimg = to_rgba(painterly_fill(150, w, hexc(cap), hexc(cap_b), rng, brush_amt=0.14), a)
        cd = ImageDraw.Draw(capimg)
        for sx, sy, r in [(70, 70, 16), (150, 40, 20), (230, 75, 14), (110, 110, 10), (200, 115, 11)]:
            cd.ellipse([sx - r, sy - r * 0.8, sx + r, sy + r * 0.8], fill=(250, 236, 214, 235))
        img.alpha_composite(capimg, (0, 0))
        save(img.filter(ImageFilter.GaussianBlur(0.5)), out, "environments/primalba/house_%d.png" % i)


def gen_lago_extra(out, rng):
    w, h = 160, 46
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.pieslice([4, 4, w - 4, h - 2], 20, 340, fill=(96, 150, 92, 255))
    d.ellipse([20, 10, w - 30, h - 12], outline=(130, 180, 110, 255), width=2)
    d.ellipse([60, 2, 84, 18], fill=(244, 170, 190, 255))
    save(img.filter(ImageFilter.GaussianBlur(0.6)), out, "environments/primalba/lily_pad.png")
    cw, ch = 150, 220

    def crystal(dd, s, ox):
        for cx, top, wd in [(75, 10, 34), (40, 70, 26), (110, 60, 28), (95, 110, 20), (55, 120, 22)]:
            dd.polygon([(ox + (cx - wd / 2) * s, ch * s), (ox + (cx - wd / 2) * s, (top + 30) * s), (ox + cx * s, top * s),
                        (ox + (cx + wd / 2) * s, (top + 30) * s), (ox + (cx + wd / 2) * s, ch * s)], fill=255)
    mask = soft_mask_from_draw(cw, ch, crystal, blur=0.6, wrap=False)
    xs = np.linspace(0, 1, cw)[None, :, None]
    rgb = painterly_fill(ch, cw, hexc("#e6fbff"), hexc("#7fb8d8"), rng, brush_amt=0.05)
    rgb = rgb * (0.85 + 0.3 * np.abs(np.sin(xs * 18.0)))
    save(to_rgba(np.clip(rgb, 0, 1), mask * 0.88), out, "environments/primalba/crystal.png")


def gen_cast2(out, rng):
    """Madama Pagina, Ondina, la Carpa Luna, Tartufo e i loro ritratti."""
    def figure(rel, w, h, draw, post, top, bottom):
        SS = 3
        m = Image.new("L", (w * SS, h * SS), 0)
        draw(ImageDraw.Draw(m), SS)
        m = m.filter(ImageFilter.GaussianBlur(SS * 0.6)).resize((w, h), Image.LANCZOS)
        a = np.asarray(m, dtype=np.float32) / 255.0
        img = to_rgba(painterly_fill(h, w, hexc(top), hexc(bottom), rng, brush_amt=0.12), a)
        post(ImageDraw.Draw(img))
        img = img.filter(ImageFilter.GaussianBlur(0.5))
        save(img, out, rel)

    def E(d, s, *b):
        d.ellipse([v * s for v in b], fill=255)

    def Pg(d, s, pts):
        d.polygon([(x * s, y * s) for x, y in pts], fill=255)

    def madama(d, s):
        E(d, s, 20, 90, 120, 200)
        E(d, s, 38, 40, 102, 104)
        E(d, s, 22, 20, 58, 58)
        E(d, s, 82, 20, 118, 58)
    def madama_post(d):
        d.ellipse([28, 26, 52, 52], fill=(236, 170, 176, 255))
        d.ellipse([88, 26, 112, 52], fill=(236, 170, 176, 255))
        d.polygon([(20, 120), (120, 120), (110, 170), (30, 170)], fill=(120, 70, 110, 255))
        d.ellipse([52, 66, 66, 78], outline=(60, 40, 40, 255), width=3)
        d.ellipse([74, 66, 88, 78], outline=(60, 40, 40, 255), width=3)
        d.line([(66, 72), (74, 72)], fill=(60, 40, 40, 255), width=2)
        d.ellipse([66, 86, 74, 94], fill=(90, 50, 60, 255))
        d.rectangle([84, 140, 120, 176], fill=(150, 60, 60, 255))
    figure("characters/madama/body.png", 140, 204, madama, madama_post, "#c4bcc8", "#8f8494")

    def ondina(d, s):
        E(d, s, 30, 120, 130, 220)
        Pg(d, s, [(90, 130), (100, 60), (112, 60), (110, 140)])
        E(d, s, 92, 30, 132, 70)
        Pg(d, s, [(126, 46), (190, 54), (126, 58)])
        Pg(d, s, [(60, 220), (66, 300), (72, 300), (74, 220)])
        Pg(d, s, [(90, 220), (96, 300), (102, 300), (104, 220)])
    def ondina_post(d):
        d.polygon([(30, 150), (10, 210), (60, 200)], fill=(120, 140, 170, 255))
        d.line([(100, 36), (80, 20), (70, 24)], fill=(60, 70, 90, 255), width=4)
        d.ellipse([112, 42, 118, 48], fill=(40, 30, 30, 255))
        d.polygon([(126, 50), (190, 54), (126, 56)], fill=(214, 170, 80, 255))
    figure("characters/ondina/body.png", 200, 304, ondina, ondina_post, "#d6dde8", "#8e9cb6")

    def carp(d, s):
        E(d, s, 60, 40, 520, 230)
        Pg(d, s, [(480, 135), (600, 40), (590, 135), (600, 230)])
        Pg(d, s, [(260, 60), (330, 0), (360, 70)])
        Pg(d, s, [(220, 200), (260, 260), (300, 205)])
    def carp_post(d):
        for cx, cy, r in [(230, 110, 40), (340, 150, 32), (400, 90, 26)]:
            d.ellipse([cx - r, cy - r * 0.7, cx + r, cy + r * 0.7], fill=(240, 170, 90, 255))
        d.ellipse([150, 70, 200, 120], fill=(246, 242, 220, 255))
        d.ellipse([110, 110, 130, 130], fill=(30, 30, 40, 255))
        d.arc([60, 120, 110, 170], 300, 60, fill=(120, 110, 120, 255), width=3)
        d.line([(80, 160), (40, 200)], fill=(230, 220, 200, 255), width=4)
        d.line([(84, 150), (30, 170)], fill=(230, 220, 200, 255), width=4)
    figure("characters/carpa/body.png", 620, 270, carp, carp_post, "#fbf6ee", "#d8d0c6")

    def tartufo(d, s):
        E(d, s, 14, 60, 146, 200)
        E(d, s, 40, 20, 120, 96)
    def tartufo_post(d):
        d.polygon([(64, 24), (80, 96), (96, 24)], fill=(246, 240, 230, 255))
        d.ellipse([74, 84, 86, 96], fill=(40, 30, 30, 255))
        d.rectangle([40, 110, 120, 200], fill=(240, 236, 226, 255))
        d.ellipse([30, 0, 130, 40], fill=(250, 248, 244, 255))
    figure("characters/tartufo/body.png", 160, 204, tartufo, tartufo_post, "#5e5a62", "#3a3640")

    def portrait(rel, path, pos, scale, bg):
        size = 256
        c = Image.new("RGBA", (size, size), bg)
        im = Image.open(os.path.join(out, path)).convert("RGBA")
        im = im.resize((int(im.size[0] * scale), int(im.size[1] * scale)), Image.LANCZOS)
        c.alpha_composite(im, pos)
        mask = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mask).ellipse([4, 4, size - 4, size - 4], fill=255)
        r = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        r.paste(c, (0, 0), mask.filter(ImageFilter.GaussianBlur(1.5)))
        save(r.resize((128, 128), Image.LANCZOS), out, rel)
    portrait("ui/portraits/madama.png", "characters/madama/body.png", (-10, 10), 2.0, (150, 120, 150, 255))
    portrait("ui/portraits/ondina.png", "characters/ondina/body.png", (-150, 20), 2.4, (110, 140, 170, 255))
    portrait("ui/portraits/carpa.png", "characters/carpa/body.png", (-60, 40), 0.9, (60, 80, 120, 255))
    portrait("ui/portraits/tartufo.png", "characters/tartufo/body.png", (-10, 10), 1.6, (160, 130, 100, 255))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(os.path.dirname(__file__), "..", "assets", "art"))
    ap.add_argument("--seed", type=int, default=7)
    args = ap.parse_args()
    out = os.path.abspath(args.out)
    rng = np.random.default_rng(args.seed)
    random.seed(args.seed)
    print("Genero i placeholder in", out)

    gen_sky(out, rng)
    meta = gen_islands(out, rng)
    gen_layers(out, rng)
    gen_foreground(out, rng)
    gen_ground_tiles(out, rng)
    gen_props(out, rng)
    gen_fx(out, rng)
    gen_lantern(out, rng)
    gen_hero(out, rng)
    gen_cast(out, rng)
    gen_ui(out)
    gen_cast2(out, np.random.default_rng(31))
    gen_area(out, "fungaia", {"island": "#c79aa8", "mount": "#b495a0", "hill": "#c2a07a", "far_forest": "#9a8656",
             "near_forest": "#6a6a3e", "moss": "#7a8f48", "moss_light": "#a8b86a", "dirt": "#6a4a36", "dirt_dark": "#43302a",
             "haze": "#f8d2b0", "fg": "#2a2418"}, 101, gen_fungaia_extra)
    gen_area(out, "lago", {"island": "#a6b0d4", "island_rock": "#7c86b0", "mount": "#8e9cc4", "hill": "#8fa6a8",
             "far_forest": "#5f8a86", "near_forest": "#3d6466", "moss": "#5f8f78", "moss_light": "#8fbfa0",
             "dirt": "#4e4a58", "dirt_dark": "#2e2c38", "stone": "#9aa6c0", "haze": "#cfe0f0", "fg": "#18242a"}, 202, gen_lago_extra)
    print("Finestra della sorpresa (coordinate nel livello islands):", meta["window"])


if __name__ == "__main__":
    main()
