#!/usr/bin/env node
// backnotprop/pstack @ 8b6f0a1f7f2bb11009816b76701f03ed5ebb56c7
import { createHash } from "node:crypto";
import { lstatSync, readdirSync, readFileSync, readlinkSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../../", import.meta.url));
const path = (file) => join(root, file);
const stat = (file) => lstatSync(path(file), { throwIfNoEntry: false });
const sha256 = (bytes) => createHash("sha256").update(bytes).digest("hex");
const manifestHash = "e2ee7599260f6a6d088996fbcc9a69981f300a12401b25a9320d27e73c2712e2";
const executables = new Set([
  "poteto-mode/scripts/watch-pr/watch-pr",
  "poteto-mode/scripts/worktree-audit.sh",
  "show-me-your-work/scripts/log.sh",
  "statechart/scripts/statechart",
  "statechart/scripts/test/java.ts",
].map((file) => `vendor/pstack/skills/${file}`));

function fail(message) {
  console.error(message);
  process.exit(1);
}

function requireDirectory(dir) {
  if (!stat(dir)?.isDirectory()) fail(`${dir}: expected a real directory`);
}

if (process.argv.length !== 2) fail("Usage: node tools/verify/vendor.mjs");
requireDirectory("vendor");
const lock = "vendor/manifest.json";
if (!stat(lock)?.isFile()) fail(`${lock}: missing or not a regular file`);
const bytes = readFileSync(path(lock));
if (sha256(bytes) !== manifestHash) fail(`${lock}: differs from the pinned manifest`);
const manifest = JSON.parse(bytes);
const files = Object.keys(manifest);
const missing = new Set(files);

function verifyTree(dir) {
  requireDirectory(dir);
  for (const entry of readdirSync(path(dir), { withFileTypes: true })) {
    const file = `${dir}/${entry.name}`;
    if (entry.isDirectory()) {
      verifyTree(file);
      continue;
    }
    if (!entry.isFile()) fail(`${file}: expected a regular file`);
    if (!missing.delete(file)) fail(`${file}: missing from the manifest`);
    if (sha256(readFileSync(path(file))) !== manifest[file]) fail(`${file}: changed`);
    const executable = Boolean(stat(file).mode & 0o100);
    if (process.platform !== "win32" && executable !== executables.has(file)) {
      fail(`${file}: executable bit changed`);
    }
  }
}

verifyTree("vendor/pstack");
if (missing.size) fail(`Missing files: ${[...missing].join(", ")}`);

// The host settings installer stays in the mirror but is never exposed as a skill.
const skills = new Set();
for (const file of files) {
  const match = /^vendor\/pstack\/skills\/([^/]+)\/SKILL\.md$/.exec(file);
  if (match && match[1] !== "setup-pstack") skills.add(match[1]);
}
for (const client of [".agents", ".claude"]) {
  requireDirectory(client);
  const dir = `${client}/skills`;
  requireDirectory(dir);
  const remaining = new Set(skills);
  for (const entry of readdirSync(path(dir), { withFileTypes: true })) {
    const name = entry.name;
    const link = `${dir}/${name}`;
    const target = entry.isSymbolicLink() ? readlinkSync(path(link)) : "";
    if (name === "setup-pstack") fail(`${link}: must stay unlinked`);
    if (remaining.delete(name)) {
      const expected = `../../vendor/pstack/skills/${name}`;
      if (target !== expected) fail(`${link}: expected a symlink to ${expected}`);
    } else if (target.includes("vendor/pstack/")) {
      fail(`${link}: unexpected pstack link`);
    }
  }
  if (remaining.size) fail(`${dir}: missing links for ${[...remaining].join(", ")}`);
}
console.log(`Verified ${files.length} pstack files and ${skills.size} skill links each in .agents and .claude.`);
