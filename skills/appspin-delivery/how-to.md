# How-to guides

This page gives your steps, the operator's, in a project that uses the
[appspin delivery standard](standard.md). They are what you do by hand, what you
decide, and what to do when a release goes wrong. Your agent does the rest. The
[reference](reference.md#terms) defines the terms the steps use.

- [Install or update the package](#install-or-update-the-package)
- [Adopt a project](#adopt-a-project)
- [Set up Cloudflare](#set-up-cloudflare)
- [Migrate a database](#migrate-a-database)
- [Fix a migration](#fix-a-migration)
- [Set up a clone](#set-up-a-clone)
- [Write a backlog item](#write-a-backlog-item)
- [Review a branch](#review-a-branch)
- [Ship several items in one pull request](#ship-several-items-in-one-pull-request)
- [Make a release](#make-a-release)
- [Go back to an earlier release](#go-back-to-an-earlier-release)

## Install or update the package

Before an update, read each **Upgrade** line from the releases after yours,
with `git log --first-parent <the tag you had>..<the newest tag>` in any clone
of the package. Some lines ask for a change before the update: make those, and
adopt applies the rest. If you are not ready for a release, pin the release
before it. Then run the installer from an agent session, such as with `!` in Claude Code:
`npx github:tranman/appspin-skills` for the latest release, or
`npx github:tranman/appspin-skills vX.Y.Z` to pin one.

If it says `not installed yet`, it lists what the folder needs. Two steps can be
yours: installing GitHub's command-line tool `gh`, and signing in with
`gh auth login`. Do those yourself and say "yes" to the rest. The agent then
runs them and the installer again.

If the installer's last line starts `Next: fix this`, fix what it names, then run
the installer again. Leave what the installer wrote uncommitted, since adopt's
branch carries it.

## Adopt a project

The agent starts adopt after an install. Ask for it yourself if you ran the
installer outside an agent session, or after you change a setting or a role's
tool in `delivery.json`; for a tool, name the new one. Without an agent,
`bash .agents/skills/appspin-delivery/scripts/adopt.sh` writes the package's
pieces and cuts adopt's branch. The rest of adopt needs an agent. You review
adopt's branch as in [Review a branch](#review-a-branch). Your "approved" also
authorizes the host settings its pull request names: merge commits only, the
pull request's title and description as the merge commit's message, and each
merged branch deleted.

If your tests sign in, set the `DELIVERY_ACCOUNTS` repository secret to the
content of your test-account store before the staging workflow first runs. The
store is `.config/appspin/accounts.json`, unless the `accounts.store` key names
another file.

## Set up Cloudflare

An App on Cloudflare Workers deploys through two of the package's GitHub
Actions workflows, with one Cloudflare token kept as a secret of the
repository. A new App's first merge creates its two workers, `<app>` and
`<app>-staging`, and any database they bind. You take these steps once per App,
and the agent does the rest. Steps 6 and 7, once per machine, make a read-only
token so scheduled explore runs on production can list its errors.

1. If you have no Cloudflare account, create one. Expected: you can sign in to
   the Cloudflare dashboard.
2. Open the link the agent gives you. It opens the **API Tokens** page with the
   token's name filled in. It also fills in three permissions: Workers Scripts
   and D1, each to edit, and Account Settings to read. Expected: the form shows
   them.
3. For a new App, keep **Entire Account**, since its workers do not exist yet;
   for an App already on Workers, pick its workers. Create the token. Expected:
   Cloudflare shows the token once.
4. In a terminal of your own, not the agent's, at the repository's folder, run
   `gh secret set CLOUDFLARE_API_TOKEN` and paste the token at its prompt. When
   the agent runs it, Claude Code's `!` included, gh stores an empty secret.
   Never paste the token into the agent's chat: it can deploy the App's workers,
   or for a new App every worker in the account, and reach every database in the
   account. Expected: `gh secret list` names `CLOUDFLARE_API_TOKEN`, and the
   agent goes on with adopt.
5. If the App's build or its migrations read variables or secrets, such as a
   public key or a database's address, set each in the repository's
   `staging` and `production` environments, under **Settings**,
   **Environments**, never as a repository secret, which both environments'
   jobs read. Expected: each environment lists them.
6. If you want scheduled explore runs on production to list its errors, and
   the machine that runs them has no `~/.appspin/cloudflare-observability` file
   yet, make a second token on the **API Tokens** page. Name it something like
   `appspin explore read-only`, and give it two permissions: Workers
   Observability and Account Settings, each to read. Under **Account
   Resources**, pick only the App's account: the runs refuse a token that
   reaches several. The token reads errors and finds the account, and cannot
   deploy. Expected: Cloudflare shows the token once.
7. In a terminal of your own, not the agent's, on the machine that runs the
   scheduled explore runs, run the command below. Then paste the token and
   press Enter; nothing echoes. The command keeps the token out of the agent's
   chat, in a file only you can read.

   ```sh
   read -rs t && [ -n "$t" ] && mkdir -p ~/.appspin && install -m 600 /dev/null ~/.appspin/cloudflare-observability && printf '%s\n' "$t" > ~/.appspin/cloudflare-observability && unset t
   ```

   Expected: `ls -l ~/.appspin/cloudflare-observability` shows `-rw-------`
   and a size other than 0.

## Migrate a database

For an App on Workers with a D1 or Supabase database, the agent sets up its
migrations, as the Cloudflare reference's
[Migrations](references/cloudflare.md#migrations) says. Then each merge's deploy
runs them on staging, where the App has staging. Promote runs them on
production before the candidate's `smoke`, and skips them for a commit older
than a release or than production's. Your part is any secret they read, set as step 5 of
[Set up Cloudflare](#set-up-cloudflare) says. For Supabase, that is the
`DATABASE_URL` secret in the `staging` and `production` environments, each
environment's address on Supabase's session pooler, port 5432. The direct address needs IPv6,
which many hosts lack. A migration only adds, as the
[standard](standard.md#database-migrations) says, until a later item removes or
constrains what it added.

### Remove or constrain a column or table

A migration that removes, renames, or retypes something, or adds a constraint,
comes in a later item than the code change, once production's code no longer
needs what the database will lose or refuse. A rename or a type change is an
addition, then a removal: add the new column, move the code and the data to it,
and remove the old column later.

Once the later item's migration has run on production, do not go back past the
first item's release: an older build still uses what the migration removed, or
writes what it refuses.

1. In one item, change the code so it no longer reads or writes what you
   remove, or always writes what the new constraint requires. Expected: the
   item's pull request merges.
2. Promote it. Expected: promote prints `production now serves <id>`.
3. In a later item, the agent writes the migration. A comment line at its top
   starts `-- removes:`, then says what it removes and why, such as
   `-- removes: users.email, unused since #12`. `verify`'s `migrations` check
   reads only that start; review shows you the whole file.
   Expected: `make verify` prints
   `migrations: 1 changed file(s) only add, or say what they remove`, and
   review asks for your call on the file.
4. In that item's pull request, name the first item's release in its
   **Design**, as its `deploy/production/` tag. Expected: the **Design** names
   the tag.

## Fix a migration

To fix a migration already on `main`, the agent edits the file and adds a
comment line at its top that starts `-- edits:` and says why; review asks for
your call on it. If a migration that adds ran and is wrong, the agent adds a new
one instead, as the Cloudflare reference's
[Fix a migration](references/cloudflare.md#fix-a-migration) says.

1. If promote refused with `the migration failed.`, the file usually meets data
   that staging lacks. Fix that data by hand, or have the agent change the file
   so that it runs and makes the same change. Expected: the next promote's
   `migrate` line passes.
2. If a migration damaged production's data or removed the wrong thing, go
   back to the release before it, as in
   [Go back to an earlier release](#go-back-to-an-earlier-release), then restore
   production's database, and staging's, to a time before the migration ran:
   `npx wrangler d1 time-travel restore DB --timestamp=<time>`, or Supabase's
   dashboard. A restore loses every later write, and the database no longer
   records the file as run. Before you promote again, have the agent change the
   file so that it makes only the change the code on `main` needs, with an
   `-- edits:` line. Expected: what the migration damaged or removed is back as
   it was.

## Set up a clone

After cloning an adopted repository, run `setup` once with the task runner, such
as `make setup`: it turns on the push hook, which runs `verify` on each push.

## Write a backlog item

Tell the agent in a sentence or two what should be true and why, and ask for
an item. It asks what it would otherwise guess, has a fresh reviewer check the
draft, and shows it to you. Say "file it" when it reads right.

## Review a branch

The agent reviews each branch in rounds, then gives you the compare link and the
draft pull request body. The body's **Review** section records each finding and
what became of it. Overturn any outcome you disagree with, and answer when the
agent asks whether another round runs. Saying "approved" names the commit at the
top of the branch and opens the pull request; a later push reopens review. Say
"merge" once the checks pass and, where your team has one, a second person has
approved; the agent then merges it.

## Ship several items in one pull request

Ask for the items as one batch, such as "Build #12, #14, and #15 as one batch",
and review the whole branch as in [Review a branch](#review-a-branch). To turn
off the review of each item as it is built, add a line such as "Review a batch
only as a whole." to your `AGENTS.md` file, outside the package's section.

## Make a release

A release moves production to the newest commit on `main`, once that commit
passes its checks. Continuous integration (CI) checks the commit. Then `smoke`,
the check that a running copy is up and working, checks the candidate: the build
or commit that production can move to. For a Software Package, production is its
highest release tag, and promote tags the next one: the minor number raised by
one, or the patch number with `make promote ARGS=--patch`.

You decide when to release. For an App, say "yes" to the agent: it starts the
promote workflow, which reads the token from the repository's secrets, and
reports each line. For a Software Package, run the task runner's `promote`
command, such as `make promote`, or ask the agent to. Either way, it runs only
when you say so; the steps below call that running `promote`.

1. Run `promote`. Expected: one line per check and its result. For an App, the
   `migrate` command's output under its line when promote runs it, then the
   deploy tag promote wrote, then `production now serves <id>`. For a Software
   Package, `released v<version>`.

2. If promote prints `stopped after the move:`, or for a Software Package
   `stopped after the release:`, read the output under it for the
   cause. Expected: for an App, production stays where the move left it; for a
   Software Package, the tag stays on origin.
3. If the cause is in the product, or you cannot name it, run the go-back
   command promote printed. For a Software Package, that is a revert on `main`,
   released as the next version. If promote printed that there is no release to go
   back to, fix forward instead, as in step 5. Expected: production serves the
   release that command names.
4. If the cause is outside the check and the product, such as the host's error
   page, record it as a comment on the commit. Then run `promote <sha>` with the
   commit promote moved to. Expected: `smoke` on production, then the tag. A
   Software Package skips this step: its release stands, so revert as in step 3
   or fix forward as in step 5.
5. If the cause is in the product or the check, fix it on a branch. Expected: a
   pull request that carries the fix.

## Go back to an earlier release

Go back when a release breaks production. For an App, going back promotes an
older commit, which you name by its hash, `<sha>`, through the agent as in
[Make a release](#make-a-release). A Software Package's release tag never
moves, so it goes back by a revert on `main`, released as the next version.
While the revert is in review, anyone who needs the earlier release pins its
tag, as in [Install or update the package](#install-or-update-the-package).

For an App:

1. Find the commit to go back to. If promote printed a go-back command, use its
   `<sha>`. Otherwise, list the deploy tags, newest last:

   ```sh
   git fetch origin 'refs/tags/deploy/production/*:refs/tags/deploy/production/*'
   git tag -l -n5 'deploy/production/*'
   ```

   Expected: each tag's name, then its `version` line. Each records a release
   that passed smoke. Choose the newest tag from before the broken release. Its
   name works in place of `<sha>`.

2. Tell the agent "yes" to promote `<sha>`. Expected: the same lines as a release, with a
   `back` line reading `from <a> to <b>` before `moved`, ending with
   `production now serves <id>`.
3. With the agent, fill in the incident item for the go-back: what users saw,
   for how long, how it was noticed, and the cause. If the go-back was a test,
   say so instead. Expected: the item's **Outcome** says all four, or, for a
   test, no item stays marked `Incident:` for the go-back.

Going back leaves the database as it is, and the older build runs on it, since
a migration only adds. The exception is a removal or a constraint: do not go
back past the release its pull request's **Design** names, as
[Remove or constrain a column or table](#remove-or-constrain-a-column-or-table)
says.

To ship a fix, merge it in a new pull request. Then make a release.
