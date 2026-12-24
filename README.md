# type-shit

A pirate-radio rhythm game. Tune a station, hold the signal.

![gameplay](screenshot.png)

- **Play in browser:** https://fbiopeningup.itch.io/type-shit
- **Linux:** download the build from the itch page and run `type-shit.x86_64`

## Controls

| Key | Action |
| --- | --- |
| `D` `F` `J` `K` | Lanes 1–4 (presets: `DFJK`, `AS;'`, `ZX,.`) |
| `Esc` | Pause / resume |
| `R` | Restart the song |

Pick a station, choose Easy or Normal, press **Start Broadcast**.

## What it is

Four-lane rhythm game with tap and hold notes. Hits keep the signal clean; misses drag it into static, and the CRT overlay gets worse as the signal drops. When the signal hits zero the station goes **OFF AIR**.

- Five judgments: Marvelous, Perfect, Great, Good, Miss
- Combo multiplier, weighted accuracy, per-song/per-difficulty best scores
- Easy and Normal charts for three stations (120 / 140 / 157 BPM)
- Settings: scroll speed, volumes, keybind presets, 8-tap latency calibration
- Upload your own `wav` / `ogg` / `mp3` from the first card — charts are generated from the track's transients (Sensitivity and Minimum Gap control the density)
- In-game chart editor (`F1`); saved charts appear in the station list

## Built with

Godot 4.8 (GDScript). Music: bundled loops. Made for a game jam.

## AI usage

AI assistance was used for:

- **File upload** — the web/desktop audio file picker in Godot (browser file handling and stream loading)
- **Music and charting** — beatmap generation from audio, BPM detection and grid snapping, and the chart files for the bundled tracks
- **Settings menu** — the settings panel and its controls (volumes, scroll speed, keybinds, calibration)
