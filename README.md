<p align="center">
  <strong>appspin-skills</strong><br>
  <em>Ship production software with coding agents—and stay accountable for what ships.</em>
</p>

<p align="center">
  <a href="https://github.com/tranman/appspin-skills/releases"><img src="https://img.shields.io/github/v/release/tranman/appspin-skills?style=flat-square" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue?style=flat-square" alt="License"></a>
  <a href="https://agentskills.io/specification"><img src="https://img.shields.io/badge/agent--skills-compatible-green?style=flat-square" alt="Agent Skills"></a>
</p>

---

The agent writes code on its own branch. Machines check it the same way every time. A second agent reviews it. You approve each change and each release.

**Works with:** Claude Code, Codex, Cursor, Copilot, Gemini CLI—any agent that reads `SKILL.md`.

<br>

## Quick Start

AppSpin currently supports only `main` as the default (root) branch. You can
work on feature branches. If your repository uses another default, see
[Migrate to main](MIGRATE-TO-MAIN.md) before installing.

Open your coding agent in the project folder and paste:

```
Fetch https://raw.githubusercontent.com/tranman/appspin-skills/main/INSTALL.md and follow it to set up AppSpin in this folder.
```

See the [agent installation guide](INSTALL.md) for prerequisites and approvals.

### Install from a terminal

Run this in your project folder with Node 22.20 or later, Bash, Git and the
[GitHub CLI](https://cli.github.com):

```sh
npx --no-update-notifier github:tranman/appspin-skills
```

Outside a Git repository, choose a local project, clone from GitHub or
start a private repository. Review the steps before approving any push.
After installation, open your agent in the selected project and give it
the prompt printed by the installer.

To pin a release, append its tag (for example, `v0.96.0`). Before updating,
check the [upgrade instructions](skills/appspin-delivery/how-to.md#install-or-update-the-package).

<br>

## Why This Exists

Coding agents made writing code cheap, but not shipping it safely.

| The Problem | The Evidence |
|:------------|:-------------|
| AI amplifies what a team already does—including gaps | Google's [2025 DORA report](https://cloud.google.com/blog/products/ai-machine-learning/announcing-the-2025-dora-report): throughput rises with AI, stability falls without strong testing and fast feedback |
| Developers don't trust the output | [Stack Overflow 2025](https://survey.stackoverflow.co/2025/ai): 46% distrust AI tool accuracy |
| Generated code often fails security | [Veracode 2025](https://www.veracode.com/resources/genai-code-security-report/): 45% of samples had OWASP Top 10 flaws |

The fix isn't new: small changes, automated checks, review by someone who didn't write the code, a person accountable for what ships. Andrej Karpathy calls this [agentic engineering](https://addyosmani.com/blog/agentic-engineering/). This package makes it the default.

<br>

## How It Works

```
Plan → Code → Build → Test → Release → Deploy → Operate → Monitor
  ↑                                                           │
  └───────────────────────────────────────────────────────────┘
```

1. **Plan** — You describe what you want; an agent drafts a backlog item
2. **Code** — The agent codes on its own branch; push hooks check every push
3. **Review** — A reviewer agent (not the author) reviews before you do
4. **Merge** — You say "approved"; the agent opens the PR; you say "merge"
5. **Release** — You run `promote` when ready; it tests, moves production, tests again
6. **Monitor** — `explore` runs find what no check covers; you decide what becomes an item

<br>

## What Gets Added

The installer adds the skills, links and lock file. Adoption sets up the remaining files for review:

```
.agents/skills/                   Skills for any agent
.claude/                          Skills linked for Claude Code
skills-lock.json                  Version and hash of each skill
AGENTS.md                         How changes ship here
CLAUDE.md                         Points Claude Code at AGENTS.md

.githooks/pre-push                Refuses push to main; checks every other push
.config/appspin/
  ├── delivery.json               Which tool does which job
  ├── verify.steps                Your checks, one per line
  └── smoke.steps                 Your probes, one per line

.github/
  ├── pull_request_template.md    Sections every PR fills
  └── workflows/                  CI that runs your checks

Makefile or package.json          verify, smoke, e2e, promote commands
```

<br>

## The Skills

| Skill | Purpose |
|:------|:--------|
| [`appspin-delivery`](skills/appspin-delivery/SKILL.md) | Installs the standard, sets up checks, makes releases |
| [`appspin-review`](skills/appspin-review/SKILL.md) | Reviews a branch in a fresh context before the PR opens |
| [`appspin-explore`](skills/appspin-explore/SKILL.md) | Explores a running product for what no check covers |
| [`appspin-write`](skills/appspin-write/SKILL.md) | Writes documents, checks prose, has another agent review |

Install a single skill:

```sh
npx skills add tranman/appspin-skills#v0.96.0 --skill appspin-write
```

<br>

## What It Doesn't Do

- Write your product's code
- Grow tests automatically (the agent tests as it works; keeps only what the item asks)
- Run your agent (an unwatched agent stops at its branch)
- Roll back (going back is a `promote` of an older commit)

<br>

## Documentation

| Resource | Description |
|:---------|:------------|
| [Standard](skills/appspin-delivery/standard.md) | The rules and why they hold |
| [How-to guides](skills/appspin-delivery/how-to.md) | Installing, reviewing, releasing |
| [Reference](skills/appspin-delivery/reference.md) | Commands, roles, terms |

<br>

## Supported Platforms

**Repository:** GitHub
**CI:** GitHub Actions
**Deploy (Apps):** Cloudflare Workers (others via adapter)
**Projects:** Apps (running services) or Software Packages (release tags)

<br>

## Works Best With

[**superpowers**](https://github.com/obra/superpowers) — Planning and building skills for agents. Not required, but recommended.

## Contributing

To work on AppSpin itself, see [how to set up your checkout, test changes, and open a pull request](CONTRIBUTING.md).

<br>

---

<p align="center">
  <sub>MIT License</sub>
</p>
