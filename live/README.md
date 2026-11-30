# Live Blockout

Draw a box in a Godot level, type what goes in it, and watch a voxel asset dial in: a solid block first, then
4, 8, 16 and 32 cell levels of one model-written shape. Design: `docs/superpowers/specs/2026-10-28-live-blockout-design.md`.
Plan and ledger: `docs/superpowers/plans/2026-10-28-live-blockout.md`.

## Run

**Envy (bash):** the server (Python 3 stdlib plus numpy, node, the `claude` CLI on the subscription login).
Port 8795 is registered in `_agent-commons/reference/ports.md`; it binds the Tailscale IP only.

```bash
cd ~/Projects-local/Tool-Blockout3D && python3 live/server/main.py
```

Tests and proofs use an OS port: `python3 live/server/main.py --port 0 --host 127.0.0.1` prints `PORT=<n>`.

**Legion (PowerShell):** the client (Godot 4.7.2 at `C:\Users\Grayson\AppData\Local\Programs\Godot`; the project
is copied to `C:\Users\Grayson\claude-tmp\live-client\`).

```powershell
powershell -NoProfile -File C:\Users\Grayson\claude-tmp\live-client\run_client.ps1
```

Controls: **B** draw a box (drag a footprint, wheel = height; the prompt bar opens on release), **Enter** build,
**Esc** cancel, **Left/Right** scrub levels, **L** lock the shown level's GLB to `assets/`,
**T** next transition style, **Tab** free the mouse, WASD/QE fly. Styles (`--style=<name|number>` or `VS_STYLE`): flip, plane,
sparks, scatter, implode (the reverse-particle one), dissolve, house (the default).

## Tests

```bash
python3 -m unittest discover -s live/server/tests          # 93 tests, no network (SKIP_KILN=1 skips the slow kiln builds)
LIVE_CLAUDE=1 python3 -m unittest test_pool.LivePoolTests   # run from live/server/tests; uses the real claude
```

Godot (run on the Legion over `ssh legion`): `live/client/tests/parse_check.ps1 -Project <dir> -Script res://tests/test_protocol.gd`
(protocol, strip, pacer), `-Script res://tests/e2e.gd -UserArg --server=ws://<tailnet-ip>:8795` (needs a server).

## Smoke test (watch the transition without a server)

`--smoke` fills a fixed box with the four barrel levels (`live/client/tests/ladder_<n>.glb/.json`, made by
`live/tools/make_smoke_fixtures.py`) so you can see the transition: a glowing band of about 2-3 rows of bricks climbs
the box; each brick flips on its own, shrinking or growing about its own centre, with the old level still above the
band and the new one below it. Renders with Godot's Movie
Maker in the logged-in desktop session (a Godot window flashes for about 10 s).

```bash
ssh legion 'powershell -NoProfile -File C:\Users\Grayson\claude-tmp\live-client\tests\task_smoke.ps1 -Sheet "-From 1.35 -Len 1.0 -Tile 4x2 -SheetFps 8 -TileW 480"'
```

Output: `C:\Users\Grayson\claude-tmp\smoke\smoke.avi` plus `smoke.avi.png` (a frame sheet). Logic only, no window: `tests/run_smoke.ps1 -Headless`.

## House spawn look

`house` is the default transition: the house spawn VFX standard, `_agent-commons/reference/spawn-vfx-standard.md` (tuning block: `HOUSE` in `client/transition_styles.gd`, mirrors Tool-GameKit `engines/spawn-fx.json` "build").

## Settings

`O` opens a small settings panel: transition style (flip, plane, sparks, scatter, implode, dissolve, house; **house** by default).
It is saved to `user://settings.cfg` (Godot's per-user folder) and loads next time. `--style=<name|number>` or `VS_STYLE`
overrides it for one run; `T` cycles styles.

## Better builds (flags, off by default; eval in `handoff-log/2026-10-29-better-builds-steps-2-4.md`)

Repair (floating parts slide to the body) is on by default, `--no-repair` turns it off. `--validate` adds checks on the sampled shape (floating, short, no ground, thin, unused palette key) and
ONE retry that names the problems (the better attempt is delivered); `--ascii` puts 24x24 front/side/top silhouettes of the model's own shape in that
retry. `--plan` has the model write a part list that `server/parts.py` compiles (box, cylinder, cone, ellipsoid, capsule, torus; attach, mirror, smooth), one prompt with two examples and no router; `function f` stays as the escape hatch. `--observe` only reports the checks in `done`. Eval: `tools/run_arm.sh`, `eval_stats.py`, `blind_pairs.py`.

## Regression set

Thirteen props in `live/server/props.py` (barrel, mailbox, lamp, chest, vending, sphere, block, hollow_box, cup, arch,
mushroom, table, stairs; some exist to test the pipeline: a sealed shell must be filled solid, an open cup must stay open,
thin lamp and table legs must survive). `tests/test_props.py` checks each against `tests/golden_props.json` (fill per level,
materials present, triangle counts); regenerate the golden numbers only for a change you meant to make:
`python3 live/tools/update_golden.py`. `live/tools/gallery_check.sh` renders all 13 side by side on the Legion and compares
with `live/client/tests/baselines/gallery.png` by SSIM (`--update` to accept a new look).

## Windowless renders on Stealth (no popups, nothing on the Legion)

Godot's own `--headless` draws nothing, so renders use Xvfb with software Vulkan (lavapipe) on **Stealth**, at nice 19, with
no GPU lease taken. One-time setup, already done: the official Godot 4.7.2 Linux build at `~/live-blockout-render/godot` on
Stealth (SHA512 checked against the release's `SHA512-SUMS.txt`). Software and GPU renders differ in the last pixels, so
Stealth has its own baseline.

```bash
live/tools/gallery_check_stealth.sh              # ~50 s: render the 13-prop gallery and compare with baselines/gallery_stealth.png
live/tools/gallery_check_stealth.sh --update     # accept a new look
live/tools/stealth_render.sh out.avi --write-movie @OUT@ --fixed-fps 30 --quit-after 150 -- --smoke --style=implode   # ~1 min
```

`stealth_render.sh <out> <godot args>` syncs the client, runs Godot under Xvfb (`@OUT@` becomes the output path on Stealth)
and copies the file back. Checked 2026-10-28: gallery SSIM 1.000 on a repeat render, a 5 s implode clip renders correctly.

## Render timings (measured 2026-10-28)

Wall time from the Envy, including syncing the client, regenerating prop grids, rendering and fetching the result.

| Job | Legion (real GPU, a window flashes) | Stealth (software Vulkan, windowless, nice 19) |
|---|---|---|
| 13-prop gallery check | 33-36 s | 48 s; 55-65 s with SSAO lighting; 98 s the very first run |
| One style clip, 6 s / 180 frames (5 s / 150 on Stealth) | 16 s wall (9 s recording, 66% of real time) | 61 s wall (30 s recording, 16% of real time) |
| All six style clips (estimate, not run) | about 2 min plus ffmpeg | about 6-7 min |

Stealth is about 3x slower than the Legion GPU and does not interrupt anyone; use it for regression checks and batches, the Legion
for a quick look. Per-run numbers are appended to `~/.local/state/eta/actuals.jsonl`. Server side, the first real level takes a median 4.7 s.

## Lighting

Procedural sky with sky-sourced ambient light, a warm shadowed key light plus a cool unshadowed fill, filmic tonemap, SSAO, light
distance fog, and a bloom threshold of 1.0 so only the glowing bricks bloom. Resting bricks are seamless; a brick opens a 6% gap only
while it moves, and the skin is drawn two bricks deep so seams never show the empty inside.

## Materials

Each palette key gets a tag (stone, wood, metal, cloth, glass, emissive, default): the model's optional `mat:"..."` in `pal`, else
inferred from `emit`/`metal`/`rough`, else from the colour (`server/materials.py`). The stage grid carries `materials: {key: tag}`
next to `palette` (older clients ignore it; older servers give all-default bricks). `voxel_sweep.gdshader` maps a tag (passed per brick
as MultiMesh custom data) to roughness, metallic, grain, rim and seam AO, adds per-brick colour jitter, darkens and bevels the seams
between bricks, and multiplies the palette colour by loom textures for stone, wood, metal and cloth (`client/materials/*.png`, 256 px,
albedo + normal; rebuild with loom from `brick_mats.tx.js`). Projection is per brick face (boxes are axis aligned, so triplanar reduces to
the dominant axis) with a random offset per brick. Glass gets fresnel glint, emissive self-light below the bloom threshold.

## Two prompts, a router and repair (default since 2026-10-28)

The server keeps two warm prompts: man-made (barrels, crates, lamps: shell plus internal structure) and organic (plants, mushrooms, creatures,
characters: full rounded volumes, structural trunks and bones, no hollow bodies). `server/prompt_router.py` picks one per request from the MAIN
SUBJECT of the prompt (text before "with", "in", "holding" or a colon): keywords decide only with a margin of two, otherwise one cheap model call
answers `organic` or `manmade`. Then `server/repair.py` slides any floating part back to the body before the levels are pooled. Server start-up now keeps
4 warm Haiku processes (2 man-made, 1 organic, 1 router). `--single-prompt` turns the router and organic prompt off (the baseline for evals),
`--no-repair` turns repair off. Eval (6 props x 2 runs, criteria fixed beforehand): see `handoff-log/2026-10-28-organic-prompt-and-router.md`.

## Insides and destruction (2026-10-28)

A shape returns `"_"` for deliberate interior air; `solidify` keeps it hollow (plain sealed voids are still filled solid), so walls, heads and
ribs around it show when the prop is cut or damaged. The model marks load-bearing parts `mat:"structural"` (hoops, frames, battens), which survive
`damage()` (`server/damage.py`: `burn` chars from the top, `break` is ragged; adds charred `~` and ember `^` keys). The stage prompt teaches both,
with closed lids and caps over the hollow. Parts that lose their support fall (`settle` in `damage.py`: anything not connected face to face to the ground layer drops until it rests). Eval: 6 props x 2 runs, hollow insides on 8 of 12 (2 of 11 before). Design and open items:
`docs/superpowers/specs/2026-10-28-insides-and-destruction-design.md`; demo: `live/tools/insides_demo.py`. Protocol: `{type:"damage", grid:{n,cells,palette,materials}, amount:0..1, seed, mode:"burn"|"break", size?, glb?}` -> one `damaged` event (same grid shape, plus `tris` and a GLB frame when `glb:true`), no `done`; stateless, so any client holding a grid can use it. `amounts:[0..1, up to 64]` instead of `amount` streams one `damaged` event per amount (a burn, same seed); every event has `index` and `count`, the last ends the reply; n^3 x amounts is capped at 1,000,000 (`too_big`). Client: **X** burns the shown level 25% more each press (100% then back to intact); **C** loads 24 keyframes of a continuous burn and plays it at 12 per second (C again pauses or reverses), **[** and **]** step one keyframe. Scripted run on Stealth with a screenshot per step and a video: `live/tools/stealth_demo_burn.sh OUTDIR ["prompt"]`. Gallery: `--gallery-set=burnt` / `SET=burnt live/tools/gallery_check_stealth.sh` (own baseline).

## Showcase and real-window runs (Envy GPU)

`live/tools/envy_showcase.sh OUTDIR` (through `envy-heavy -n showcase --envy-only --`): a real server and real Godot windows on the Envy's own display
(MX250 via Vulkan; windows open for about half a minute each) film a full turn around seven props and then their burn (`--demo-turn="prompt@w,h,d"`,
Movie Maker), then render the two 13-prop galleries on that GPU and compare them with the Stealth baselines (SSIM 0.982 and 0.991: a real GPU and the
software renderer differ in the last pixels). `ONLY="potion chest"` runs just those props; `PROP_TIMEOUT` is the wall-clock limit per prop (a busy
box needs 400+). `live/tools/envy_demo_keys.sh` does the key-driven run (X, C, [ and ] as key events). The Godot 4.7.2 Linux binary lives at
`~/.cache/live-blockout-render/godot` (the same file as on Stealth). Stealth has no display, so it only renders with the software renderer.
`live/tools/legion_diag.ps1` is a read-only diagnostic for the Legion's windowed-Godot hang (starts nothing, opens no window).

## How it works

`pool.py` keeps 2 warm isolated Haiku processes (`--setting-sources "" --strict-mcp-config --disable-slash-commands
--tools "" --model claude-haiku-5-5`; plain `claude -p` loads your config and bills Opus). The model replies with
`pal({...})` and `function f(u,v,w)`. `ladder.py` samples `f` once on a 64^3 grid in a node `vm` sandbox, pools it into
levels with one rule (cells solid at 50% fill or when they hold a part thinner than 1.5 cells; a thin minority
material covering 2% of a cell wins its key), `solidify` first fills sealed interior voids so every shape is built solid (open shapes such as a cup stay open),
and `pipeline.py` builds each level with kiln and sends it over the WebSocket in `ws_server.py`: a stage event
with the voxel grid and palette, then the GLB. The client draws the grid as individual bricks (`voxel_view.gd`,
surface bricks only) and queues levels (`stage_pacer.gd`, 0.9 s each); the GLB is kept for locking to disk.

## Measured (2026-10-28, real server, warm pool, 5 props)

- Model reply until `f` is complete: 2.75-6.8 s, median about 3.0 s.
- Server work from `f` to the first level: 1.4-2.2 s (function sampling about 0.4 s, then the first kiln build).
- **First real level: median 4.7 s (range 4.3-8.6 s); 0 of 5 under 3 s.** The 3 s goal is met only by the client's
  instant block, not by the first real level. An earlier run before the block was dropped: median 6.0 s over 10 requests.
- Before the ladder (three staged scripts), stage 1 came at a median 2.6 s but stages 1 and 2 looked alike.
- Visual quality across the five props is not yet judged from the client; barrel and lamp read well in kiln previews,
  the vending machine depends on what the model writes.

## Known gaps

- Levels are voxel; kiln's `smooth` and `bevel` do nothing to them. A smoother final level needs another mesher.
- The model's function varies run to run (vending machine especially); no retry on a poor-looking result, only on a failed one.
- Hedging two requests to cut the 7-10 s model stalls is untested.
- Task 8 still to do: scripted `--demo` time-lapse video, five-prop acceptance run at the client.
- Legion renders pop a Godot window; use the Stealth route below for windowless renders.
