#!/usr/bin/env node
// Checks <dir>/targets.json against the jars in <dir> and prints a matrix for the workflow.
// Usage: node .github/scripts/read-targets.js <dir>   (default: dist)
// targets.json: {"jars":[{"file","minecraft":[..],"loaders":[..],"required":[..],"optional":[..]}]}
// Output (one line): {"include":[{"file","minecraft","loaders","required","optional"}, ...]}
// where minecraft, loaders, required and optional are space-separated strings (mc-publish style).
// Exits non-zero before anything is uploaded when a jar is unlisted, missing or badly described.
"use strict";
const fs = require("fs");
const path = require("path");

const LOADERS = ["fabric", "forge", "neoforge", "quilt"];
const SLUG = /^[a-z0-9][a-z0-9_-]*$/;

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

function checkJar(entry, dir, seen) {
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
    if (!SLUG.test(dep)) throw new Error(`${label}: dependency "${dep}" is not a project slug`);
  }
  return {
    file: label,
    minecraft: minecraft.join(" "),
    loaders: loaders.join(" "),
    required: required.join(" "),
    optional: optional.join(" "),
  };
}

function main(argv) {
  const dir = argv[0] || "dist";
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
  const include = data.jars.map((entry) => checkJar(entry, dir, seen));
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
