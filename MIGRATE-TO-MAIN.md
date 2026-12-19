# Migrate to `main`

AppSpin currently supports only `main` as the default (root) branch. Adoption,
pull requests, and releases use `origin/main` as their starting point. You can
still work on feature branches.

The installer stops before changing any branches. Agree on the migration
with the repository owner and tell collaborators when it will happen.

## Check the repository first

Check the default branch on GitHub and run these commands in your clone.

```sh
git status
git branch -avv
```

Save any local work before switching branches. Check workflows, deployment
settings, and scripts for references to the old branch. A rename can close
pull requests **from** that branch, and raw URLs and GitHub Actions references
may need updating.

## Set the default on GitHub

- **GitHub already uses `main`.** Skip to updating your clone. Its record of
  the default branch can be out of date.
- **Both branches exist.** Ask the maintainer to compare their histories and
  reconcile any differences before [changing the default branch](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-branches-in-your-repository/changing-the-default-branch)
  to `main`. Keep both branches until the team has verified the change.
- **There is no `main` branch.** A repository administrator can open the
  branch picker, choose **View all branches**, then **Rename branch** next to
  the default branch. Enter `main` and review GitHub’s warnings before confirming.
  See [GitHub’s guide to renaming a branch](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-branches-in-your-repository/renaming-a-branch).

## Update each clone

If GitHub renamed `master` to `main` and your local branch is still called
`master`, run `git branch -m master main`. Substitute the old name if it
differs. Skip the rename if local `main` already exists. Never overwrite a
branch to resolve a name conflict.

```sh
git fetch origin
git remote set-head origin --auto
git switch main
git branch --set-upstream-to=origin/main main
git status
```

Check that `origin/HEAD` now points to `origin/main` and your local `main`
is up to date. If the histories differ, resolve that with the maintainer
before rerunning the installer. Verify that checks and deployments still run.

## Starting from a local repository with no published branches

If the current branch is the intended starting point and no local `main`
exists, rename it with `git branch -m main`. Review what will be published,
make a first commit if needed, then rerun the installer. An empty GitHub
repository needs its first push from a local branch that has a commit.
