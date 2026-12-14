# Project rules for automated coding / Codex

Read README_KO.md and reference/target_ingame.webp. User target: a photoreal-looking London quarter-view tank/zombie survival game, 1080p/60 FPS on RTX 3060 + i5-10400F as an initial performance target. This repository is a proxy lab, NOT final art.

## Non-negotiable gameplay
- Small props, zombies, debris: no blocking tank collider, no speed reduction, no recoil, no snag. Measure actual traveled speed; do not compare only against a command already reduced by impact.
- Heavy cars/buses: controlled, bounded resistance; visible crush animation. Do not let the physics solver lock the tracks. Hard structures must stop the tank.
- Building damage is an outer shell only, with cumulative destruction along the frontage and immutable core depth limit. No full-volume destruction. Only designated interiors are enterable; visual roof removal must not change actual roof shading or damage state.
- 100 outdoor + 15 indoor zombie load test. Use no independent rigid bodies for normal zombies. Profile before native code.
- Real-time direct light/shadows and scene streaming are goals; don't substitute a rendered still for a playable scene.

## Immediate work
1. Import this project in installed Godot 4.6+ and run the parser/import. Fix all errors without changing the intended interaction rules. Verify collision masks and zero-motion rotation overlap checks.
2. Run F6 with crowd enabled and disabled (R before each run; Z only after reset). Capture the actual HUD, export benchmark.csv and document the engine version, renderer, resolution and hardware. A headless run verifies logic only.
3. Manually verify T03–T07 in README_KO.md. Record any failure and correct it. If unavailable, report untested, not passed.
4. Create actual gameplay camera screenshots and compare to reference/target_ingame.webp. Do not claim visual fidelity from proxy mesh screenshots. Replace assets only after prototype controls and collisions pass. Keep UV, PBR normal bake, destruction and collision structure separate.
5. Re-run tests after each modification; report actual FPS, 1% low and CPU/GPU profiling separately. Never claim a file was rendered or executed if it was not.

Do not copy third-party code without verifying the license and preserving notices. Prefer official Godot patterns and small independent systems over unvalidated plugins. Keep the original user's project unchanged until this standalone lab is verified.
