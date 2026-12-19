import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import { existsSync, mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

test("the package installs locally, starts its UI and refuses a global install", (t) => {
  const dir = mkdtempSync(join(tmpdir(), "appspin-pack-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const archive = execFileSync("npm", ["pack", "--silent", "--pack-destination", dir], { encoding: "utf8" }).trim();
  const pkg = join(dir, archive);
  const options = {
    cwd: dir,
    env: { HOME: dir, PATH: process.env.PATH, npm_config_cache: join(dir, "cache") },
    encoding: "utf8",
    timeout: 120000,
  };
  execFileSync("npm", ["install", "--prefix", dir, "--no-save", "--no-audit", "--no-fund", pkg], options);
  const ui = join(dir, "node_modules/appspin-skills/bin/setup.mjs");
  assert.match(execFileSync(process.execPath, [ui, "--banner", dir], options), /AppSpin/);
  const local = spawnSync(join(dir, "node_modules/.bin/appspin-skills"), ["--plain"], options);
  assert.ifError(local.error);
  assert.equal(local.status, 1, local.stderr);
  assert.match(local.stdout, /Next: fix this.*home or \//);

  const prefix = join(dir, "prefix");
  const global = spawnSync("npm", ["install", "--global", "--prefix", prefix, pkg], options);
  assert.ifError(global.error);
  assert.equal(global.status, 1, global.stderr);
  assert.match(global.stderr, /AppSpin skills are pinned per project/);
  assert.ok(!existsSync(join(prefix, "bin/appspin-skills")));
});
