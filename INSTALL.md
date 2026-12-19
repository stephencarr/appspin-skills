# Set up AppSpin with a coding agent

The project is the folder the person wants to set up, not the AppSpin
repository this file comes from. Work in the project, and keep the agent
session there through installation and adoption. The installer needs Node
22.20 or later (`npx`), `bash`, `git`, and the GitHub CLI (`gh`).

## Check the project

Read the project's own agent instructions, such as its `AGENTS.md` or
`CLAUDE.md`, if it has any. Check its repository root, branch, remotes, and
working tree. The installer installs at the root of the enclosing repository,
so if the project is inside another repository, confirm which one to set up
first. Leave unrelated changes alone.

AppSpin currently supports only `main` as the default (root) branch. Feature
branches are fine. If the installer reports a different default, stop and
share [Migrate to main](MIGRATE-TO-MAIN.md) with the person. Leave branch
migration to the repository owner.

If the installer just succeeded and adoption is pending, skip to
[Adopt the project](#adopt-the-project). If the project already uses AppSpin,
follow [Install or update the package](skills/appspin-delivery/how-to.md#install-or-update-the-package)
for the upgrade checks, then use the noninteractive commands below for the
selected release.

## Install the skills

Use `--plain` for every agent run, including retries and updates in a terminal.
For the latest release, run this in the project:

```sh
npx --no-update-notifier -y github:tranman/appspin-skills --plain
```

`-y` accepts npm’s package prompt. `--plain` runs without a terminal, even
inside one. If Git needs credentials, have the person run the installer
without `--plain` in their terminal. Outside a repository, terminal mode lets
the person select a local project, clone from GitHub or create a private
repository. Confirm the project folder before continuing there.

If the person chose another release, pin it with `npx --no-update-notifier -y github:tranman/appspin-skills vX.Y.Z --plain`.

- If the installer says **not installed yet**, follow its `Next:` line. The
  person installs the GitHub CLI and signs in to it where listed. Show them
  the remaining commands, with the files a first commit adds and the
  repository name they choose. Run those commands after their approval, then
  run the installer again.
- If it says **Next: fix this**, resolve the reported issue and run the
  installer again. Get the person's approval first for anything outside the
  project, such as removing user-level copies of the skills. For other
  failures, report the blocker before proceeding.
- If the person exits without installing, stop. Only proceed when the
  installer says project adoption is pending.
- On success, leave the installed files uncommitted for the adoption branch.
  Continue even if the preview lists no files. The installer's last line asks
  the person to prompt their coding agent: you are that agent, so continue to
  [Adopt the project](#adopt-the-project).

## Adopt the project

Read `.agents/skills/appspin-delivery/SKILL.md` in the project.
Use the installed release's **Adopt** section for the rest of setup.

Before running the adoption script, compare the preview with existing hooks,
templates and agent instructions. Preserve project-specific rules and raise
any conflicts with the person before replacing files. On `main`, the script
creates an `adopt` branch. On any other branch, it writes to the current
branch, so confirm that is the intended adoption branch first.

Follow the skill through verification and review. Report the branch, what
changed, which checks passed and any remaining decisions. Approvals are the
person's: apply what the skill says an approval authorizes, including GitHub
settings, only after they give it.
