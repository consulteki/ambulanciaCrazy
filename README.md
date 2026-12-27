# Ambulância Crazy

Rescue-mission arcade racing for [Luanti](https://www.luanti.org/) (5.x). You drive an
**ambulance** along an endless road: in every phase pick up the **medical team**, then the
**patient**, and take them to the **destination** (a hospital; in the last phase, the village
shaman's hut), dodging obstacles, jumping ramps and weaving through traffic.

*Português: veja a seção [Português](#português) no fim deste arquivo.*

## The 5 phases
1. **City** - quiet streets.
2. **Coastal area** - seaside, stalls on the road.
3. **Shopping district** - heavy traffic: oncoming cars, pedestrian crossings and animals
   (dog, cat, pig) crossing the road.
4. **Outskirts** - dirt road with mud, rocks and barrels.
5. **Farm** - hay bales and crates, oncoming tractors and combine harvesters, and oxen,
   horses, snakes, boars, sheep and chickens crossing. The phase ends at an **indigenous
   village**, at the shaman's hut.

The game **never ends**: after phase 5 it goes back to phase 1, harder every round, until you
lose all 3 lives. At the end you see the **Top 10 ranking** (who went the farthest).

## How to play
- Arrow keys or WASD: accelerate and steer. Jump (space bar) on ramps to clear pits.
- **Siren**: turns on by itself when you pick up the first medical team of a run. After that
  the *Aux1* key (Luanti default: `E`; change it in Settings > Controls) toggles it. Siren on =
  points x1.5.
- Hitting an obstacle, car, pedestrian or animal costs a life; so does falling into a pit.
- Chat commands: `/sirene`, `/musica`, `/ranking`, `/reiniciar`, `/fim`, `/piloto` (autopilot).

## Install
Install it from the Luanti content browser (ContentDB), or copy this folder to
`~/.minetest/games/ambulancia_crazy` (Linux; on other systems, the `games` folder of Luanti).
Create a world choosing the game **Ambulância Crazy** (mapgen `singlenode`).
The first time, the game asks for the driver's name.

## Languages
All in-game text is in English and translated through Luanti's translation system
(`mods/rr_game/locale/`). Portuguese (`pt_BR`) is included. To add a language, copy
`rr_game.pt_BR.tr` to `rr_game.<language code>.tr` and translate the text after each `=`.

## Optional launcher (Linux) - `tools/` folder
`tools/jogar.sh` opens a window where the player types a name and takes a **webcam photo**,
which becomes a **cartoon** shown on the right side of the screen. The original photo is never
saved, only the 200x200 cartoon. Needs Python 3, Tk, Pillow and ffmpeg. Without the launcher
the game works normally, with a default avatar. (The launcher itself is in Portuguese.)

## Development
- `mods/rr_game/pista.lua`: pure logic (phases, generation, arcade physics, autopilot).
- `mods/rr_game/selftest.lua`: with `rr_selftest = true` on a test server, the autopilot plays
  through the rounds and checks the map, the ranking and the round switches.
- `tools/modelos_*.py` and `tools/texturas_*.py` generate the .obj models and textures (no Blender).
- Raise `P.VERSION` in `pista.lua` whenever the fixed scenery changes.

## License
Code: MIT. Media (textures, models, sounds): CC BY-SA 4.0. See `LICENSE`.

---

## Português

Jogo de corrida arcade de resgate para o Luanti (5.x): você dirige uma **ambulância** numa pista
sem fim. Em cada fase pegue a **equipe médica**, depois o **paciente**, e leve até o **destino**
(hospital; na última fase, a oca do pajé), desviando de obstáculos, saltando rampas e driblando
o trânsito. São 5 fases: cidade, zona litorânea, centro comercial (trânsito intenso), periferia
(estrada de chão) e fazenda (tratores, colheitadeiras e bichos), que termina na aldeia indígena.
O jogo nunca acaba: volta à fase 1 mais difícil a cada rodada, até acabarem as 3 vidas, e no fim
aparece o ranking Top 10.

A sirene liga sozinha ao pegar a primeira equipe médica; a tecla Aux1 liga/desliga.
Todo o texto do jogo está em inglês e é traduzido pelo sistema do Luanti; o português do Brasil
(`pt_BR`) já está incluído e aparece automaticamente quando o Luanti está em português.
