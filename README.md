# OKS Raid (was OKS Loot)

Loot rolls for WoW Forever (One Knight Stands) with your own roll options, a separate +1 pool per option, a roll popup for raiders and loot history per raid. See `curseforge/description.md` for the full description.

- Addon files are at the repository root; the CurseForge packager zips them as `OKSLoot` (see `.pkgmeta`).
- Release: add a `## X.Y.Z` section at the top of `CHANGELOG.md`, set `## Version` in `OKSLoot.toc`, push to `main`.
- Tests: `pip install lupa`, then `python3 test/run.py .` (mock WoW API in `test/stub.lua`, checks in `test/scenario.lua`).
