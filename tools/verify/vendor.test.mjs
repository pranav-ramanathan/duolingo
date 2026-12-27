import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { cpSync, mkdtempSync, rmSync, symlinkSync, unlinkSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";
import { fileURLToPath } from "node:url";

test("neither client may expose setup-pstack through an indirect alias", (t) => {
  const root = fileURLToPath(new URL("../../", import.meta.url));
  const fixture = mkdtempSync(join(tmpdir(), "pstack-links-"));
  t.after(() => rmSync(fixture, { recursive: true, force: true }));
  for (const path of ["tools/verify/vendor.mjs", "vendor", ".agents/skills", ".claude/skills"]) {
    cpSync(join(root, path), join(fixture, path), { recursive: true, verbatimSymlinks: true });
  }
  const verify = () => spawnSync(process.execPath, ["tools/verify/vendor.mjs"], {
    cwd: fixture, encoding: "utf8",
  });
  const clean = verify();
  assert.equal(clean.status, 0, clean.stderr);
  symlinkSync("vendor/pstack/skills/setup-pstack", join(fixture, "installer"), "dir");
  for (const client of [".agents", ".claude"]) {
    const alias = `${client}/skills/alias`;
    symlinkSync("../../installer", join(fixture, alias), "dir");
    const result = verify();
    assert.equal(result.status, 1, `accepted ${alias}`);
    assert.ok(result.stderr.includes(alias), result.stderr);
    unlinkSync(join(fixture, alias));
  }
});
