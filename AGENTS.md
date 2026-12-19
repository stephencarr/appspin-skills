# Working on AppSpin

Read [CONTRIBUTING.md](CONTRIBUTING.md) before editing. This repository builds
the installer and skills. The instructions in `skills/` describe how the product
works in other projects.

- Run the installer only in a disposable project. Use `--plain` for automation.
- Keep regression tests for installer safeguards and the agent output contract.
  Use temporary homes and local fixtures. Never create or push GitHub repositories
  in tests.
- Run `npm run verify` and `npm run smoke` before submitting code changes.
  Report what ran, what changed and anything you could not verify.
- Leave publishing, releases and changes to repository settings to maintainers.
