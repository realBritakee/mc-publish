#!/usr/bin/env node
// Builds the table of all mods (latest release, links) from mods/*.yml and a list of hub releases.
// Usage: node .github/scripts/readme-table.js <releases.json> [README.md]
//   releases.json: output of `gh release list --json tagName,publishedAt,isPrerelease`
//   Without README.md the table is printed. With it, the text between the two markers is replaced:
//   <!-- mods-table:start -->  ...  <!-- mods-table:end -->
// MODS_DIR overrides the mods folder (used by the tests).
"use strict";
const fs = require("fs");
const path = require("path");
const { parseMod } = require("./read-mod.js");

const START = "<!-- mods-table:start -->";
const END = "<!-- mods-table:end -->";
const TAG = /^([a-z0-9]+(-[a-z0-9]+)*)-v([0-9]+\.[0-9]+\.[0-9]+(-(alpha|beta)\.[0-9]+)?(\+[0-9A-Za-z.]+)?)$/;

function latestByMod(releases) {
  const latest = {};
  for (const r of releases) {
    const m = String(r.tagName).match(TAG);
    if (!m) continue;
    const slug = m[1];
    if (!latest[slug] || String(r.publishedAt) > String(latest[slug].publishedAt)) {
      latest[slug] = { version: m[3], tag: r.tagName, publishedAt: r.publishedAt };
    }
  }
  return latest;
}

function link(label, url) {
  return `[${label}](${url})`;
}

function row(slug, mod, latest) {
  const release = latest[slug];
  const cf = mod.curseforge_id ? link("CurseForge", `https://www.curseforge.com/projects/${mod.curseforge_id}`) : "-";
  const mr = mod.modrinth_id ? link("Modrinth", `https://modrinth.com/project/${mod.modrinth_id}`) : "-";
  const src = mod.source_repo ? link(mod.source_repo, `https://github.com/${mod.source_repo}`) : "-";
  const version = release ? link(release.version, `../../releases/tag/${release.tag}`) : "-";
  return `| ${mod.name} | \`${slug}\` | ${version} | ${cf} | ${mr} | ${src} |`;
}

function buildTable(modsDir, releases) {
  const latest = latestByMod(releases);
  const slugs = fs.readdirSync(modsDir).filter((f) => f.endsWith(".yml")).map((f) => path.basename(f, ".yml")).sort();
  const lines = [
    "| Mod | Tag prefix | Latest release | CurseForge | Modrinth | Source |",
    "|-----|------------|----------------|------------|----------|--------|",
  ];
  for (const slug of slugs) {
    let mod;
    try {
      mod = parseMod(fs.readFileSync(path.join(modsDir, `${slug}.yml`), "utf8"));
    } catch (e) {
      throw new Error(`${slug}.yml: ${e.message}`);
    }
    lines.push(row(slug, mod, latest));
  }
  return lines.join("\n");
}

function replaceBetweenMarkers(text, table) {
  const a = text.indexOf(START);
  const b = text.indexOf(END);
  if (a === -1 || b === -1 || b < a) throw new Error(`README needs ${START} and ${END} (in this order)`);
  return `${text.slice(0, a + START.length)}\n${table}\n${text.slice(b)}`;
}

function main(argv) {
  if (!argv[0]) throw new Error("usage: readme-table.js <releases.json> [README.md]");
  let releases;
  try {
    releases = JSON.parse(fs.readFileSync(argv[0], "utf8"));
  } catch (e) {
    throw new Error(`${argv[0]}: ${e.message}`);
  }
  if (!Array.isArray(releases)) throw new Error(`${argv[0]} must hold a list of releases`);
  const table = buildTable(process.env.MODS_DIR || "mods", releases);
  if (!argv[1]) {
    console.log(table);
    return;
  }
  const text = fs.readFileSync(argv[1], "utf8");
  fs.writeFileSync(argv[1], replaceBetweenMarkers(text, table), "utf8");
}

try {
  main(process.argv.slice(2));
} catch (e) {
  console.error(`readme-table: ${e.message}`);
  process.exit(1);
}
