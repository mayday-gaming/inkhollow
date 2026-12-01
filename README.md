# Inkhollow — le pagine perdute

Avventura 2D fiabesca a scorrimento laterale, in Godot 4.7 (GDScript, renderer Compatibility).

## Avvio
- **Editor:** apri `project.godot` con Godot 4.7.x e premi F5.
- **Web:** `godot --headless --export-release "Web" build/web/index.html`, poi
  `python3 tools/web_postprocess.py build/web` e servi la cartella con un server statico.
- **Placeholder dipinti:** `python3 tools/gen_placeholders.py` rigenera `assets/art/` (seed fisso).
- **Personaggi a parti:** `python3 tools/gen_puppets.py` ridisegna gli abitanti e Lumo a pezzi (corpo, testa,
  braccia, orecchie, coda, cappello) con ombreggiatura a volume, e scrive `data/rigs/<id>.json` con perni,
  gerarchia e profilo d'animazione. In gioco `src/world/puppet.gd` li anima: respiro, ciglia, sguardo,
  orecchie, coda, cappello a molla, bocca a tempo con la voce, un vezzo personale e un saluto.
- **Gioca online:** https://mayday-gaming.github.io/inkhollow/ (ramo `gh-pages`, build web già pronta).
- **Audio segnaposto:** `python3 tools/gen_audio.py` sintetizza musica a strati, ambienti ed effetti
  (richiede numpy, scipy e ffmpeg con libvorbis). Ogni file si sostituisce con una registrazione vera.
- **Playtest automatico:** `godot res://tools/playtest.tscn` gioca l'intero capitolo 1 (screenshot in
  /tmp/shots); `godot res://tools/playtest_ch2.tscn` gioca il ritorno al Borgo e tutto il capitolo 2
  (screenshot in /tmp/shots2); `godot res://tools/playtest_prologue.tscn` fotografa il prologo.

## Storia e capitoli
La trama completa è in `docs/trama.md`. Ogni capitolo si chiude riportando la pagina ritrovata al
Grande Libro nel Borgo di Fungaia, il villaggio-centro: lì il mondo si ricolora e si apre la strada
del capitolo successivo. Giocabili: capitolo 1 (Primalba) e capitolo 2 (Il lago che ricordava).
La mappa nel menu di pausa è un libro illustrato: dai luoghi già visitati si viaggia con "Vai".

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
E interagisci (parla, accendi, accarezza Lumo) · Q chiama Lumo · R suona l'ocarina (dal capitolo 2) · Esc pausa (con Imprese, Opzioni e
Laboratorio per scegliere ora, meteo e tappa del capitolo). Tenere premuto Esc salta una cutscene. Gamepad: stick spinto a fondo per correre. Touch: tieni
premuta una freccia per correre.
