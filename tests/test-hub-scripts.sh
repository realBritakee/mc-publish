#!/usr/bin/env bash
# Checks hub-tag.sh, read-mod.js and read-targets.js (and every file in mods/).
# Run from the repository root: bash tests/test-hub-scripts.sh
# Exits non-zero when any case fails.
set -uo pipefail

tag_script=".github/scripts/hub-tag.sh"
mod_script=".github/scripts/read-mod.js"
targets_script=".github/scripts/read-targets.js"
failed=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

pass() { echo "ok   $1"; }
fail() { echo "FAIL $1"; failed=1; }

tag_ok() { # tag, expected output (lines joined by space)
  local out
  if ! out=$(bash "$tag_script" "$1" 2>/dev/null | tr '\n' ' '); then fail "$1: exited with an error"; return; fi
  if [ "$out" != "$2 " ]; then fail "$1: got '$out', wanted '$2 '"; return; fi
  pass "$1"
}
tag_bad() {
  if bash "$tag_script" "$1" >/dev/null 2>&1; then fail "'$1' accepted, should be refused"; return; fi
  pass "'$1' refused"
}

# --- hub-tag.sh (uses the real mods/ folder) ---
tag_ok "voxy-v1.2.0"            "slug=voxy version=1.2.0 publish=true version_type=release"
tag_ok "voxy-v1.2.0-beta.1"     "slug=voxy version=1.2.0-beta.1 publish=true version_type=beta"
tag_ok "voxy-v1.2.0-alpha.3"    "slug=voxy version=1.2.0-alpha.3 publish=true version_type=alpha"
tag_ok "voxy-v1.2.0-test.2"     "slug=voxy version=1.2.0-test.2 publish=false version_type=none"
tag_ok "fallout-gunpack-v1.0.0" "slug=fallout-gunpack version=1.0.0 publish=true version_type=release"
tag_ok "createcities-v0.4.1"    "slug=createcities version=0.4.1 publish=true version_type=release"
tag_ok "createcities-v1.1.3+1.20.1"        "slug=createcities version=1.1.3+1.20.1 publish=true version_type=release"
tag_ok "createcities-v1.1.3-beta.2+1.21.1" "slug=createcities version=1.1.3-beta.2+1.21.1 publish=true version_type=beta"
tag_ok "createcities-v1.1.3-test.1+1.20.1" "slug=createcities version=1.1.3-test.1+1.20.1 publish=false version_type=none"
tag_bad "createcities-v1.1.3+"
tag_bad "createcities-v1.1.3+1.20.1+x"
tag_bad "createcities-v1.1.3+1 20"
tag_bad ""
tag_bad "v1.2.0"
tag_bad "voxy"
tag_bad "voxy-1.2.0"
tag_bad "voxy-v1.2"
tag_bad "voxy-v1.2.0-rc.1"
tag_bad "voxy-v1.2.0-beta"
tag_bad "voxy-v1.2.0-beta.1-x"
tag_bad "Voxy-v1.2.0"
tag_bad "nosuchmod-v1.0.0"
tag_bad "../voxy-v1.0.0"

# --- read-mod.js ---
out=$(node "$mod_script" voxy 2>&1 | tr '\n' ' ')
[ "$out" = "name=[UNOFFICIAL] Voxy NeoForge Port curseforge_id=1580671 modrinth_id= source_repo=realBritakee/voxy-neoforge upload_name=Voxy NeoForge Port {version} " ] \
  && pass "read-mod voxy" || fail "read-mod voxy: got '$out'"
node "$mod_script" voxy --for-platform curseforge >/dev/null 2>&1 && pass "voxy has a CurseForge ID" || fail "voxy CurseForge ID"
node "$mod_script" voxy --for-platform modrinth >/dev/null 2>&1 && fail "empty Modrinth ID accepted" || pass "empty Modrinth ID refused"
node "$mod_script" lcm --for-platform curseforge >/dev/null 2>&1 && fail "empty CurseForge ID accepted" || pass "empty CurseForge ID refused"
node "$mod_script" nosuchmod >/dev/null 2>&1 && fail "missing mod file accepted" || pass "missing mod file refused"
node "$mod_script" voxy --for-platform steam >/dev/null 2>&1 && fail "unknown platform accepted" || pass "unknown platform refused"

mkdir "$tmp/mods"
good=$'name: Good\ncurseforge_id: 1\nmodrinth_id: abc\nsource_repo: a/b\nupload_name: Good {version}'
bad_mod() { # name, file content
  printf '%s\n' "$2" > "$tmp/mods/$1.yml"
  if MODS_DIR="$tmp/mods" node "$mod_script" "$1" >/dev/null 2>&1; then fail "mod file '$1' accepted"; else pass "mod file '$1' refused"; fi
}
printf '%s\n' "$good" > "$tmp/mods/good.yml"
MODS_DIR="$tmp/mods" node "$mod_script" good --for-platform modrinth >/dev/null 2>&1 && pass "complete mod file" || fail "complete mod file"
bad_mod unknownkey "$good"$'\nextra: 1'
bad_mod missingkey "${good/source_repo: a\/b/}"
bad_mod noversion "${good/ {version\}/}"
bad_mod dupkey "$good"$'\nname: Again'
bad_mod garbage "this is not yaml"
bad_mod emptyname "${good/name: Good/name: }"

# every real mod file must parse, and its slug must be a valid tag slug
for f in mods/*.yml; do
  slug=$(basename "$f" .yml)
  if node "$mod_script" "$slug" >/dev/null 2>&1 && bash "$tag_script" "$slug-v1.0.0" >/dev/null 2>&1; then
    pass "mods/$slug.yml valid"
  else
    fail "mods/$slug.yml invalid"
  fi
done

# --- read-targets.js ---
newdir() { rm -rf "$tmp/d"; mkdir "$tmp/d"; for j in "$@"; do : > "$tmp/d/$j"; done; }
targets_ok() { # description, expected output
  local out
  if ! out=$(node "$targets_script" "$tmp/d" ${RV:-} 2>&1); then fail "$1: $out"; return; fi
  if [ "$out" != "$2" ]; then fail "$1: got '$out'"; return; fi
  pass "$1"
}
targets_bad() { # description
  if node "$targets_script" "$tmp/d" ${RV:-} >/dev/null 2>&1; then fail "$1: accepted"; return; fi
  pass "$1 refused"
}

newdir a.jar
echo '{"jars":[{"file":"a.jar","minecraft":["1.21.1"],"loaders":["neoforge"]}]}' > "$tmp/d/targets.json"
targets_ok "one jar" '{"include":[{"file":"a.jar","minecraft":"1.21.1","loaders":"neoforge","required":"","optional":"","version":"","dependencies":""}]}'

newdir a.jar b.jar
echo '{"jars":[{"file":"a.jar","minecraft":["1.21.1","1.21.4"],"loaders":["neoforge","fabric"],"required":["create"],"optional":["almanac-lib"]},{"file":"b.jar","minecraft":["1.20.1"],"loaders":["forge"]}]}' > "$tmp/d/targets.json"
targets_ok "two jars" '{"include":[{"file":"a.jar","minecraft":"1.21.1 1.21.4","loaders":"neoforge fabric","required":"create","optional":"almanac-lib","version":"","dependencies":"create(required)\nalmanac-lib(optional)"},{"file":"b.jar","minecraft":"1.20.1","loaders":"forge","required":"","optional":"","version":"","dependencies":""}]}'

newdir a.jar
targets_bad "no targets.json"
echo 'not json' > "$tmp/d/targets.json";                                                          targets_bad "invalid JSON"
echo '{"jars":[]}' > "$tmp/d/targets.json";                                                       targets_bad "empty jar list"
echo '{"jars":[{"file":"b.jar","minecraft":["1.21.1"],"loaders":["neoforge"]}]}' > "$tmp/d/targets.json"; targets_bad "listed jar missing"
echo '{"jars":[{"file":"a.jar","minecraft":["1.21.1"],"loaders":["neoforge"]}]}' > "$tmp/d/targets.json"
: > "$tmp/d/extra.jar";                                                                           targets_bad "jar without an entry"
rm "$tmp/d/extra.jar"
echo '{"jars":[{"file":"a.jar","minecraft":[],"loaders":["neoforge"]}]}' > "$tmp/d/targets.json";   targets_bad "empty minecraft list"
echo '{"jars":[{"file":"a.jar","minecraft":["1.21.1"],"loaders":["bukkit"]}]}' > "$tmp/d/targets.json"; targets_bad "unknown loader"
echo '{"jars":[{"file":"a.jar","minecraft":["1.21.1"],"loaders":["forge"],"required":["Bad Name"]}]}' > "$tmp/d/targets.json"; targets_bad "bad dependency slug"
echo '{"jars":[{"file":"a.jar","minecraft":["1.21.1"],"loaders":["forge"]},{"file":"a.jar","minecraft":["1.21.1"],"loaders":["forge"]}]}' > "$tmp/d/targets.json"; targets_bad "jar listed twice"
echo '{"jars":[{"file":"../a.jar","minecraft":["1.21.1"],"loaders":["forge"]}]}' > "$tmp/d/targets.json"; targets_bad "path in file name"

# dependency with a project per platform, version per jar
echo '{"jars":[{"file":"a.jar","minecraft":["1.20.1"],"loaders":["forge"],"required":["tacz{modrinth:SzzJttH8}{curseforge:timeless-and-classics-zero}"],"version":"0.2.1+mc1.20.1-forge"}]}' > "$tmp/d/targets.json"
tacz_out='{"include":[{"file":"a.jar","minecraft":"1.20.1","loaders":"forge","required":"tacz{modrinth:SzzJttH8}{curseforge:timeless-and-classics-zero}","optional":"","version":"0.2.1+mc1.20.1-forge","dependencies":"tacz(required){modrinth:SzzJttH8}{curseforge:timeless-and-classics-zero}"}]}'
targets_ok "dependency per platform and jar version" "$tacz_out"
RV=0.2.1 targets_ok "jar version starts with the release version" "$tacz_out"
RV=0.3.0 targets_bad "jar version differs from the release version"
echo '{"jars":[{"file":"a.jar","minecraft":["1.20.1"],"loaders":["forge"],"version":"bad version"}]}' > "$tmp/d/targets.json"; targets_bad "version with a space"
echo '{"jars":[{"file":"a.jar","minecraft":["1.20.1"],"loaders":["forge"],"version":5}]}' > "$tmp/d/targets.json"; targets_bad "version is not text"
echo '{"jars":[{"file":"a.jar","minecraft":["1.20.1"],"loaders":["forge"],"required":["tacz{github:x}"]}]}' > "$tmp/d/targets.json"; targets_bad "unknown platform in a dependency"
echo '{"jars":[{"file":"a.jar","minecraft":["1.20.1"],"loaders":["forge"],"required":["tacz{modrinth:}"]}]}' > "$tmp/d/targets.json"; targets_bad "empty platform id in a dependency"
echo '{"jars":[{"file":"a.jar","minecraft":["1.20.1"],"loaders":["forge"],"required":["tacz{modrinth:none}{curseforge:tacz-reforged}"],"optional":["jei{curseforge:none}{modrinth:u6dRKJwZ}"]}]}' > "$tmp/d/targets.json"
targets_ok "none: no project on one platform" '{"include":[{"file":"a.jar","minecraft":"1.20.1","loaders":"forge","required":"tacz{modrinth:none}{curseforge:tacz-reforged}","optional":"jei{curseforge:none}{modrinth:u6dRKJwZ}","version":"","dependencies":"tacz(required){curseforge:tacz-reforged}#(ignore:modrinth)\njei(optional){modrinth:u6dRKJwZ}#(ignore:curseforge)"}]}'
echo '{"jars":[{"file":"a.jar","minecraft":["1.20.1"],"loaders":["forge"],"required":["tacz{modrinth:none}{curseforge:none}"]}]}' > "$tmp/d/targets.json"; targets_bad "none on both platforms"

# --- readme-table.js ---
table_script=".github/scripts/readme-table.js"
mkdir "$tmp/tm"
printf '%s\n' $'name: Alpha Mod\ncurseforge_id: 11\nmodrinth_id: abc\nsource_repo: o/alpha\nupload_name: Alpha {version}' > "$tmp/tm/alpha.yml"
printf '%s\n' $'name: Alpha Two\ncurseforge_id:\nmodrinth_id:\nsource_repo:\nupload_name: Two {version}' > "$tmp/tm/alpha-two.yml"
echo '[{"tagName":"alpha-v1.0.0","publishedAt":"2026-01-01T00:00:00Z"},{"tagName":"alpha-v1.1.0","publishedAt":"2026-02-01T00:00:00Z"},{"tagName":"alpha-two-v9.0.0","publishedAt":"2025-01-01T00:00:00Z"},{"tagName":"alpha-v2.0.0-test.1","publishedAt":"2026-03-01T00:00:00Z"},{"tagName":"junk","publishedAt":"2026-04-01T00:00:00Z"}]' > "$tmp/rel.json"
out=$(MODS_DIR="$tmp/tm" node "$table_script" "$tmp/rel.json" 2>&1)
echo "$out" | grep -qF '| Alpha Mod | `alpha` | [1.1.0](../../releases/tag/alpha-v1.1.0) | [CurseForge](https://www.curseforge.com/projects/11) | [Modrinth](https://modrinth.com/project/abc) | [o/alpha](https://github.com/o/alpha) |' \
  && pass "table: newest release, links" || fail "table row alpha: $out"
echo "$out" | grep -qF '| Alpha Two | `alpha-two` | [9.0.0](../../releases/tag/alpha-two-v9.0.0) | - | - | - |' \
  && pass "table: slug prefix not mixed up, empty IDs show -" || fail "table row alpha-two: $out"
printf 'top\n<!-- mods-table:start -->\nold\n<!-- mods-table:end -->\nbottom\n' > "$tmp/R.md"
MODS_DIR="$tmp/tm" node "$table_script" "$tmp/rel.json" "$tmp/R.md" >/dev/null 2>&1
{ head -1 "$tmp/R.md" | grep -q '^top$' && grep -q '^| Alpha Mod' "$tmp/R.md" && ! grep -q '^old$' "$tmp/R.md" && tail -1 "$tmp/R.md" | grep -q '^bottom$'; } \
  && pass "table: README updated between markers" || fail "table: README update"
before=$(cat "$tmp/R.md"); MODS_DIR="$tmp/tm" node "$table_script" "$tmp/rel.json" "$tmp/R.md" >/dev/null 2>&1
[ "$before" = "$(cat "$tmp/R.md")" ] && pass "table: second run changes nothing" || fail "table: not stable"
printf 'no markers\n' > "$tmp/N.md"
MODS_DIR="$tmp/tm" node "$table_script" "$tmp/rel.json" "$tmp/N.md" >/dev/null 2>&1 && fail "README without markers accepted" || pass "README without markers refused"
echo 'not json' > "$tmp/bad.json"
MODS_DIR="$tmp/tm" node "$table_script" "$tmp/bad.json" >/dev/null 2>&1 && fail "bad releases file accepted" || pass "bad releases file refused"
node "$table_script" "$tmp/rel.json" >/dev/null 2>&1 && pass "table works on the real mods/" || fail "table on real mods/"

if [ "$failed" -ne 0 ]; then echo "SOME TESTS FAILED"; exit 1; fi
echo "ALL TESTS PASSED"
