# Le Pagine Perdute

Avventura 2D fiabesca a scorrimento laterale, in Godot 4.7 (GDScript, renderer Compatibility).

## Avvio
- **Editor:** apri `project.godot` con Godot 4.7.x e premi F5.
- **Web:** `godot --headless --export-release "Web" build/web/index.html`, poi
  `python3 tools/web_postprocess.py build/web` e servi la cartella con un server statico.
- **Placeholder dipinti:** `python3 tools/gen_placeholders.py` rigenera `assets/art/` (seed fisso).
- **Audio segnaposto:** `python3 tools/gen_audio.py` sintetizza musica a strati, ambienti ed effetti
  (richiede numpy, scipy e ffmpeg con libvorbis). Ogni file si sostituisce con una registrazione vera.
- **Playtest automatico:** `godot res://tools/playtest.tscn` gioca l'intero capitolo 1 (screenshot in
  /tmp/shots); `godot res://tools/playtest_prologue.tscn` fotografa il prologo.

## Struttura
- `assets/` solo file sostituibili (arte, font, shader, audio). Un PNG con lo stesso nome li rimpiazza.
- `data/` contenuti in JSON: aree, configurazione di movimento e camera, testi.
- `src/autoload/` Data, Settings, InputHub, GameState, SaveSystem, TimeOfDay, Weather, FxPool,
  AudioDirector, SceneRouter.
- `src/player/` controller, rig a ossa (Skeleton2D), sciarpa Verlet.
- `src/camera/` LivingCamera, zone di camera, letterbox.
- `src/world/` costruttore d'area, parallasse, oggetti del livello.
- `src/creatures/` creature (Nebbioline, timide, solo con la nebbia).
- `src/surprises/` sorprese scritte a mano e i 10 eventi del Direttore delle sorprese.
- `src/narrative/`, `src/cinema/`, `src/companion/`: condizioni, motore delle cutscene (prologo
  compreso), Lumo.
- `data/cutscenes/`, `data/dialogues/`, `data/narrator/`, `data/quests/`, `data/companion/`,
  `data/surprises.json`, `data/characters.json`: storia, dialoghi, narratore, quest, battute,
  sorprese. Si estendono senza toccare il codice.
- `src/ui/` copertina, pausa, comandi touch, titoli dei luoghi.

## Comandi
Frecce/A-D cammina · Shift corri · Spazio salta (tieni premuto per saltare più in alto) ·
Su arrampicati · Giù mentre corri: scivolata · Salto tenuto premuto in aria col vento: planata ·
E interagisci (parla, accendi, accarezza Lumo) · Q chiama Lumo · Esc pausa (con Imprese, Opzioni e
Laboratorio per scegliere ora, meteo e tappa del capitolo). Tenere premuto Esc salta una cutscene. Gamepad: stick spinto a fondo per correre. Touch: tieni
premuta una freccia per correre.
