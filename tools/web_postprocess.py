#!/usr/bin/env python3
"""Rifinisce l'export web di Godot per l'hosting statico.

- comprime index.wasm e index.pck in gzip, codificati in base64 dentro un .txt
  (il wasm supera i limiti di molti host) e inserisce nella pagina un piccolo intercettore di fetch() che li decomprime
  nel browser con DecompressionStream;
- sostituisce lo stile della schermata di caricamento con uno coerente col gioco.

Uso: python3 tools/web_postprocess.py build/web
"""
import base64
import gzip
import os
import re
import shutil
import sys

LOADER_JS = """
<script>
/* iPhone/iPad: senza questo l'interruttore silenzioso ammutolisce il Web Audio. */
try { if (navigator.audioSession) { navigator.audioSession.type = 'playback'; } } catch (e) {}
/* Al primo tocco o tasto riprende ogni AudioContext sospeso (Safari e iframe). */
(function () {
  const ctxs = [];
  const AC = window.AudioContext || window.webkitAudioContext;
  if (AC) {
    const Wrapped = function (...a) { const c = new AC(...a); ctxs.push(c); return c; };
    Wrapped.prototype = AC.prototype;
    window.AudioContext = Wrapped;
    if (window.webkitAudioContext) { window.webkitAudioContext = Wrapped; }
  }
  const wake = function () { ctxs.forEach(function (c) { if (c.state !== 'running') { c.resume(); } }); };
  ['pointerdown', 'touchend', 'keydown'].forEach(function (ev) { window.addEventListener(ev, wake, true); });
})();
/* Decodifica e decompressione al volo di wasm e pck prima che li legga Godot. */
(function () {
  const packed = { 'index.wasm': 'application/wasm', 'index.pck': 'application/octet-stream' };
  const nativeFetch = window.fetch.bind(window);
  window.fetch = function (input, init) {
    const url = typeof input === 'string' ? input : (input && input.url) || '';
    const name = url.split('?')[0].split('/').pop();
    if (packed[name] && 'DecompressionStream' in window) {
      return nativeFetch(url + '.txt', init).then(function (res) {
        if (!res.ok) { return res; }
        return res.text().then(function (b64) {
          const bin = atob(b64.trim());
          const buf = new Uint8Array(bin.length);
          for (let i = 0; i < bin.length; i++) { buf[i] = bin.charCodeAt(i); }
          const body = new Blob([buf]).stream().pipeThrough(new DecompressionStream('gzip'));
          return new Response(body, { status: 200, headers: { 'Content-Type': packed[name] } });
        });
      });
    }
    return nativeFetch(input, init);
  };
})();
</script>
"""

STYLE = """
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Cormorant+Garamond:ital,wght@0,600;1,500&display=swap" rel="stylesheet">
<style>
html, body, #canvas { background: #120c17; }
#status { background: radial-gradient(ellipse at 60% 45%, #4a2f4f 0%, #1c1222 55%, #120c17 100%); }
#status::before {
  content: "Inkhollow";
  font: 600 clamp(36px, 7vw, 72px)/1.05 "Cormorant Garamond", Georgia, serif;
  color: #fff3e6; text-align: center; margin-bottom: 10px;
}
#status::after {
  content: "si apre il libro\\2026";
  font: italic 500 clamp(18px, 3vw, 26px)/1.4 "Cormorant Garamond", Georgia, serif;
  color: rgba(255, 236, 214, 0.75); margin-top: 14px;
}
#status-progress {
  appearance: none; -webkit-appearance: none; border: 0; width: min(320px, 60vw); height: 3px;
  border-radius: 2px; background: rgba(255, 220, 180, 0.18); position: static; transform: none; margin: 0;
}
#status-progress::-webkit-progress-bar { background: rgba(255, 220, 180, 0.18); border-radius: 2px; }
#status-progress::-webkit-progress-value { background: #ffc98f; border-radius: 2px; }
#status-progress::-moz-progress-bar { background: #ffc98f; border-radius: 2px; }
#status { display: flex; flex-direction: column; align-items: center; justify-content: center; }
#status-notice { font-family: "Cormorant Garamond", Georgia, serif; font-size: 20px;
  background: transparent; border: 0; color: #fff3e6; }
</style>
"""


def main(out_dir: str) -> None:
    html_path = os.path.join(out_dir, "index.html")
    html = open(html_path, encoding="utf-8").read()
    for name in ("index.wasm", "index.pck"):
        src = os.path.join(out_dir, name)
        if os.path.exists(src):
            # gzip + base64 in un .txt: molti host statici servono solo tipi "noti".
            packed = base64.b64encode(gzip.compress(open(src, "rb").read(), compresslevel=9))
            open(src + ".txt", "wb").write(packed)
            os.remove(src)
            print(f"{name} -> {name}.txt ({len(packed) / 1e6:.1f} MB)")
    for unused in ("index.service.worker.js", "index.offline.html", "index.manifest.json"):
        p = os.path.join(out_dir, unused)
        if os.path.exists(p):
            os.remove(p)
    if "DecompressionStream" not in html:
        html = html.replace('<script src="index.js"></script>', LOADER_JS + '<script src="index.js"></script>', 1)
    if "Cormorant" not in html:
        html = html.replace("</head>", STYLE + "</head>", 1)
    html = re.sub(r"<title>.*?</title>", "<title>Inkhollow</title>", html, flags=re.S)
    open(html_path, "w", encoding="utf-8").write(html)
    print("index.html aggiornato")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "build/web")
