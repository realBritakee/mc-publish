# MC Publish Hub

Central release hub for the mods of Britakee Studios. A hub release holds the jars of one mod version;
the `Publish` workflow checks them and uploads them to CurseForge and Modrinth.

## Mods

<!-- mods-table:start -->
| Mod | Tag prefix | Latest release | CurseForge | Modrinth | Source |
|-----|------------|----------------|------------|----------|--------|
| Create: Lost Cities Subways | `createcities` | [1.1.3+1.20.1](../../releases/tag/createcities-v1.1.3+1.20.1) | [CurseForge](https://www.curseforge.com/projects/1585303) | [Modrinth](https://modrinth.com/project/WxbltRme) | [realBritakee/Create-Lost-Cities-Subways](https://github.com/realBritakee/Create-Lost-Cities-Subways) |
| Create City | `createcity` | - | [CurseForge](https://www.curseforge.com/projects/1588533) | - | - |
| Create City Classic | `createcityclassic` | - | - | - | - |
| [UNOFFICIAL] [TACZ] Fallout Gunpack | `fallout-gunpack` | [0.2.2+1.20.1](../../releases/tag/fallout-gunpack-v0.2.2+1.20.1) | [CurseForge](https://www.curseforge.com/projects/1413748) | [Modrinth](https://modrinth.com/project/m6m1tv5d) | [realBritakee/fallout-gunpack](https://github.com/realBritakee/fallout-gunpack) |
| Fallout Power Armor: Reforged | `fallout-power-armor-reforged` | - | [CurseForge](https://www.curseforge.com/projects/1846086) | [Modrinth](https://modrinth.com/project/6bR2kvTS) | [realBritakee/fallout-power-armor-reforged](https://github.com/realBritakee/fallout-power-armor-reforged) |
| Lost Cities Multithreaded | `lcm` | - | - | - | - |
| Small Caps Font v1.0 | `smallcaps` | - | [CurseForge](https://www.curseforge.com/projects/1083204) | - | - |
| [UNOFFICIAL] Voxy NeoForge Port | `voxy` | - | [CurseForge](https://www.curseforge.com/projects/1580671) | - | [realBritakee/voxy-neoforge](https://github.com/realBritakee/voxy-neoforge) |
| [UNOFFICIAL] Voxy WorldGen V2 | `voxyworldgen` | - | [CurseForge](https://www.curseforge.com/projects/1588540) | - | - |
<!-- mods-table:end -->

The table is rebuilt by the `README table` workflow after every release. Never edit it by hand.

## Publish a release

A mod repository's `release.yml` does the steps below for you (planned, template step 3). By hand:

1. **Name the tag** `<slug>-vX.Y.Z`, with `-beta.N`, `-alpha.N` or `-test.N` for a pre-release
   (for example `voxy-v1.2.0` or `voxy-v1.2.0-beta.1`). Three numbers are required (`v2.1` is refused).
   A mod with one branch per Minecraft version adds `+<minecraft version>` (`createcities-v1.1.3+1.20.1`), so each branch
   has its own releases; the suffix stays part of the version.
   `-test.N` is checked but never uploaded. The slug must have a file `mods/<slug>.yml`.
2. **Draft a release** in this repository with that tag and attach every jar plus `targets.json`.
3. **Write the changelog** in the release text; it becomes the changelog on both platforms.
4. **Publish the release.** The `Publish` workflow checks tag, mod file, jars and `targets.json` first
   (anything wrong stops it before any upload), then uploads one file per jar.

`targets.json` tells the hub which Minecraft versions, loaders and dependencies each jar has:

```json
{"jars": [{"file": "my-mod-1.21.1-neoforge.jar", "minecraft": ["1.21.1"], "loaders": ["neoforge"],
           "required": ["create"], "optional": ["almanac-lib"]}]}
```

Two optional extras per jar:
- A dependency whose slug differs on the two platforms: `"required": ["tacz{modrinth:SzzJttH8}{curseforge:timeless-and-classics-zero}"]`
  (the Modrinth project ID and the CurseForge slug). Write `none` for a platform that has no such project:
  `tacz{modrinth:none}{curseforge:tacz-reforged}` (the hub passes it on as `#(ignore:modrinth)`).
- `"version": "0.2.1+mc1.20.1-forge"`: the version name of that jar, for a release with several jars that should not all
  share one version. It must start with the release version (the tag's); without it the jar gets the release version.

To check a release without uploading: Actions, `Publish`, Run workflow, enter the tag, keep `dry_run` ticked.

## Add a mod

1. Create `mods/<slug>.yml`: `name`, `curseforge_id`, `modrinth_id`, `source_repo`, `upload_name` (must contain `{version}`).
   An empty ID means that platform is skipped. A mod that already has files on the platforms keeps its file names with
   the old pattern, for example `[UNOFFICIAL] [TACZ] Fallout Gunpack - v{version}`.
2. No Modrinth project yet? Put the description into this repository, then run `Create Modrinth project`
   (dry run first). It creates a draft; put the new ID into `modrinth_id`.
3. CurseForge has no create API: create the page by hand and copy its ID into `curseforge_id`.

## Secrets

`CURSEFORGE_TOKEN` and `MODRINTH_TOKEN` (scopes: create versions; for `Create Modrinth project` also create and
write projects) live only here, as repository secrets. They are never written into files.

## Tests

```
bash tests/test-hub-scripts.sh
bash tests/test-create-modrinth-project.sh
```
