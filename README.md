# Trench Line

Open the project in Godot 4.8 and press F5.

| Where | What |
|---|---|
| `scripts/defs.gd` | Every price, health value, and range. Balance the game here. |
| `scripts/battle_map.gd` | Random map generation |
| `scripts/battle_sim.gd` | Battle rules, with no drawing code |
| `scripts/recon.gd` | The night scouting before a battle |
| `scripts/computer.gd` | The computer opponent |
| `scripts/planner.gd` | Placing, digging and giving orders |
| `scripts/table_view.gd`, `fx.gd`, `models.gd`, `kit.gd` | Pieces, smoke and miniatures |
| `scripts/game.gd` | Screens and the order of play |
| `scripts/online.gd`, `net.gd` | Online matches and the connection to the other player |

Controls: scroll to zoom, right-drag to pan, middle-drag to turn, WASD to move, Q and E to turn. In battle: Space pauses, [ and ] change speed. M mutes, volume sliders are on the title screen, in the Esc menu and under the battle, G switches to faster graphics, F11 is full screen.

Playing online: `server/` holds a small Node server that hands out the browser version and joins two players by room code. Run it with `cd server && npm ci && node server.js`, then open http://localhost:10000. After changing the game, rebuild the browser version with `tools/export_web.sh`, and raise `VERSION` in `scripts/online.gd` if the rules changed.

After changing `models.gd` or `kit.gd`, run `godot --headless --path . -s tools/bake_models.gd`. The models are saved ready-made so the game starts faster. `tools/export_web.sh` does this too.

Automated battles: `godot --headless --path . -s tests/balance.gd -- 20`

Fonts are Saira Stencil One and Barlow Semi Condensed, under the SIL Open Font License (see `assets/fonts`).

Website: `site/` holds the public front page, served from the `website` branch at https://plastic-trenches.onrender.com. Its unit list comes from `scripts/defs.gd`; `node site/build.js` rebuilds the page.

`site/public/google*.html` proves to Google who owns the site, so keep it.
