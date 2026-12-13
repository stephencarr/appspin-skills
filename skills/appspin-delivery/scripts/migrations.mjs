#!/usr/bin/env node
// Usage: migrations.mjs <migrations folder>
import { execFileSync } from "node:child_process";
import { readFileSync, existsSync } from "node:fs";
import { relative, resolve } from "node:path";

const dir = process.argv[2];
const stop = (message) => {
  console.error(`migrations: ${message}`);
  process.exit(2);
};
if (!dir || !existsSync(dir)) stop(`no migrations folder ${dir ?? ""}; name it as the step's argument`);
const git = (...a) =>
  execFileSync("git", ["-c", "core.quotePath=false", ...a], {
    encoding: "utf8",
    stdio: ["ignore", "pipe", "ignore"],
  }).trim();
let root;
try {
  root = git("rev-parse", "--show-toplevel");
} catch {
  stop("not in a git repository");
}
const folder = relative(root, resolve(dir)) || ".";
if (folder.startsWith("..")) stop(`${dir} is outside the repository`);
process.chdir(root);
let base;
for (const ref of ["origin/HEAD", "origin/main"]) {
  try {
    base = git("merge-base", "HEAD", ref);
    break;
  } catch {
    // try the next
  }
}
if (!base) stop("could not find origin's default branch to compare with");
const sql = (out) => out.split("\n").filter((f) => f.endsWith(".sql"));
const changed = (filter) =>
  sql(git("diff", "--name-only", "--no-renames", `--diff-filter=${filter}`, base, "--", folder));
const edited = new Set(changed("M"));
const files = [...changed("AM"), ...sql(git("ls-files", "--others", "--exclude-standard", "--", folder))].filter((f) =>
  existsSync(f),
);

const header = (text) => text.replace(/^\uFEFF/, "").match(/^(?:\s*--[^\n]*\n?)*/)[0];
const edits = (text) => (header(text).match(/^\s*--\s*edits:.*$/gim) ?? []).map((l) => l.trim());
const bare = (s) =>
  s
    .replace(/\(.*$/, "")
    .replace(/["`[\]]/g, "")
    .toLowerCase()
    .split(".")
    .pop();

// Whether a statement drops, deletes, changes, renames, retypes, or constrains what the file has not just created.
function removes(s, created) {
  let m = s.match(/^ALTER TABLE (?:IF EXISTS )?(?:ONLY )?(\S+) (.*)$/i);
  if (m)
    return (
      !created.has(bare(m[1])) &&
      (/(?:^|,)\s*(?:DROP|RENAME|ALTER (?:COLUMN )?\S+ (?:SET DATA TYPE|TYPE|SET NOT NULL|DROP DEFAULT)|ADD (?:CONSTRAINT|UNIQUE|PRIMARY KEY|FOREIGN KEY|CHECK|EXCLUDE)|(?:ENABLE|FORCE) ROW LEVEL SECURITY)\b/i.test(
        m[2],
      ) ||
        m[2]
          .replace(/\([^()]*\)/g, "")
          .replace(/\([^()]*\)/g, "")
          .split(",")
          .some((c) => /^\s*ADD\b.*\bNOT NULL\b/i.test(c) && !/\bDEFAULT\b/i.test(c)))
    );
  if ((m = s.match(/^(?:DELETE FROM|UPDATE(?: OR \w+)?|(?:INSERT OR )?REPLACE INTO|MERGE INTO) (?:ONLY )?(\S+)/i)))
    return !created.has(bare(m[1]));
  if ((m = s.match(/^INSERT INTO (\S+).*\bON CONFLICT\b.*\bDO UPDATE\b/i))) return !created.has(bare(m[1]));
  if ((m = s.match(/^REVOKE .*?\bON (?:TABLE )?(.+?) (?:FROM|TO)\b/i)))
    return (
      !/\bON (?:(?:FUNCTION|PROCEDURE|ROUTINE) |ALL (?:FUNCTION|PROCEDURE|ROUTINE)S\b)/i.test(s) &&
      m[1].split(",").some((t) => !created.has(bare(t.trim())))
    );
  if (
    /^WITH\b.*\b(?:DELETE FROM|UPDATE|MERGE INTO|REPLACE INTO)\b|^CREATE OR REPLACE (?:TEMP |TEMPORARY )?(?:RECURSIVE )?VIEW\b/i.test(
      s,
    )
  )
    return true;
  if ((m = s.match(/^CREATE UNIQUE INDEX .*?\bON (?:ONLY )?(\S+)/i))) return !created.has(bare(m[1]));
  if ((m = s.match(/^DROP (?:POLICY|TRIGGER|RULE) .*?\bON (?:ONLY )?(\S+)/i))) return !created.has(bare(m[1]));
  if (
    (m = s.match(/^(?:DROP TABLE (?:IF EXISTS )?|TRUNCATE (?:TABLE )?(?:ONLY )?)([^\s,]+)(?: (?:CASCADE|RESTRICT))?$/i))
  )
    return !created.has(bare(m[1]));
  return /^(?:DROP|TRUNCATE)\b|^ALTER \w+.*\b(?:RENAME|DROP)\b/i.test(s);
}

let failed = 0;
for (const f of changed("D")) {
  console.log(`${f}: deletes or renames a migration on the default branch`);
  failed++;
}
for (const f of files) {
  const text = readFileSync(f, "utf8").replace(/^\uFEFF/, "");
  if (edited.has(f)) {
    const before = edits(git("show", `${base}:${f}`));
    if (!edits(text).some((l) => !before.includes(l))) {
      console.log(`${f}: edits a migration on the default branch`);
      failed++;
    }
  }
  if (/^\s*--\s*removes:/im.test(header(text))) continue;
  const statements = text
    .replace(/'(?:[^']|'')*'|--[^\n]*|\/\*[\s\S]*?\*\/|\$(\w*)\$[\s\S]*?\$\1\$/g, (t) =>
      t[0] === "'" || t[0] === "$" ? "''" : " ",
    )
    .split(";")
    .map((s) => s.replace(/\s+/g, " ").trim());
  const created = new Set();
  for (const s of statements) {
    if (removes(s, created)) {
      console.log(`${f}: ${s}`);
      failed++;
    }
    const m = s.match(/^CREATE (?:TEMP |TEMPORARY |UNLOGGED )?TABLE (?!IF NOT EXISTS)(\S+)/i);
    if (m) created.add(bare(m[1]));
  }
}
if (failed) {
  console.log(
    `\nmigrations: a migration only adds, and one on the default branch is never edited; a file that does either opens with a comment line "-- removes: <what and why>" or "-- edits: <why>"`,
  );
  process.exit(1);
}
console.log(`migrations: ${files.length} changed file(s) only add, or say what they remove`);
