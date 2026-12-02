#!/usr/bin/env node
// Reads mods/<slug>.yml (flat "key: value" lines only) and prints key=value lines.
// Usage: node .github/scripts/read-mod.js <slug> [--for-platform curseforge|modrinth]
// Exits non-zero when the file is missing, has an unknown key, or a needed ID is empty.
"use strict";
const fs = require("fs");
const path = require("path");

const KEYS = ["name", "curseforge_id", "modrinth_id", "source_repo", "upload_name"];

function parseMod(text) {
  const mod = {};
  text.split(/\r?\n/).forEach((line, i) => {
    if (line.trim() === "" || line.trim().startsWith("#")) return;
    const m = line.match(/^([a-z_]+):[ \t]*(.*)$/);
    if (!m) throw new Error(`line ${i + 1}: expected "key: value", got "${line}"`);
    if (!KEYS.includes(m[1])) throw new Error(`line ${i + 1}: unknown key "${m[1]}"`);
    if (m[1] in mod) throw new Error(`line ${i + 1}: key "${m[1]}" appears twice`);
    mod[m[1]] = m[2].trim();
  });
  for (const key of KEYS) {
    if (!(key in mod)) throw new Error(`missing key "${key}"`);
  }
  if (mod.name === "") throw new Error('"name" is empty');
  if (!mod.upload_name.includes("{version}")) throw new Error('"upload_name" must contain {version}');
  return mod;
}

function main(argv) {
  const slug = argv[0];
  if (!slug) throw new Error("usage: read-mod.js <slug> [--for-platform curseforge|modrinth]");
  const modsDir = process.env.MODS_DIR || "mods";
  const file = path.join(modsDir, `${slug}.yml`);
  if (!fs.existsSync(file)) throw new Error(`there is no ${file}`);
  const mod = parseMod(fs.readFileSync(file, "utf8"));

  const platformIndex = argv.indexOf("--for-platform");
  if (platformIndex !== -1) {
    const platform = argv[platformIndex + 1];
    if (!["curseforge", "modrinth"].includes(platform)) throw new Error(`unknown platform "${platform}"`);
    if (mod[`${platform}_id`] === "") throw new Error(`${slug} has no ${platform}_id yet`);
  }
  for (const key of KEYS) console.log(`${key}=${mod[key]}`);
}

if (require.main === module) {
  try {
    main(process.argv.slice(2));
  } catch (e) {
    console.error(`read-mod: ${e.message}`);
    process.exit(1);
  }
}

module.exports = { parseMod };
