# type-shit 🎧

made a little pirate radio rhythm game.

the idea is pretty simple. tune into a station, start playing and try to keep the signal alive. hit your notes and everything stays clean. start missing and the signal gets worse, static kicks in and eventually you're just OFF AIR.

has 4 lanes, tap and hold notes, a few different stations and some other stuff to mess around with.

![gameplay](screenshot.png)

- **play in browser:** https://fbiopeningup.itch.io/type-shit
- **linux:** grab the build from itch and run `type-shit.x86_64`

## controls

| Key | Action |
| --- | --- |
| `D` `F` `J` `K` | hit notes in lanes 1–4 |
| `Esc` | pause / resume |
| `R` | restart song |

you can also switch between different keybind presets: `DFJK`, `AS;'` and `ZX,.`.

pick a station, choose easy or normal and hit **Start Broadcast**.

## what's in it

- 4-lane rhythm gameplay with tap and hold notes
- 5 judgments: Marvelous, Perfect, Great, Good and Miss
- combo multiplier and weighted accuracy
- 3 stations with different tracks (120 / 140 / 157 BPM)
- easy and normal difficulties
- local best scores saved per song and difficulty
- CRT effects and static that get worse as your signal drops
- scroll speed, volume and keybind settings
- 8-tap latency calibration because timing can be weird depending on your setup
- upload your own `.wav`, `.ogg` or `.mp3` and generate charts from the audio
- built-in chart editor (`F1`) so you can make and save your own charts

the custom song thing uses audio transients to generate notes. you can tweak the sensitivity and minimum gap to change how dense the chart gets.

## built with

Godot 4.8 and GDScript.

music is made up of bundled loops. the rest is me trying to make a rhythm game feel like tuning into some random pirate radio station.

## AI usage

- helping with the audio upload and file loading stuff for browser and desktop
- figuring out some of the BPM detection and beat snapping logic
- a bit of help with the settings menu and latency calibration
