# TOILET REMASTER

Original mobile squad-based tower-defense game for Android, built with Godot 4.3.

## Current milestone

- Four distinct original Roblox-inspired blocky defenders: Resonance Brawler (area damage), Prism Warden (stun), Chrono Sentinel (slow), and Drone Engineer (team support).
- Redesigned landscape HUD, unit portrait panel, touch-friendly cards, wave progress, boss health and combo feedback.
- Active skills with individual cooldowns, level upgrades, target priorities and unit synergy.
- Two routes, three difficulties, ten waves, mixed enemy types and boss encounters on waves 5 and 10.
- Perfect-wave credit bonuses and kill-streak rewards.
- Original vector art; characters use broad tower-defense archetypes and do not copy existing Roblox character models.

## Build

Godot 4.3. Android debug APKs are built by GitHub Actions on pushes to `main`. CI imports the project, smoke-tests the main scene, exports APK, stores a workflow artifact and publishes a GitHub Release.
