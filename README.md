# Le Pagine Perdute

Avventura 2D fiabesca a scorrimento laterale, in Godot 4.7 (GDScript, renderer Compatibility).

## Avvio
- **Editor:** apri `project.godot` con Godot 4.7.x e premi F5.
- **Web:** `godot --headless --export-release "Web" build/web/index.html`, poi
  `python3 tools/web_postprocess.py build/web` e servi la cartella con un server statico.
- **Placeholder dipinti:** `python3 tools/gen_placeholders.py` rigenera `assets/art/` (seed fisso).
- **Playtest automatico:** `godot res://tools/playtest.tscn` (salva screenshot in /tmp/shots).

## Struttura
- `assets/` solo file sostituibili (arte, font, shader, audio). Un PNG con lo stesso nome li rimpiazza.
- `data/` contenuti in JSON: aree, configurazione di movimento e camera, testi.
- `src/autoload/` Data, Settings, InputHub, GameState, SaveSystem, SceneRouter.
- `src/player/` controller, rig a ossa (Skeleton2D), sciarpa Verlet.
- `src/camera/` LivingCamera, zone di camera, letterbox.
- `src/world/` costruttore d'area, parallasse, oggetti del livello.
- `src/surprises/` sorprese (Fase 1: "La finestra accesa").
- `src/ui/` copertina, pausa, comandi touch, titoli dei luoghi.

## Comandi
Frecce/A-D cammina · Shift corri · Spazio salta (tieni premuto per saltare più in alto) ·
Su arrampicati · Esc pausa. Gamepad: stick spinto a fondo per correre. Touch: tieni
premuta una freccia per correre.
