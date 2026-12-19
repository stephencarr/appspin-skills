---
name: appspin-delivery
description: "Sets up and releases a repository under the appspin delivery standard. Use whenever someone wants the standard adopted in an existing repository, a project adopted after the installer installs or updates the package, Cloudflare Workers with D1 set up as the deploy role, a backlog item drafted from a description, a commit promoted to production or released as a package's tag, a release rolled back, or a failing verify or release step fixed the standard's way, even when \"appspin\" is not named. Not for a one-off workflow, hook, or ticket outside the standard."
license: MIT
compatibility: Requires git, make, bash, node, and npx, on macOS (bash 3.2, BSD userland) or Linux; the GitHub adapters need gh signed in to GitHub. Uses the appspin-review, appspin-explore, and appspin-write skills.
---

# appspin-delivery

The standard is [standard.md](standard.md); this file says how to run each
piece. Do not improvise the standard from memory. Read the reference's
[Roles](reference.md#roles) before calling or writing an adapter, and its
[manifest](reference.md#the-manifest) before reading or writing
`delivery.json`. A project keeps `delivery.json`, `verify.steps`, and
`smoke.steps` in `.config/appspin/`, and every path in
this file to one of them is in that folder.

It uses the package's other three skills: `appspin-review` to review a branch,
`appspin-explore` to explore a running copy, and `appspin-write` for each
document a person reads.

The package is installed and updated by the installer
([the how-to](how-to.md#install-or-update-the-package)). It runs this package's
code from GitHub, so an agent harness that gates remote code will stop it; a
person runs it then. Adopt does not scaffold a web app beyond a trial's
hello-world Worker and the health endpoint the deploy role needs; say so and
stop.

## The scripts

Each lives in `<this skill's directory>/scripts/` and exits as the
[reference](reference.md#commands) says. Report their output as it is, and fix nothing unasked.

| Script                                                           | Does                                                                                                                                                                                                                                                                                                                                             | Exit codes beyond 0                                                                                                                                                                |
| ---------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `adopt.sh [--check] [repo]`                                      | writes the package's pieces, the `AGENTS.md` block, and `.config/appspin/.gitignore`, and turns the hooks on; on `main`, cuts the `adopt` branch from `origin/main` first; `--check` writes nothing and prints what adopt would write                                                                                                            | 1 a problem found, or a refusal, such as a dirty tree, 2 bad usage                                                                                                                 |
| `verify.sh [step...]`                                            | runs the project's `verify.steps` in order, by name, or only the steps named; `verify` calls it                                                                                                                                                                                                                                                  | the first failing step's code; 2 no such step; 3 no `verify.steps`                                                                                                                 |
| `migrations.mjs <folder>`                                        | an App's `migrations` verify step: fails a migration the branch adds or changes that drops, deletes, updates, renames, retypes, truncates, or constrains, unless a comment line at its top starts `-- removes:`, and an edit to one on the default branch, unless such a line the branch adds starts `-- edits:`, and any deleted or renamed one | 1 such a migration, 2 no such folder, one outside the repository, or no origin branch to compare with                                                                              |
| `smoke.sh <target>`                                              | the project's smoke: runs `smoke.steps`, each probe with its control, against an address, which it waits for, or a commit                                                                                                                                                                                                                        | 1 a check failed, 2 inconclusive or no answer, 3 no `smoke.steps` or no probes                                                                                                     |
| `serving.sh <sha> [--now]`                                       | an App's staging gate: waits until staging serves the commit, or with `--now` checks once that it still does; in GitHub Actions it gives the check jobs staging's origin and the task runner                                                                                                                                                     | 1 `--now`, and staging serves another commit or did not answer, 2 the deploy never arrived or bad usage, 3 no staging origin; a commit a later merge superseded exits 0, saying so |
| `accounts.sh`                                                    | writes the test accounts from the `ACCOUNTS_JSON` secret to the gitignored store, for a staging check's sign-in                                                                                                                                                                                                                                  | 2 a store git does not ignore, or a failed write                                                                                                                                   |
| `deploy.sh env\|account\|subdomain\|staging\|production [<sha>]` | an App's deploy, which its workflows run with the account token: the job's GitHub variables, the account, the `workers.dev` subdomain, or an environment's build and deploy                                                                                                                                                                      | 1 a step failed, 2 bad usage or no token                                                                                                                                           |
| `promote.mjs [<sha>] [--patch]`                                  | releases a commit of `main`: a Software Package as its next tag, an App by moving production to its candidate                                                                                                                                                                                                                                    | 1 refused before the release, or stopped after it, 2 bad usage or origin unreachable, 3 not set up                                                                                 |

## Adopt

Run it after every install, as the installer's last line says, and whenever
asked. The installer has run already, in the release the operator chose: never
run it again here. Each piece's file, and who owns it, is in the reference's
[Files](reference.md#files). The steps:

1. **Run the script.** `bash .agents/skills/appspin-delivery/scripts/adopt.sh`.
   It rewrites the package's pieces without asking, so move anything worth
   keeping from them into a file of the project's. When the operator is
   changing a role's tool, commit the new tool in `delivery.json` on adopt's
   branch and run the script again; then propose removing what the old tool
   left behind, found by reading the project.
2. **Understand the project:** its stack, tooling, and how they are wired, and
   where they fall short of current practice; propose improvements, never
   impose them. In a repository with no code of its own, first ask, as a
   question of its own, whether they want the [trial](#guide-a-trial) or to
   start their own project; for their own, ask what is being built.
3. **Fill every role.** Keep what the project has, and offer the reference's
   [default](reference.md#roles) for a role it lacks. A Software Package has no
   deploy role. For an App's deploy role, offer the default, Cloudflare Workers
   with D1, which follows [references/cloudflare.md](references/cloudflare.md).
   For an App's monitor role, offer the default, UptimeRobot, which follows
   [references/uptimerobot.md](references/uptimerobot.md).
   Ask for the knowledge base's repository on a first adoption. For a tool the
   package has no adapter for, name the [contract](reference.md#roles) clause it
   cannot meet and leave the role unfilled, proposing an adapter for the package
   as a backlog item.
4. **Build the process's pieces the project lacks,** minimal and for its own
   stack, each written only when missing and proposed after that:
   - the CI workflow, `.github/workflows/verify.yml`, from `assets/checks/verify.yml`;
   - the task runner's commands, from `assets/checks/Makefile`;
   - for a Node project, `engines` in `package.json` naming the same Node as
     `.nvmrc`, and `engine-strict=true` in `.npmrc`, so `npm ci` refuses
     another Node;
   - `verify.steps`, from `assets/checks/verify.steps`; a project's own secrets scan
     may stand as `secrets` when it scans history and fails on a planted key;
   - `smoke.steps`, from `assets/checks/smoke.steps`: a probe that installs a
     Software Package from the target, or a probe and a control for each of the
     reference's [four questions](reference.md#commands) for an App;
   - `delivery.json`, as the reference's [manifest](reference.md#the-manifest) says;
   - for an App, `e2e`: ask for its critical flows, write the one the operator
     names with `assets/checks/playwright.config.ts` in Playwright Test, or the project's own tool, and
     propose the rest as items with "Add an e2e test". Playwright Test goes in
     as development dependencies with the lockfile updated, and `setup`
     installs its browser after the hooks line; renaming the App's own
     command for its flows to `e2e` is proposed with its CI job;
   - for an App with staging or a monitor, a `/health` that reports `commit`
     and answers 503 when the App's database check fails, and for staging the
     `noindex` header on its responses; the staging gate arrives as
     step 7 says;
   - for an App on Cloudflare that builds absolute addresses, a proposal to build
     them from `SITE_ORIGIN`, as
     [references/cloudflare.md](references/cloudflare.md) says;
   - for an App on Cloudflare, Workers Issues on in the worker's config, as
     [references/cloudflare.md](references/cloudflare.md#productions-errors)
     says;
   - an open `explore log` item, empty, where the backlog has none;
   - where the project keeps its hooks in husky's `.husky/`,
     `sh .githooks/pre-push "$@" || exit 1` as its pre-push's first command,
     after any shebang, and `# shellcheck shell=sh` first where it has none;
   - when `secrets` is new in a project with history, a `.gitleaksignore` of
     the fixture secrets it finds, one fingerprint each.

   Formatters and staged-file hooks must skip `.agents/` and the package's
   pieces.

5. **Run the process once,** and record in the pull request's **Seen** what ran
   and what could not yet: `verify`; the hook refusing `main`, with
   `echo "refs/heads/x $(git rev-parse HEAD) refs/heads/main 0000000000000000000000000000000000000000" | sh .githooks/pre-push origin x`,
   and the same into the project's own pre-push where it keeps one; `smoke`
   against staging, or production read-only where there is none; and `e2e`, or
   the App's own command for its flows, against staging or a local copy,
   within its rules for writes. Never skip one quietly. Where the host cannot
   refuse a push to `main` itself, as on a private GitHub repository without a
   paid plan, say so: the push hook stands in, and `git push --no-verify`
   skips it.
6. **Ship it as any change.** Name the host's settings in the pull request
   body, with `Closes: none — package update`: merge commits only, the pull
   request's title and description as the merge commit's message, and each
   merged branch deleted. On the operator's `approved`, apply them without
   asking again, then open the pull request:

   ```sh
   gh api -X PATCH 'repos/{owner}/{repo}' -F allow_merge_commit=true -F allow_squash_merge=false -F allow_rebase_merge=false -F delete_branch_on_merge=true -f merge_commit_title=PR_TITLE -f merge_commit_message=PR_BODY
   ```

7. **Finish on `main`** after the merge, without being asked: run each check
   step 5 could not, and report each result; adoption is done only when they
   all pass, the staging gate's jobs on the merge commit included. A failure is
   fixed on a new branch. An App's `environments.staging` in `delivery.json`
   turns its staging gate on: adopt then writes the gate's workflow, whose
   checks promote requires. Adopt's branch has the workflow, since the first
   merge deploys staging. For an App with no
   staging, say once: "with no staging, migrations and the merged build are
   first tested on production". Promote stays the operator's.

**Adopt's boundary** is the [standard's](standard.md#adopt). Beyond the pieces
above, adopt writes `CLAUDE.md` only as a missing pointer to `AGENTS.md`. On an
update, it reads the release the project had from `main`'s lock,
`git show origin/main:skills-lock.json`, and each **Upgrade** line
since, with `git log --first-parent <had>..<installed>` in a clone of
the package. It applies each that still holds, other than `none`, and its **Seen** names each
applied and each that did not hold, or, when that lock names a branch, such as
`main`, that it could not read them. It fixes a process
piece that calls something the package removed, and leaves the rest of a process
piece the project has as it is. Everything else is a proposal in the pull
request.

## Guide a trial

A trial takes a newcomer from an empty folder once round the delivery loop,
through to production. While one runs, from its offer until its end, follow
[references/trial.md](references/trial.md).

## Draft a backlog item

When the operator describes a change and asks for an item:

1. Ask about anything you would otherwise guess, such as who it is for, what
   triggers it, or what counts as done. Draft only after the answers.
2. Draft by the sections, hints, and required fields of the
   [item template](assets/templates/item.md), and of any item form or template the
   project keeps of its own.
   Stay within the operator's words, and mark each assumption as one. Lay the
   file out as the template does, leaving out its comments, the title on the
   first line, because filing takes that line as the title, and leave out an
   optional section you do not know.
3. Start a reviewer in a fresh context, another model where one is to hand,
   with the draft, the operator's words and the forms it follows. Ask it for
   what breaks their rules, vague words, padding, and anything the operator
   never said. Fix, or drop with a reason, each finding.
4. Show the operator the draft and what the review changed. Send any change
   they ask for, beyond a word, back to the reviewer.
5. When the operator says to file it, file it with the backlog's own tool, as
   `roles.backlog` names it, such as `gh issue create` for `github-issues`, and
   give them its id.

## End a branch

If the local copy that How we work's end-of-branch step 1 runs reads a
shared database, apply no migration to it without the operator's word, since
others test against it: use the project's trial run of the migrations, if it has
one, or record in **Seen** that they were not tried.

## Promote

It checks CI, runs an App's database migrations where the manifest's `migrate`
is `true`, smokes the candidate, releases it, smokes production, and tags the
release in one run; run it only when the operator says so. Run it from the
installed skill, anywhere in the repository:

```sh
node .agents/skills/appspin-delivery/scripts/promote.mjs [<sha>] [--patch]
```

An App promotes in its `promote.yml` workflow instead, which reads the token
from the repository's secrets;
the agent starts it, as below.

A failure before the move changes nothing but what a migration did; after
it, promote prints the go-back command, or, when only the deploy tag failed,
the command that writes it. To go back, see [the how-to](how-to.md#go-back-to-an-earlier-release).

- **A Cloudflare worker's** candidate is the version the merge's deploy
  workflow uploaded for that commit, tagged with it; promote smokes the
  candidate's URL, moves traffic, and smokes the origin. The agent's session
  holds no token: after the operator's "yes", it starts the promote workflow,
  as [references/cloudflare.md](references/cloudflare.md#promote) says.
- **A Software Package,** a project with no deploy role, is released by
  promote itself: it tags the commit with the next `v<version>`, its minor
  number raised, or its patch number with `--patch`, and pushes the tag. It
  refuses a commit before the current release: a package goes back by a revert
  on `main`, released as the next version.

After an App's promote, register the monitor's check, as its reference says,
where the commit production now serves sets `roles.monitor` and no older deploy
tag's commit does, so it registers once.

## Open an incident item

When an App's promote prints `back`, or the operator says users saw an outage,
one `Incident:` item records it. The broken release is the one production went
back from, or the one serving during the outage. Use the open item for that
release's bug, or an open `Incident:` item for it, putting `Incident:` before a
bug item's title; else open one titled `Incident: production went back from <a>
to <b>` or `Incident: <what users saw>`, linking the promote run where there is
one. If the operator says the go-back was a test, or drops it without production
moving, close an item the go-back opened as won't do with that reason, or take
`Incident:` off a reused item's title. When the monitor or production's errors
suggest users were hit, ask the operator, and record an incident only on their
word.

An incident item has the [item template](assets/templates/item.md)'s sections.
Before the fix's pull request opens, fill in its **Outcome** with the operator:
what users saw, for how long, how it was noticed, and the cause, naming no one as
at fault. It closes as done when that pull request merges, or on the operator's
word when there is no fix. A follow-up beyond the fix is an item of its own.
