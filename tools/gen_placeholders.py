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


def save(img, out, rel):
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

def gen_fx(out):
    s = 256
    ys, xs = np.mgrid[0:s, 0:s] / (s - 1) * 2 - 1
    r = np.sqrt(xs ** 2 + ys ** 2)
    a = np.clip(1 - r, 0, 1) ** 2.2
    save(to_rgba(np.ones((s, s, 3)), a), out, "fx/glow.png")
    s2 = 32
    ys, xs = np.mgrid[0:s2, 0:s2] / (s2 - 1) * 2 - 1
    a = np.clip(1 - np.sqrt(xs ** 2 + ys ** 2), 0, 1) ** 1.6
    save(to_rgba(np.ones((s2, s2, 3)), a), out, "fx/mote.png")


# ------------------------------------------------------------- personaggio -

def gen_hero(out, rng):
    def part(w, h, top, bottom, radius, rel, taper=0.0):
        m = Image.new("L", (w * 2, h * 2), 0)
        d = ImageDraw.Draw(m)
        if taper > 0:
            t = int(w * 2 * taper)
            d.polygon([(t, 2), (w * 2 - t, 2), (w * 2 - 2, h * 2 - 8), (2, h * 2 - 8)], fill=255)
            d.rounded_rectangle([2, h * 2 - 30, w * 2 - 2, h * 2 - 2], radius=12, fill=255)
            d.rounded_rectangle([t - 4, 2, w * 2 - t + 4, 40], radius=18, fill=255)
        else:
            d.rounded_rectangle([2, 2, w * 2 - 3, h * 2 - 3], radius=radius * 2, fill=255)
        m = m.filter(ImageFilter.GaussianBlur(1.2)).resize((w, h), Image.LANCZOS)
        a = np.asarray(m, dtype=np.float32) / 255.0
        rgb = painterly_fill(h, w, top, bottom, rng, brush_amt=0.10)
        save(to_rgba(rgb, a), out, f"characters/hero/{rel}.png")

    part(44, 46, P["cream"] * 1.02, hexc("#e3c9ad"), 22, "head")
    part(50, 58, P["cloak"], P["cloak_dark"], 10, "torso", taper=0.22)
    part(15, 36, P["cloak"], P["cloak_dark"], 7, "arm")
    part(16, 38, P["trousers"] * 1.1, P["trousers"] * 0.85, 7, "leg")
    # Ciuffo di capelli
    m = Image.new("L", (68, 52), 0)
    d = ImageDraw.Draw(m)
    d.pieslice([2, 6, 66, 90], 180, 360, fill=255)
    d.polygon([(6, 46), (0, 52), (20, 44)], fill=255)
    d.polygon([(40, 10), (54, 0), (50, 16)], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(1.2)).resize((34, 26), Image.LANCZOS)
    a = np.asarray(m, dtype=np.float32) / 255.0
    save(to_rgba(painterly_fill(26, 34, P["hair"] * 1.15, P["hair"] * 0.8, rng), a), out, "characters/hero/hair.png")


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
    img = Image.new("RGBA", (s * 2, s * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([8, 8, s * 2 - 8, s * 2 - 8], fill=(255, 244, 228, 60), outline=(255, 244, 228, 160), width=5)
    d.rounded_rectangle([s - 34, s - 44, s - 10, s + 44], radius=6, fill=(255, 248, 238, 220))
    d.rounded_rectangle([s + 10, s - 44, s + 34, s + 44], radius=6, fill=(255, 248, 238, 220))
    save(img.filter(ImageFilter.GaussianBlur(0.8)).resize((s // 2, s // 2), Image.LANCZOS), out, "ui/touch_pause.png")


# ---------------------------------------------------------------- main -----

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
    gen_foreground(out, rng)
    gen_ground_tiles(out, rng)
    gen_props(out, rng)
    gen_fx(out)
    gen_hero(out, rng)
    gen_ui(out)
    print("Finestra della sorpresa (coordinate nel livello islands):", meta["window"])


if __name__ == "__main__":
    main()
