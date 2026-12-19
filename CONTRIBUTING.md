# Contributing to AppSpin

You can work on AppSpin without installing it into your own project. These
guidelines apply to this repository. The [delivery standard](skills/appspin-delivery/standard.md)
describes the workflow AppSpin offers its users.

## Get started

On macOS or Linux, you need Git, Bash, and Node.js 22.20 or later with npm and npx.
The smoke test needs access to the npm registry.

Fork the repository. Clone your fork. Create a branch from the `main` branch.
Run these commands from your checkout to check your setup.

```sh
npm install --no-package-lock
npm run verify
npm run smoke
```

Both checks should pass without GitHub credentials.

## Make a change

For installation and agent output, edit the `bin/appspin-skills.sh` script.
For terminal menus, edit the `bin/setup.mjs` module.

The `skills/` directory holds each skill and its supporting files. Changes to
templates in the `skills/appspin-delivery/assets/` directory can affect every
project that adopts a release.

Use the smallest change that solves the problem. Explain new dependencies,
especially ones the installer fetches on every fresh installation. Keep Bash
compatible with the version macOS includes. Use a one-line comment only when
the code would otherwise look wrong.

## Test the change

Keep regression tests for installer safeguards, data loss risks, and behaviour
that agents rely on. Check outcomes, such as preserving a user's files when
installation stops. Avoid assertions about exact terminal formatting.

- `npm test` runs the Node test suite in temporary folders with local substitutes
  for external services.
- `npm run verify` runs the test suite and checks the syntax and formatting of
  the installer and tests.
- `npm run smoke` packs this checkout, runs the packaged command in a temporary
  project, and checks that npm refuses a global install.

After your change, rerun `npm run verify` and `npm run smoke`. Both should pass.

For skill changes, ask your agent to follow the edited skill’s `SKILL.md` file
in your checkout. A full install fetches the selected release from GitHub, so
it won’t exercise your edits. For example, if you change a writing rule,
check that the agent flags a sample sentence that breaks it.

### Try the terminal menus

After installing dependencies, run this example from your checkout in Bash or Zsh.
If you have user-level AppSpin skills, the installer stops before the menu.
Check that the warning names your copies. Leave them in place.

When the menu appears, check that you can read every option in a narrow window.
Use the arrow keys to select **Exit without installing**. Press Enter.
The installer should leave the temporary folder empty so `rmdir` succeeds.

```sh
installer="$PWD/bin/appspin-skills.sh"
project=$(mktemp -d)
(cd "$project" && bash "$installer")
rmdir "$project"
```

## Open a pull request

Describe the problem, the design, and any trade-offs. If there’s an issue,
link it. Include an **Upgrade** line for existing projects, a **Seen** section
with commands and results, and a **Review** section with findings and
outstanding questions.

Distinguish simulated interactions from live checks. Remove credentials,
private paths, and private repository names from examples and screenshots.
