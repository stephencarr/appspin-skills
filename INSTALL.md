# Set up AppSpin with a coding agent

Work in the folder the person wants to set up. Keep the agent session there
through installation and adoption.

## Check the folder

Read the project's instructions and check the repository root, branch, remotes
and working tree. If the folder is inside another repository, confirm the
target first. The installer works at the repository root. Leave unrelated
changes alone.

If the installer just succeeded and adoption is pending, skip to
[Adopt the project](#adopt-the-project). If the project already uses AppSpin,
follow [Install or update the package](skills/appspin-delivery/how-to.md#install-or-update-the-package)
before updating. Respect the person's choice of release.

## Install the skills

For a first install, run this in the target folder:

```sh
npx github:tranman/appspin-skills
```

- If the installer says **not installed yet**, walk the person through the
  prerequisites it lists. They install and sign in to the GitHub CLI. Show
  the remaining commands, including any files to commit and the repository
  name they choose. Get their approval before running those commands, then
  retry the installer.
- If it says **Next: fix this**, resolve the reported issue and retry.
  For other failures, report the blocker before proceeding.
- On success, leave the installed files uncommitted for the adoption branch.
  Continue even if the preview lists no files.

## Adopt the project

Read `.agents/skills/appspin-delivery/SKILL.md` in the target repository.
Use the installed release's **Adopt** section for the rest of setup.

Before running the adoption script, compare the preview with existing hooks,
templates and agent instructions. Preserve project-specific rules and raise
any conflicts with the person before replacing files. On a branch other than
`main`, the script works on the current branch. Confirm it is the intended
adoption branch before writing there.

Follow the skill through verification and review. Report the branch, what
changed, which checks passed and any remaining decisions. Leave approvals,
including changes to GitHub settings, to the person as the skill describes.
