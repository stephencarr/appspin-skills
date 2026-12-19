import assert from "node:assert/strict";
import { execFileSync, spawnSync } from "node:child_process";
import {
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  readdirSync,
  realpathSync,
  rmSync,
  symlinkSync,
  writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import test from "node:test";

const root = join(import.meta.dirname, "..");

function fixture(t) {
  const dir = mkdtempSync(join(tmpdir(), "appspin-"));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  const home = join(dir, "home");
  const project = join(dir, "project");
  mkdirSync(home);
  mkdirSync(project);
  const env = {
    HOME: home,
    PATH: dir + ":" + process.env.PATH,
    GIT_ALLOW_PROTOCOL: "file",
    GIT_CEILING_DIRECTORIES: realpathSync(dir),
  };
  const stub = (name, script) => writeFileSync(join(dir, name), "#!/bin/bash\nset -eu\n" + script, { mode: 0o755 });
  stub("gh", '[[ "$*" == "auth status" ]]');
  stub("npx", "exit 1");

  function run(cwd = project, args = ["--plain"]) {
    const result = spawnSync("bash", [join(root, "bin/appspin-skills.sh"), ...args], {
      cwd,
      env,
      encoding: "utf8",
      timeout: 10000,
    });
    assert.ifError(result.error);
    return result;
  }
  function refuse(cwd, reason) {
    const { status, stdout } = run(cwd);
    assert.equal(status, 1, stdout);
    assert.match(stdout, /Next: fix this/);
    assert.ok(stdout.includes(reason), stdout);
  }
  function clone(branch = "main") {
    execFileSync("git", ["clone", "-q", "--no-hardlinks", "--no-checkout", root, project], { env });
    const ref = `refs/remotes/origin/${branch}`;
    execFileSync("git", ["update-ref", ref, "HEAD"], { cwd: project, env });
    execFileSync("git", ["symbolic-ref", "refs/remotes/origin/HEAD", ref], { cwd: project, env });
  }
  return { home, project, env, stub, clone, run, refuse };
}

test("refuses /, home and projects nested in a home Git repository", (t) => {
  const { home, env, refuse } = fixture(t);
  refuse("/", "home or /");
  refuse(home, "home or /");
  execFileSync("git", ["init", "-q", "-b", "main", home], { env });
  mkdirSync(join(home, "nested"));
  refuse(home, "home or /");
  refuse(join(home, "nested"), "home or /");
});

test("lists conflicting user skills without deleting them", (t) => {
  const { home, project, env, refuse } = fixture(t);
  for (const folder of [
    ".claude",
    ".codex",
    ".agents",
    ".config/agents",
    "custom claude",
    "custom codex",
    "xdg/agents",
  ]) {
    if (!folder.startsWith(".")) {
      env.CLAUDE_CONFIG_DIR = join(home, "custom claude");
      env.CODEX_HOME = join(home, "custom codex");
      env.XDG_CONFIG_HOME = join(home, "xdg");
    }
    const path = join(home, folder, "skills/appspin-review");
    mkdirSync(path, { recursive: true });
    refuse(project, path);
    assert.ok(existsSync(path));
    rmSync(path, { recursive: true });
  }
});

test("fresh folders get actionable agent instructions without writes", (t) => {
  const { run, project } = fixture(t);
  for (const args of [[], ["--plain"], ["v0.96.0", "--plain"]]) {
    const { status, stdout } = run(project, args);
    assert.equal(status, 1);
    assert.match(stdout, /not installed yet/);
    assert.match(stdout, /git init -b main/);
    assert.match(stdout, /Next: .*approval/s);
    assert.doesNotMatch(stdout, /\x1b/);
    assert.deepEqual(readdirSync(project), []);
  }
});

test("links to migration guidance instead of suggesting a push when master is the default", (t) => {
  const { clone, run } = fixture(t);
  clone("master");
  const { status, stdout } = run();
  assert.equal(status, 1);
  assert.match(stdout, /master/);
  assert.match(stdout, /Next: fix this/);
  assert.match(stdout, /MIGRATE-TO-MAIN\.md/);
  assert.doesNotMatch(stdout, /git push/);
});

test("refuses redirected writes and preserves an unreadable lock", (t) => {
  const { clone, project, home, refuse } = fixture(t);
  clone();
  for (const name of [".agents", ".claude", "skills-lock.json"]) {
    const path = join(project, name);
    symlinkSync(home, path);
    refuse(project, "symbolic link");
    rmSync(path);
  }
  const lock = join(project, "skills-lock.json");
  writeFileSync(lock, "{");
  refuse(project, "version 1");
  assert.equal(readFileSync(lock, "utf8"), "{");
  assert.deepEqual(readdirSync(home), []);
});

test("a pinned install verifies the lock before handing off to adoption", (t) => {
  const { clone, project, stub, run } = fixture(t);
  clone();
  stub("npx", 'echo "$(dirname "$0")/skills"');
  for (const name of ["appspin-personal", "appspin-retired", "appspin-other"]) {
    mkdirSync(join(project, ".agents/skills", name), { recursive: true });
  }
  stub(
    "skills",
    `
if [[ "$1" == remove ]]; then
  [[ "$*" == "remove appspin-retired --agent claude-code codex -y" ]]
  rmdir .agents/skills/appspin-retired
  exit
fi
[[ "$1" == add && "$2" == tranman/appspin-skills#v1.2.3 ]]
mkdir -p .agents/skills/appspin-delivery/scripts
echo '[[ "$1" == --check ]] && echo AGENTS.md' > .agents/skills/appspin-delivery/scripts/adopt.sh
echo '[{"name":"appspin-delivery","scope":"project","status":"installed","ref":"v1.2.3","hash":"abc"}]'
`,
  );
  const lock = join(project, "skills-lock.json");
  for (const hash of ["wrong", "abc"]) {
    writeFileSync(
      lock,
      JSON.stringify({
        version: 1,
        skills: {
          "appspin-delivery": { ref: "v1.2.3", computedHash: hash },
          "appspin-retired": { source: "tranman/appspin-skills" },
          "appspin-other": { source: "another/package" },
        },
      }),
    );
    const { status, stdout } = run(project, ["--plain", "v1.2.3"]);
    if (hash === "wrong") {
      assert.equal(status, 1);
      assert.match(stdout, /Next: fix this/);
      assert.doesNotMatch(stdout, /adoption is still pending/);
      assert.ok(existsSync(join(project, ".agents/skills/appspin-retired")));
    } else {
      assert.equal(status, 0, stdout);
      assert.match(stdout, /adoption is still pending/);
      assert.match(stdout, /AGENTS.md/);
      assert.match(stdout, /follow the Adopt section/);
      assert.deepEqual(readdirSync(join(project, ".agents/skills")).sort(), [
        "appspin-delivery",
        "appspin-other",
        "appspin-personal",
      ]);
    }
  }
});
