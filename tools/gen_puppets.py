#!/usr/bin/env python3
"""Personaggi a parti ("marionette") per Inkhollow: abitanti del Borgo e Lumo.

Ogni parte è disegnata in coordinate del mondo (pixel di gioco) relative al
proprio perno, renderizzata a 2x con ombreggiatura a volume (la sagoma viene
"gonfiata" e illuminata da sinistra in alto), luce di contorno a destra, pennellata
e una linea d'inchiostro morbida. Il generatore scrive anche data/rigs/<id>.json
con perni, gerarchia e profilo d'animazione: Godot non deve indovinare nulla.

Uso:  python3 tools/gen_puppets.py
Ogni PNG è sostituibile con un disegno vero: basta rispettare perno e dimensioni.
"""
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter

sys.path.insert(0, os.path.dirname(__file__))
from gen_placeholders import fbm, brush, hexc  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..")
ART = os.path.join(ROOT, "assets", "art")
R = 2      # pixel di texture per pixel di mondo
SS = 3     # sovracampionamento del disegno
LIGHT = np.array([-0.55, -0.75, 0.62])
LIGHT /= np.linalg.norm(LIGHT)
RIM = np.array([0.85, -0.15, 0.25])
RIM /= np.linalg.norm(RIM)


def col(h):
    return tuple(int(v * 255) for v in hexc(h))


def dark(c, k):
    return tuple(int(v * k) for v in c[:3])


def light(c, k):
    return tuple(int(v + (255 - v) * k) for v in c[:3])


class Part:
    """Una parte disegnabile. bounds = (x0, y0, x1, y1) in pixel di mondo, perno in (0,0)."""

    def __init__(self, bounds, rng, puff=5.0, rim=(255, 226, 190), outline=0.42):
        self.x0, self.y0, self.x1, self.y1 = bounds
        self.w = int(math.ceil((self.x1 - self.x0) * R))
        self.h = int(math.ceil((self.y1 - self.y0) * R))
        self.rng = rng
        self.puff = puff
        self.rim_col = np.array(rim, dtype=np.float32) / 255.0
        self.outline = outline
        S = R * SS
        self.color = Image.new("RGB", (self.w * SS, self.h * SS), (128, 128, 128))
        self.alpha = Image.new("L", (self.w * SS, self.h * SS), 0)
        self.dc = ImageDraw.Draw(self.color)
        self.da = ImageDraw.Draw(self.alpha)
        self.ink_c = Image.new("RGB", (self.w * SS, self.h * SS), (40, 28, 30))
        self.ink_a = Image.new("L", (self.w * SS, self.h * SS), 0)
        self.dic = ImageDraw.Draw(self.ink_c)
        self.dia = ImageDraw.Draw(self.ink_a)
        self.S = S
        self._first = True

    def p(self, x, y):
        return ((x - self.x0) * self.S, (y - self.y0) * self.S)

    def _fill(self, fn_c, fn_a, c):
        if self._first:
            self.color.paste(c[:3], (0, 0, self.color.width, self.color.height))
            self._first = False
        fn_c(self.dc, c[:3])
        fn_a(self.da, 255)

    # -- forme della sagoma (entrano nel volume) --
    def ell(self, cx, cy, rx, ry, c, solid=True):
        box = [*self.p(cx - rx, cy - ry), *self.p(cx + rx, cy + ry)]
        if solid:
            self._fill(lambda d, k: d.ellipse(box, fill=k), lambda d, k: d.ellipse(box, fill=k), c)
        else:
            self.dc.ellipse(box, fill=c[:3])

    def poly(self, pts, c, solid=True):
        q = [self.p(x, y) for x, y in pts]
        if solid:
            self._fill(lambda d, k: d.polygon(q, fill=k), lambda d, k: d.polygon(q, fill=k), c)
        else:
            self.dc.polygon(q, fill=c[:3])

    def rrect(self, x0, y0, x1, y1, r, c, solid=True):
        box = [*self.p(x0, y0), *self.p(x1, y1)]
        rr = r * self.S
        if solid:
            self._fill(lambda d, k: d.rounded_rectangle(box, rr, fill=k), lambda d, k: d.rounded_rectangle(box, rr, fill=k), c)
        else:
            self.dc.rounded_rectangle(box, rr, fill=c[:3])

    def capsule(self, a, b, ra, rb, c, solid=True, steps=14):
        for i in range(steps + 1):
            t = i / steps
            x = a[0] + (b[0] - a[0]) * t
            y = a[1] + (b[1] - a[1]) * t
            r = ra + (rb - ra) * t
            self.ell(x, y, r, r, c, solid)

    def chain(self, pts, radii, c, solid=True):
        for i in range(len(pts) - 1):
            self.capsule(pts[i], pts[i + 1], radii[i], radii[i + 1], c, solid, 10)

    # -- colore interno (non cambia la sagoma) --
    def paint_ell(self, cx, cy, rx, ry, c):
        self.ell(cx, cy, rx, ry, c, solid=False)

    def paint_poly(self, pts, c):
        self.poly(pts, c, solid=False)

    def paint_rrect(self, x0, y0, x1, y1, r, c):
        self.rrect(x0, y0, x1, y1, r, c, solid=False)

    # -- inchiostro sopra l'ombreggiatura --
    def ink_line(self, pts, c, w=1.2):
        q = [self.p(x, y) for x, y in pts]
        self.dic.line(q, fill=c[:3], width=max(1, int(w * self.S)), joint="curve")
        self.dia.line(q, fill=255, width=max(1, int(w * self.S)), joint="curve")

    def ink_ell(self, cx, cy, rx, ry, c, w=None):
        box = [*self.p(cx - rx, cy - ry), *self.p(cx + rx, cy + ry)]
        if w is None:
            self.dic.ellipse(box, fill=c[:3])
            self.dia.ellipse(box, fill=255)
        else:
            self.dic.ellipse(box, outline=c[:3], width=max(1, int(w * self.S)))
            self.dia.ellipse(box, outline=255, width=max(1, int(w * self.S)))

    def ink_arc(self, cx, cy, rx, ry, a0, a1, c, w=1.0):
        box = [*self.p(cx - rx, cy - ry), *self.p(cx + rx, cy + ry)]
        self.dic.arc(box, a0, a1, fill=c[:3], width=max(1, int(w * self.S)))
        self.dia.arc(box, a0, a1, fill=255, width=max(1, int(w * self.S)))

    def ink_poly(self, pts, c):
        q = [self.p(x, y) for x, y in pts]
        self.dic.polygon(q, fill=c[:3])
        self.dia.polygon(q, fill=255)

    # -- render --
    def render(self):
        size = (self.w, self.h)
        a = np.asarray(self.alpha.resize(size, Image.LANCZOS), dtype=np.float32) / 255.0
        c = np.asarray(self.color.resize(size, Image.LANCZOS), dtype=np.float32) / 255.0
        # Volume: la sagoma sfocata fa da altezza; la normale viene dal suo gradiente.
        hgt = gaussian_filter(a, self.puff * R * 0.5)
        hgt = hgt / max(hgt.max(), 1e-4)
        gy, gx = np.gradient(hgt)
        k = 3.2 * self.puff
        n = np.dstack([-gx * k, -gy * k, np.ones_like(gx)])
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        diff = np.clip(n @ LIGHT, 0.0, 1.0)
        rim = np.clip(n @ RIM, 0.0, 1.0) ** 3 * (1.0 - hgt) ** 0.7
        occl = 0.78 + 0.22 * np.clip(hgt * 1.6, 0.0, 1.0)
        shade = (0.58 + 0.55 * diff) * occl
        b = brush(self.w, self.h, self.rng, strokes_x=max(8, self.w // 6), strokes_y=max(4, self.h // 10))
        nz = fbm(self.w, self.h, 4, 3, self.rng, wrap_y=True)
        tex = 1.0 + 0.07 * (b - 0.5) * 2.0 + 0.06 * (nz - 0.5)
        rgb = c * shade[..., None] * tex[..., None]
        rgb = rgb + self.rim_col[None, None, :] * rim[..., None] * 0.55
        # Linea d'inchiostro morbida: un bordo scuro appena fuori e dentro la sagoma.
        outline_a = np.clip(gaussian_filter(a, 0.9 * R) * 2.2, 0, 1)
        edge = np.clip(outline_a - a * 0.9, 0, 1) + np.clip((1.0 - gaussian_filter(a, 0.7 * R)) * a * 1.6, 0, 1) * 0.6
        edge = np.clip(edge, 0, 1) * self.outline
        ink_rgb = c * 0.32
        rgb = rgb * (1 - edge[..., None]) + ink_rgb * edge[..., None]
        alpha = np.clip(np.maximum(a, outline_a * 0.85), 0, 1)
        # Inchiostro dei dettagli.
        ia = np.asarray(self.ink_a.resize(size, Image.LANCZOS), dtype=np.float32) / 255.0
        ic = np.asarray(self.ink_c.resize(size, Image.LANCZOS), dtype=np.float32) / 255.0
        rgb = rgb * (1 - ia[..., None]) + ic * ia[..., None]
        alpha = np.maximum(alpha, ia)
        out = np.dstack([np.clip(rgb, 0, 1), alpha])
        return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


class Puppet:
    def __init__(self, cid, seed):
        self.id = cid
        self.rng = np.random.default_rng(seed)
        random.seed(seed)
        self.parts = {}
        self.order = []

    def part(self, name, bounds, parent=None, at=(0, 0), z=0, **kw):
        p = Part(bounds, self.rng, **kw)
        self.parts[name] = {"part": p, "parent": parent, "at": at, "z": z}
        self.order.append(name)
        return p

    def save(self, anim, eyes, mouth, extra=None):
        d = os.path.join(ART, "characters", self.id)
        os.makedirs(d, exist_ok=True)
        rig = {"id": self.id, "scale": 1.0 / R, "parts": [], "eyes": eyes, "mouth": mouth, "anim": anim}
        imgs = {}
        for name in self.order:
            info = self.parts[name]
            p = info["part"]
            img = p.render()
            imgs[name] = (img, p)
            rel = "characters/%s/%s.png" % (self.id, name)
            img.save(os.path.join(ART, rel))
            rig["parts"].append({"name": name, "texture": "res://assets/art/" + rel, "parent": info["parent"],
                                 "at": list(info["at"]), "offset": [p.x0 * R, p.y0 * R], "z": info["z"]})
        if extra:
            rig.update(extra)
        os.makedirs(os.path.join(ROOT, "data", "rigs"), exist_ok=True)
        with open(os.path.join(ROOT, "data", "rigs", self.id + ".json"), "w") as f:
            json.dump(rig, f, indent="\t", ensure_ascii=False)
            f.write("\n")
        self.imgs = imgs
        self.rig = rig
        return rig

    def compose(self, scale=2.0):
        """Immagine della marionetta in posa di riposo (per i ritratti)."""
        pos = {}

        def place(name):
            if name not in pos:
                info = self.parts[name]
                base = (0.0, 0.0) if info["parent"] is None else place(info["parent"])
                pos[name] = (base[0] + info["at"][0], base[1] + info["at"][1])
            return pos[name]
        for name in self.order:
            place(name)
        xs, ys = [], []
        for name in self.order:
            p = self.parts[name]["part"]
            xs += [pos[name][0] + p.x0, pos[name][0] + p.x1]
            ys += [pos[name][1] + p.y0, pos[name][1] + p.y1]
        x0, y0 = min(xs), min(ys)
        W, H = int((max(xs) - x0) * scale) + 2, int((max(ys) - y0) * scale) + 2
        canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        for name in sorted(self.order, key=lambda n: self.parts[n]["z"]):
            img, p = self.imgs[name]
            im = img.resize((max(1, int(img.width * scale / R)), max(1, int(img.height * scale / R))), Image.LANCZOS)
            canvas.alpha_composite(im, (int((pos[name][0] + p.x0 - x0) * scale), int((pos[name][1] + p.y0 - y0) * scale)))
        # Occhi in posa di riposo.
        hp = pos[self.rig["eyes"]["part"]]
        d = ImageDraw.Draw(canvas)
        for e in self.rig["eyes"]["list"]:
            cx, cy, r = (hp[0] + e[0] - x0) * scale, (hp[1] + e[1] - y0) * scale, e[2] * scale
            d.ellipse([cx - r, cy - r * 1.15, cx + r, cy + r * 1.15], fill=(34, 24, 28, 255))
            d.ellipse([cx - r * 0.1, cy - r * 0.75, cx + r * 0.45, cy - r * 0.25], fill=(255, 255, 255, 230))
        return canvas, (x0, y0), pos


def portrait(pup, focus, zoom, bg):
    """Ritratto rotondo 128x128 centrato sul punto focus (coordinate del mondo)."""
    img, (x0, y0), _ = pup.compose(scale=zoom)
    size = 256
    c = Image.new("RGBA", (size, size), bg + (255,))
    cx, cy = (focus[0] - x0) * zoom, (focus[1] - y0) * zoom
    c.alpha_composite(img, (int(size / 2 - cx), int(size / 2 - cy)))
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse([4, 4, size - 4, size - 4], fill=255)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(c, (0, 0), mask.filter(ImageFilter.GaussianBlur(1.5)))
    out.resize((128, 128), Image.LANCZOS).save(os.path.join(ART, "ui", "portraits", pup.id + ".png"))


INK = (46, 30, 34)


# ------------------------------------------------------------ Nonna Ghianda ---
def nonna():
    pp = Puppet("nonna", 11)
    fur, cream, shawl, apron = col("#a08672"), col("#f1e2cf"), col("#7f9470"), col("#c97a8c")
    t = pp.part("tail", (-46, -98, 6, 6), parent="body", at=(-16, -14), z=-2, puff=6)
    pts = [(0, 0), (-14, -14), (-26, -36), (-30, -60), (-22, -80), (-8, -88)]
    t.chain(pts, [7, 12, 16, 17, 14, 10], fur)
    t.paint_ell(-10, -84, 10, 8, light(fur, 0.45))
    t.paint_ell(-28, -50, 8, 16, light(fur, 0.2))
    for i in range(7):
        y = -18 - i * 10
        t.ink_arc(-22 + (i % 2) * 4, y, 10, 6, 200, 300, dark(fur, 0.55), 0.8)
    b = pp.part("body", (-30, -72, 30, 2), z=0, puff=7)
    b.ell(0, -34, 27, 33, fur)
    b.ell(-10, -3, 10, 4.5, dark(fur, 0.6))
    b.ell(11, -3, 10, 4.5, dark(fur, 0.6))
    b.paint_ell(4, -30, 17, 23, cream)
    b.paint_rrect(-17, -40, 20, -6, 7, apron)
    b.paint_rrect(-6, -24, 8, -14, 3, dark(apron, 0.85))
    b.paint_poly([(-28, -56), (27, -56), (20, -42), (3, -33), (-19, -42)], shawl)
    b.ink_line([(-24, -50), (3, -36), (22, -48)], dark(shawl, 0.55), 0.9)
    for i in range(5):
        b.ink_line([(-14 + i * 7, -38), (-12 + i * 7, -30)], light(apron, 0.4), 0.8)
    # gomitolo in grembo
    b.ell(-2, -16, 8, 8, col("#d9a441"))
    b.ink_arc(-2, -16, 6, 6, 200, 340, dark(col("#d9a441"), 0.55), 0.8)
    b.ink_arc(-2, -16, 4, 7, 260, 80, dark(col("#d9a441"), 0.55), 0.8)
    ab = pp.part("arm_b", (-6, -4, 8, 24), parent="body", at=(-15, -50), z=-1)
    ab.capsule((0, 0), (2, 18), 4.6, 4.2, dark(fur, 0.9))
    ab.ink_line([(2, 18), (14, 6)], col("#c9b894"), 1.0)
    h = pp.part("head", (-22, -40, 30, 4), parent="body", at=(0, -60), z=2, puff=6)
    h.ell(2, -18, 20, 18, fur)
    h.ell(14, -10, 12, 8.5, cream)
    h.paint_ell(-2, -10, 9, 7, light(fur, 0.25))
    h.ink_ell(24, -12, 3.6, 3, (60, 38, 40))
    h.paint_ell(8, -8, 4, 2.6, light(col("#e08a96"), 0.2))
    h.ink_arc(16, -21, 6, 5, 200, 330, (250, 250, 250), 0.8)       # sopracciglio bianco
    h.ink_arc(5, -21, 5, 4, 210, 320, (250, 250, 250), 0.8)
    h.ink_line([(22, -8), (30, -6)], (80, 60, 60), 0.5)
    h.ink_line([(22, -10), (31, -11)], (80, 60, 60), 0.5)
    for side, x in (("ear_b", -10), ("ear_f", 6)):
        e = pp.part(side, (-7, -18, 7, 1), parent="head", at=(x, -30), z=1 if side == "ear_f" else -1, puff=3)
        e.poly([(-6, 0), (6, 0), (2, -16), (-1, -17)], fur)
        e.paint_poly([(-3, -1), (3, -1), (1, -11)], light(col("#d99aa2"), 0.2))
        e.ink_line([(0, -17), (1, -14)], dark(fur, 0.5), 1.2)
    hat = pp.part("hat", (-23, -16, 23, 6), parent="head", at=(1, -31), z=3, puff=4)
    hat.ell(0, 0, 22, 9, col("#8c5c38"))
    hat.rrect(-2, -15, 2, -5, 1.5, col("#6b4528"))
    for i in range(-3, 4):
        hat.ink_line([(i * 6 - 3, -6), (i * 6 + 3, 6)], dark(col("#8c5c38"), 0.6), 0.7)
        hat.ink_line([(i * 6 + 3, -6), (i * 6 - 3, 6)], dark(col("#8c5c38"), 0.6), 0.7)
    af = pp.part("arm_f", (-10, -4, 8, 26), parent="body", at=(15, -50), z=4)
    af.capsule((0, 0), (-3, 19), 5, 4.6, fur)
    af.ink_line([(-3, 19), (-16, 6)], col("#c9b894"), 1.0)
    af.ink_ell(-16, 6, 1.2, 1.2, col("#e6d6b0"))
    rig = pp.save(
        anim={"breath": 0.025, "sway": 0.025, "head_tilt": 0.05, "blink": [2.0, 5.0], "look": 6.0,
              "quirk": "knit", "greet": "wave", "talk_bob": 2.0, "tail": 0.08, "ears": True, "hat_spring": 0.4},
        eyes={"part": "head", "list": [[9, -16, 2.6], [19, -16, 2.2]], "lid": [160, 140, 128]},
        mouth={"part": "head", "at": [20, -5], "w": 5.0, "color": [92, 46, 54]})
    portrait(pp, (6, -76), 3.0, (150, 120, 92))
    return rig


# ------------------------------------------------------------ Bruno il riccio ---
def bruno():
    pp = Puppet("bruno", 12)
    spine, face, belly, cap = col("#6e5040"), col("#e6c8a4"), col("#c9a483"), col("#4c6db0")
    s = pp.part("spines", (-46, -78, 22, 2), parent="body", at=(-4, -30), z=-2, puff=4, outline=0.5)
    s.ell(0, 0, 34, 30, spine)
    for i in range(22):
        a = math.pi * (0.55 + i / 21 * 1.25)
        r0 = 28
        cx, cy = math.cos(a) * r0, math.sin(a) * r0 * 0.9
        tip = (math.cos(a) * (r0 + 15), math.sin(a) * (r0 + 13) * 0.95)
        nx, ny = -math.sin(a) * 6, math.cos(a) * 6
        s.poly([(cx - nx, cy - ny), (cx + nx, cy + ny), tip], spine)
    for i in range(16):
        a = math.pi * (0.6 + i / 15 * 1.2)
        s.ink_line([(math.cos(a) * 18, math.sin(a) * 16), (math.cos(a) * 34, math.sin(a) * 31)], light(spine, 0.25), 0.9)
    b = pp.part("body", (-32, -58, 30, 2), z=0, puff=7)
    b.ell(0, -28, 28, 27, belly)
    b.ell(-12, -3, 9, 4, dark(spine, 0.7))
    b.ell(12, -3, 9, 4, dark(spine, 0.7))
    b.paint_ell(6, -24, 16, 18, light(belly, 0.35))
    b.ink_line([(-20, -48), (14, -16)], col("#7a4a2c"), 2.2)          # tracolla
    sat = pp.part("satchel", (-14, -12, 14, 14), parent="body", at=(-14, -18), z=3, puff=3)
    sat.rrect(-12, -10, 12, 12, 3, col("#a4683c"))
    sat.paint_rrect(-12, -10, 12, 0, 3, col("#8a5530"))
    sat.ink_ell(0, 0, 1.6, 1.6, col("#e8c45a"))
    sat.ink_poly([(-6, -13), (6, -13), (7, -7), (-7, -7)], (246, 238, 220))
    sat.ink_line([(-6, -13), (0, -10), (6, -13)], (200, 170, 140), 0.6)
    h = pp.part("head", (-14, -30, 34, 6), parent="body", at=(12, -40), z=2, puff=5)
    h.ell(4, -10, 16, 14, face)
    h.poly([(10, -18), (30, -8), (31, -4), (10, 0)], face)
    h.ink_ell(31, -6, 3.2, 3, (54, 36, 36))
    h.paint_ell(10, -3, 4, 2.4, light(col("#e08a96"), 0.25))
    h.ink_line([(-10, -16), (-2, -20)], dark(spine, 0.9), 2.0)
    hat = pp.part("hat", (-16, -14, 20, 4), parent="head", at=(2, -20), z=3, puff=4)
    hat.ell(0, -2, 14, 10, cap)
    hat.poly([(4, -1), (19, 1), (18, 3), (2, 3)], dark(cap, 0.75))
    hat.rrect(-14, -2, 14, 3, 1.5, dark(cap, 0.8))
    hat.ink_ell(0, -11, 2.4, 2.4, col("#e8c45a"))
    af = pp.part("arm_f", (-5, -4, 6, 16), parent="body", at=(10, -26), z=4)
    af.capsule((0, 0), (2, 11), 3.8, 3.4, light(belly, 0.1))
    af.ink_ell(2, 12, 2.6, 2.2, dark(spine, 0.7))
    ab = pp.part("arm_b", (-5, -4, 6, 16), parent="body", at=(-10, -26), z=-1)
    ab.capsule((0, 0), (-1, 11), 3.6, 3.2, dark(belly, 0.85))
    rig = pp.save(
        anim={"breath": 0.035, "sway": 0.03, "head_tilt": 0.06, "blink": [1.5, 4.0], "look": 5.0,
              "quirk": "fidget", "greet": "hop", "talk_bob": 3.0, "bristle": True, "hat_spring": 0.6},
        eyes={"part": "head", "list": [[12, -12, 2.4], [20, -12, 2.0]], "lid": [200, 170, 140]},
        mouth={"part": "head", "at": [24, -1], "w": 4.5, "color": [92, 46, 54]})
    portrait(pp, (16, -50), 3.2, (110, 130, 162))
    return rig


# ------------------------------------------------------------ Madama Pagina ---
def madama():
    pp = Puppet("madama", 13)
    fur, card, collar = col("#b7aebf"), col("#7c4f8a"), col("#f3ead8")
    tl = pp.part("tail", (-44, -40, 4, 4), parent="body", at=(-18, -8), z=-2, puff=2)
    pts = [(0, 0), (-14, 0), (-28, -4), (-38, -14), (-38, -26), (-30, -32), (-22, -28)]
    tl.chain(pts, [3.2, 3.0, 2.8, 2.5, 2.2, 2.0, 1.8], light(col("#d9a0aa"), 0.1))
    b = pp.part("body", (-28, -66, 28, 2), z=0, puff=7)
    b.ell(0, -32, 24, 31, card)
    b.ell(-9, -2, 8, 4, light(col("#d9a0aa"), 0.1))
    b.ell(10, -2, 8, 4, light(col("#d9a0aa"), 0.1))
    b.paint_poly([(-12, -60), (12, -60), (6, -48), (0, -44), (-6, -48)], collar)
    for i in range(4):
        b.ink_ell(5, -40 + i * 9, 1.4, 1.4, col("#e8c45a"))
    b.ink_line([(4, -46), (5, -6)], dark(card, 0.6), 0.8)
    b.paint_rrect(-20, -22, -8, -12, 2, dark(card, 0.85))
    ab = pp.part("arm_b", (-6, -4, 6, 22), parent="body", at=(-14, -48), z=-1)
    ab.capsule((0, 0), (-1, 16), 4.4, 3.8, dark(card, 0.85))
    h = pp.part("head", (-20, -34, 30, 4), parent="body", at=(0, -60), z=2, puff=5)
    h.ell(2, -14, 18, 16, fur)
    h.poly([(6, -22), (27, -10), (26, -6), (6, -2)], fur)
    h.ink_ell(26, -8, 3, 2.6, col("#d98a96"))
    h.paint_ell(6, -4, 4.2, 2.4, light(col("#d98a96"), 0.3))
    for dy in (-7, -4, -1):
        h.ink_line([(20, -6), (32, -6 + dy * 0.8)], (90, 80, 90), 0.4)
    # occhiali tondi
    h.ink_ell(10, -14, 5.2, 5.2, (70, 50, 40), 0.8)
    h.ink_ell(20, -14, 4.6, 4.6, (70, 50, 40), 0.8)
    h.ink_line([(15, -14), (15.6, -14)], (70, 50, 40), 0.8)
    h.ink_line([(5, -15), (-8, -18)], (70, 50, 40), 0.6)
    h.paint_ell(-4, -26, 6, 5, dark(fur, 0.9))      # chignon
    for side, x, z in (("ear_b", -10, -1), ("ear_f", 6, 1)):
        e = pp.part(side, (-14, -26, 14, 2), parent="head", at=(x, -24), z=z, puff=4)
        e.ell(0, -12, 13, 13, fur)
        e.paint_ell(1, -12, 8.5, 8.5, light(col("#d9a0aa"), 0.15))
    af = pp.part("arm_f", (-6, -4, 22, 24), parent="body", at=(14, -48), z=4)
    af.capsule((0, 0), (6, 15), 4.6, 4.0, card)
    book = pp.part("book", (-10, -12, 12, 10), parent="arm_f", at=(8, 16), z=5, puff=2)
    book.rrect(-9, -10, 11, 9, 1.5, col("#a8443e"))
    book.paint_rrect(-9, -10, -5, 9, 1, dark(col("#a8443e"), 0.75))
    book.ink_line([(-2, -4), (8, -4)], col("#e8c45a"), 0.8)
    book.ink_line([(-2, 0), (6, 0)], col("#e8c45a"), 0.6)
    rig = pp.save(
        anim={"breath": 0.025, "sway": 0.02, "head_tilt": 0.06, "blink": [2.0, 4.5], "look": 6.0,
              "quirk": "read", "greet": "shush", "talk_bob": 2.0, "tail": 0.18, "ears": True},
        eyes={"part": "head", "list": [[10, -14, 2.2], [20, -14, 1.9]], "lid": [170, 160, 180]},
        mouth={"part": "head", "at": [21, -3], "w": 4.0, "color": [92, 46, 54]})
    portrait(pp, (6, -76), 3.0, (150, 120, 150))
    return rig


# ------------------------------------------------------------ Tartufo ---
def tartufo():
    pp = Puppet("tartufo", 14)
    fur, white, apron = col("#5c5864"), col("#f4efe6"), col("#ece4d4")
    b = pp.part("body", (-33, -78, 33, 2), z=0, puff=8)
    b.ell(0, -36, 30, 36, fur)
    b.ell(-12, -3, 10, 4.5, col("#2c2a30"))
    b.ell(12, -3, 10, 4.5, col("#2c2a30"))
    b.paint_rrect(-20, -50, 22, -6, 8, apron)
    b.paint_ell(-6, -30, 5, 3, light(col("#d8c8a8"), 0.2))
    b.paint_ell(10, -18, 4, 2.5, light(col("#d8c8a8"), 0.2))
    b.ink_line([(-18, -50), (-10, -66)], dark(apron, 0.7), 1.0)
    b.ink_line([(20, -50), (12, -66)], dark(apron, 0.7), 1.0)
    ab = pp.part("arm_b", (-6, -4, 8, 24), parent="body", at=(-17, -54), z=-1)
    ab.capsule((0, 0), (3, 18), 5.2, 4.8, dark(fur, 0.85))
    h = pp.part("head", (-22, -36, 32, 4), parent="body", at=(2, -68), z=2, puff=6)
    h.ell(3, -15, 20, 17, fur)
    h.poly([(6, -24), (30, -10), (29, -5), (6, 0)], fur)
    h.paint_poly([(-6, -32), (6, -32), (20, -14), (29, -9), (24, -4), (8, -10), (-2, -20)], white)
    h.paint_poly([(6, -4), (24, -4), (14, 2)], light(fur, 0.6))
    h.ink_ell(29, -8, 3.4, 3, (30, 26, 30))
    for side, x, z in (("ear_b", -12, -1), ("ear_f", 4, 1)):
        e = pp.part(side, (-6, -10, 6, 2), parent="head", at=(x, -28), z=z, puff=3)
        e.ell(0, -4, 5.5, 5.5, dark(fur, 0.9))
        e.paint_ell(0, -4, 3, 3, white)
    hat = pp.part("hat", (-17, -40, 17, 4), parent="head", at=(-2, -30), z=3, puff=6, outline=0.3)
    hat.rrect(-13, -8, 13, 3, 3, white)
    for cx, cy, r in [(-9, -20, 10), (0, -27, 12), (9, -20, 10), (0, -16, 11)]:
        hat.ell(cx, cy, r, r, white)
    hat.ink_line([(-12, -6), (12, -6)], (220, 210, 196), 0.8)
    af = pp.part("arm_f", (-8, -4, 26, 24), parent="body", at=(17, -54), z=4)
    af.capsule((0, 0), (4, 18), 5.6, 5.0, fur)
    pin = pp.part("pin", (-18, -5, 18, 5), parent="arm_f", at=(5, 19), z=5, puff=2)
    pin.capsule((-12, 0), (12, 0), 3.4, 3.4, col("#c8925a"))
    pin.capsule((-17, 0), (-12, 0), 1.6, 1.6, dark(col("#c8925a"), 0.75))
    pin.capsule((12, 0), (17, 0), 1.6, 1.6, dark(col("#c8925a"), 0.75))
    rig = pp.save(
        anim={"breath": 0.03, "sway": 0.025, "head_tilt": 0.05, "blink": [2.5, 6.0], "look": 6.0,
              "quirk": "knead", "greet": "wave", "talk_bob": 2.5, "ears": True, "hat_spring": 0.9},
        eyes={"part": "head", "list": [[12, -16, 2.4], [21, -15, 2.0]], "lid": [92, 88, 98]},
        mouth={"part": "head", "at": [22, -2], "w": 5.0, "color": [70, 36, 44]})
    portrait(pp, (8, -88), 2.8, (162, 130, 100))
    return rig


# ------------------------------------------------------------ Ondina ---
def ondina():
    pp = Puppet("ondina", 15)
    pl, wing, beak, leg = col("#cdd6e3"), col("#8b9bb8"), col("#e0b052"), col("#9c8b5a")
    lg = pp.part("legs", (-12, -64, 12, 2), z=-1, puff=1.5, outline=0.3)
    lg.capsule((-6, 0), (-4, -32), 1.8, 1.6, leg)
    lg.capsule((-4, -32), (-2, -62), 1.6, 1.6, leg)
    lg.capsule((6, 0), (4, -30), 1.8, 1.6, leg)
    lg.capsule((4, -30), (2, -62), 1.6, 1.6, leg)
    lg.ink_line([(-12, 0), (0, 0)], dark(leg, 0.7), 1.2)
    lg.ink_line([(0, 0), (12, 0)], dark(leg, 0.7), 1.2)
    b = pp.part("body", (-50, -40, 34, 6), parent="legs", at=(0, -60), z=0, puff=7)
    b.poly([(-48, -2), (-30, -14), (-20, 2)], dark(pl, 0.9))
    b.ell(-4, -14, 30, 19, pl)
    b.paint_ell(6, -8, 18, 11, light(pl, 0.45))
    w = pp.part("wing", (-46, -8, 10, 20), parent="body", at=(6, -22), z=2, puff=5)
    w.poly([(4, -4), (-20, -6), (-44, 6), (-34, 12), (-10, 14), (6, 6)], wing)
    for i in range(4):
        w.ink_line([(-10 - i * 8, 4), (-18 - i * 8, 12)], dark(wing, 0.6), 0.8)
    n = pp.part("neck", (-10, -60, 16, 4), parent="body", at=(18, -24), z=1, puff=3)
    n.chain([(0, 0), (6, -18), (2, -36), (6, -54)], [6.5, 5.0, 4.6, 4.4], pl)
    n.paint_ell(4, -16, 2.5, 12, light(pl, 0.5))
    h = pp.part("head", (-22, -16, 48, 10), parent="neck", at=(6, -56), z=3, puff=4)
    h.ell(4, -2, 11, 9, pl)
    h.poly([(12, -5), (46, -1), (12, 3)], beak)
    h.ink_line([(13, -1), (44, -1)], dark(beak, 0.6), 0.6)
    h.ink_line([(-2, -8), (-14, -12), (-20, -10)], col("#4a5670"), 1.4)
    h.ink_line([(-2, -6), (-16, -8)], col("#4a5670"), 1.0)
    h.paint_ell(2, -6, 8, 2.5, col("#5a6684"))
    rig = pp.save(
        anim={"breath": 0.02, "sway": 0.015, "head_tilt": 0.08, "blink": [3.0, 7.0], "look": 0.0,
              "quirk": "preen", "greet": "bow", "talk_bob": 1.5, "neck": 0.08, "wing": 0.08},
        eyes={"part": "head", "list": [[8, -3, 1.9]], "lid": [200, 208, 220]},
        mouth={"part": "head", "at": [24, 1], "w": 0.0, "color": [0, 0, 0], "beak": True})
    portrait(pp, (30, -136), 2.6, (110, 140, 172))
    return rig


# ------------------------------------------------------------ Lumo ---
def lumo():
    pp = Puppet("lumo", 16)
    fox, cream, sock = col("#e98442"), col("#fbefdf"), col("#3e2a27")
    b = pp.part("body", (-32, -18, 32, 18), z=0, puff=6, rim=(255, 214, 160))
    b.ell(0, 0, 29, 15, fox)
    b.ell(20, -4, 12, 12, fox)
    b.paint_poly([(14, -6), (31, -8), (30, 10), (18, 14), (8, 8)], cream)
    b.paint_ell(-2, 10, 18, 5, light(fox, 0.35))
    h = pp.part("head", (-17, -18, 30, 16), z=2, puff=5, rim=(255, 214, 160))
    h.ell(2, -2, 15, 13, fox)
    h.poly([(8, -8), (27, 1), (27, 6), (8, 10)], fox)
    h.poly([(-12, 4), (4, 14), (24, 7), (8, 2)], cream)
    h.paint_poly([(10, 2), (26, 5), (20, 9), (6, 9)], cream)
    h.ink_ell(27, 3, 2.8, 2.5, (46, 30, 30))
    h.ink_line([(24, 7), (19, 8)], dark(fox, 0.5), 0.6)
    h.paint_ell(-6, 6, 6, 4, light(fox, 0.5))
    for side in ("ear_b", "ear_f"):
        e = pp.part(side, (-8, -20, 8, 2), z=3 if side == "ear_f" else 1, puff=3, rim=(255, 214, 160))
        e.poly([(-7, 0), (7, 0), (2, -18), (-1, -19)], fox)
        e.paint_poly([(-3, -1), (4, -1), (1, -13)], light(col("#f0b8a0"), 0.25))
        e.ink_poly([(-0.5, -19), (2.5, -17.5), (1.5, -13), (-1.5, -14)], sock)
    tails = [("tail1", 0, [(0, 0), (-12, -2), (-24, -1)], [8, 10, 10.5], fox),
             ("tail2", 0, [(0, 0), (-12, 1), (-24, 0)], [10.5, 11, 10], fox),
             ("tail3", 0, [(0, 0), (-10, 0), (-20, 1)], [10, 8.5, 5.5], cream)]
    for name, _, pts, rad, c in tails:
        t = pp.part(name, (-34, -14, 10, 14), z=-1, puff=5, rim=(255, 214, 160), outline=0.12)
        t.chain(pts, rad, fox)
        if name == "tail3":
            t.paint_ell(-14, 0, 9, 8, cream)
            t.paint_poly([(-20, -6), (-6, -9), (-4, 8), (-20, 6)], cream)
    leg = pp.part("leg", (-5, -1, 5, 21), z=0, puff=2, rim=(255, 214, 160))
    leg.capsule((0, 0), (0, 18), 4.2, 3.6, fox)
    leg.paint_rrect(-4.2, 9, 4.2, 21, 3.5, sock)
    leg.ell(0.8, 18.5, 4.2, 2.6, sock)
    pp.save(anim={}, eyes={"part": "head", "list": [[13, -4, 2.5]], "lid": [233, 132, 66]},
            mouth={"part": "head", "at": [18, 8], "w": 4.0, "color": [92, 46, 54]})
    # Il rig di Lumo lo costruisce lumo.gd: qui servono solo le texture e il ritratto.
    canvas = Image.new("RGBA", (256, 256), (90, 70, 110, 255))
    img, p = pp.imgs["head"]
    for nm, at in (("ear_b", (-6, -12)), ("head", (0, 0)), ("ear_f", (4, -13))):
        im, pt = pp.imgs[nm]
        im = im.resize((im.width * 3, im.height * 3), Image.LANCZOS)
        canvas.alpha_composite(im, (int(128 + (at[0] + pt.x0 - 6) * 6), int(150 + (at[1] + pt.y0) * 6)))
    d = ImageDraw.Draw(canvas)
    cx, cy = 128 + (13 - 6) * 6, 150 - 4 * 6
    d.ellipse([cx - 15, cy - 17, cx + 15, cy + 17], fill=(34, 24, 28, 255))
    d.ellipse([cx - 2, cy - 12, cx + 7, cy - 4], fill=(255, 255, 255, 230))
    mask = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(mask).ellipse([4, 4, 252, 252], fill=255)
    out = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    out.paste(canvas, (0, 0), mask.filter(ImageFilter.GaussianBlur(1.5)))
    out.resize((128, 128), Image.LANCZOS).save(os.path.join(ART, "ui", "portraits", "lumo.png"))
    os.remove(os.path.join(ROOT, "data", "rigs", "lumo.json"))


def sheet():
    """Foglio di controllo con tutte le marionette (non usato dal gioco)."""
    pass


if __name__ == "__main__":
    for fn in (nonna, bruno, madama, tartufo, ondina, lumo):
        fn()
        print("ok", fn.__name__)
