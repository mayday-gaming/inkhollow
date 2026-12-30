<div align="center">

<a href="https://mayday-gaming.github.io/inkhollow/"><img src="docs/cover.jpg" alt="Title screen: Inkhollow, le pagine perdute, over a painted forest with a floating castle at dusk" width="860"></a>

# Inkhollow — le pagine perdute

**A fairy-tale 2D side-scrolling adventure. Find the pages torn from the Great Book.**

[![Play in your browser](https://img.shields.io/badge/▶_play-in_your_browser-8a6aa8?style=for-the-badge)](https://mayday-gaming.github.io/inkhollow/)

![version: 0.1.0](https://img.shields.io/badge/version-0.1.0-3f8f88) ![engine: Godot 4.7](https://img.shields.io/badge/engine-Godot_4.7-555) ![language: Italian](https://img.shields.io/badge/language-Italian-555)

</div>

Every chapter ends by bringing a found page back to the Great Book in the village of Fungaia, the hub of the world: there the world takes its colour back and the road to the next chapter opens.

Playable now: the prologue, chapter 1 (*Primalba*) and chapter 2 (*Il lago che ricordava*).

## Features

- Lumo, a companion who follows you and reacts
- A living world with time of day, weather and shy creatures that only come out in the fog
- Hand-written surprises and a surprise director with ten events
- Villagers animated as puppets: breathing, blinking, looking, ears, tails, springy hats and lip sync
- An animated storybook prologue, cutscenes and a narrator
- A pause map drawn as an illustrated book: travel to places you have already visited
- Running, high jumps, climbing, slides, gliding on the wind and an ocarina

## Controls

Arrows / `A` `D` walk · `Shift` run · `Space` jump (hold to jump higher) · Up to climb · Down while running
to slide · hold jump in the wind to glide · `E` interact (talk, light, pet Lumo) · `Q` call Lumo · `R` play the
ocarina (from chapter 2) · `Esc` pause (hold to skip a cutscene). Gamepad and touch are supported.

## Run it locally

- **Editor:** open `project.godot` with Godot 4.7.x and press F5.
- **Web:** `godot --headless --export-release "Web" build/web/index.html`, then
  `python3 tools/web_postprocess.py build/web` and serve the folder with a static server.
- **Automatic playtests:** `godot res://tools/playtest.tscn` plays all of chapter 1; `playtest_ch2.tscn` plays chapter 2.

The web build is published from the `gh-pages` branch.

## Built with

- [Godot](https://godotengine.org) 4.7, GDScript, Compatibility renderer
- Content in JSON (`data/`): areas, cutscenes, dialogues, quests
- Python tools that generate placeholder art, puppet rigs and audio

## Changelog and authors

- What changed in each version: [CHANGELOG.md](CHANGELOG.md)
- Who made what, and the work by others it uses: [AUTHORS.md](AUTHORS.md)

---

<div align="center">

<sub>Part of <a href="https://mayday-gaming.github.io/"><b>Mayday Gaming</b></a>, hand-made games that run in the browser · made by <a href="https://github.com/its-me-mayday">Luca Maggio</a></sub>

</div>
