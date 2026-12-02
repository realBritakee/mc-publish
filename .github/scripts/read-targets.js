#!/usr/bin/env node
// Checks <dir>/targets.json against the jars in <dir> and prints a matrix for the workflow.
// Usage: node .github/scripts/read-targets.js <dir> [release version]   (dir default: dist)
// targets.json: {"jars":[{"file","minecraft":[..],"loaders":[..],"required":[..],"optional":[..],"version":".."}]}
//   "required" and "optional" hold project slugs, or a slug with its project on each platform when the
//   slug differs there: tacz{modrinth:SzzJttH8}{curseforge:timeless-and-classics-zero}
//   Use none for a platform that has no such project: tacz{modrinth:none}{curseforge:tacz-reforged}
//   "version" is optional: the version name of this jar (for example 0.2.1+mc1.20.1-forge). With the release version
//   as second argument it must start with that version. Without it the jar gets the release version.
// Output (one line): {"include":[{"file","minecraft","loaders","required","optional","version","dependencies"}, ...]}
// where minecraft, loaders, required and optional are space-separated strings (mc-publish style), version is ""
// when the jar has none, and dependencies is the mc-publish dependency list, one entry per line:
// tacz(required){modrinth:SzzJttH8}{curseforge:timeless-and-classics-zero}
// Exits non-zero before anything is uploaded when a jar is unlisted, missing or badly described.
"use strict";
const fs = require("fs");
const path = require("path");

const LOADERS = ["fabric", "forge", "neoforge", "quilt"];
const DEPENDENCY = /^[a-z0-9][a-z0-9_-]*(\{(modrinth|curseforge):[A-Za-z0-9_-]+\})*$/;
const VERSION = /^[0-9A-Za-z][0-9A-Za-z._+-]*$/;

// "tacz{modrinth:X}" + "required" -> "tacz(required){modrinth:X}" (the mc-publish order)
// "tacz{modrinth:none}{curseforge:slug}" -> "tacz(required){curseforge:slug}#(ignore:modrinth)": no such project on that platform
function dependencyLine(entry, kind) {
  const name = entry.split("{")[0];
  const kept = [];
  const ignored = [];
  for (const [, platform, id] of entry.slice(name.length).matchAll(/\{(modrinth|curseforge):([^}]+)\}/g)) {
    (id === "none" ? ignored : kept).push(id === "none" ? platform : `{${platform}:${id}}`);
  }
  if (ignored.length > 1) throw new Error(`dependency "${entry}" has no project on any platform`);
  return `${name}(${kind})${kept.join("")}${ignored.length ? `#(ignore:${ignored[0]})` : ""}`;
}

function stringList(value, label, { required }) {
  if (value === undefined && !required) return [];
  if (!Array.isArray(value) || (required && value.length === 0)) {
    throw new Error(`${label} must be ${required ? "a non-empty" : "a"} list`);
  }
  for (const item of value) {
    if (typeof item !== "string" || item.trim() === "") throw new Error(`${label} has an empty or non-text entry`);
  }
  return value;
}

function checkJar(entry, dir, seen, releaseVersion) {
  if (typeof entry.file !== "string" || entry.file === "") throw new Error("a jar entry has no file");
  const label = entry.file;
  if (path.basename(label) !== label || !label.endsWith(".jar")) throw new Error(`${label}: file must be a plain .jar name`);
  if (seen.has(label)) throw new Error(`${label}: listed twice`);
  seen.add(label);
  if (!fs.existsSync(path.join(dir, label))) throw new Error(`${label}: listed in targets.json but not in ${dir}`);

  const minecraft = stringList(entry.minecraft, `${label}: minecraft`, { required: true });
  const loaders = stringList(entry.loaders, `${label}: loaders`, { required: true });
  for (const loader of loaders) {
    if (!LOADERS.includes(loader)) throw new Error(`${label}: unknown loader "${loader}" (allowed: ${LOADERS.join(", ")})`);
  }
  const required = stringList(entry.required, `${label}: required`, { required: false });
  const optional = stringList(entry.optional, `${label}: optional`, { required: false });
  for (const dep of [...required, ...optional]) {
    if (!DEPENDENCY.test(dep)) throw new Error(`${label}: dependency "${dep}" is not a project slug (optionally with {modrinth:ID}{curseforge:slug})`);
  }
  let version = "";
  if (entry.version !== undefined) {
    version = entry.version;
    if (typeof version !== "string" || !VERSION.test(version)) throw new Error(`${label}: version "${version}" has odd characters`);
    if (releaseVersion && !version.startsWith(releaseVersion)) throw new Error(`${label}: version "${version}" must start with the release version ${releaseVersion}`);
  }
  const dependencies = [
    ...required.map((dep) => dependencyLine(dep, "required")),
    ...optional.map((dep) => dependencyLine(dep, "optional")),
  ].join("\n");
  return {
    file: label,
    minecraft: minecraft.join(" "),
    loaders: loaders.join(" "),
    required: required.join(" "),
    optional: optional.join(" "),
    version,
    dependencies,
  };
}

function main(argv) {
  const dir = argv[0] || "dist";
  const releaseVersion = argv[1] || "";
  const file = path.join(dir, "targets.json");
  if (!fs.existsSync(file)) throw new Error(`there is no ${file}`);
  let data;
  try {
    data = JSON.parse(fs.readFileSync(file, "utf8"));
  } catch (e) {
    throw new Error(`${file} is not valid JSON: ${e.message}`);
  }
  if (!data || !Array.isArray(data.jars) || data.jars.length === 0) throw new Error('"jars" must be a non-empty list');

  const seen = new Set();
  const include = data.jars.map((entry) => checkJar(entry, dir, seen, releaseVersion));
  const unlisted = fs.readdirSync(dir).filter((f) => f.endsWith(".jar") && !seen.has(f));
  if (unlisted.length > 0) throw new Error(`jars without an entry in targets.json: ${unlisted.join(", ")}`);
  console.log(JSON.stringify({ include }));
}

try {
  main(process.argv.slice(2));
} catch (e) {
  console.error(`read-targets: ${e.message}`);
  process.exit(1);
}
