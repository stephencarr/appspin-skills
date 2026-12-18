# The deploy role on Cloudflare Workers

This page describes the reference implementation of an App's deploy role on
Cloudflare Workers, the default adopt offers, where `roles.deploy` is
`cloudflare`. Two of the package's GitHub Actions workflows deploy and promote
the App with one account API token, kept as a repository secret. Their logic is
`scripts/deploy.sh`. Last checked against wrangler 4.162, 2026-11.

## What adopt builds

- **Two workers, one config, `wrangler.jsonc`.** Production is the config's top
  level, `<app>`, its top-level `name` key; staging is `env.staging`,
  `<app>-staging`. Each sets an `ENV` variable. Where the App builds absolute
  addresses, such as a canonical link, each also sets a `SITE_ORIGIN` variable
  once [the addresses](#the-addresses) are known. A D1 database is bound by
  `database_name`, the worker's name, with no `database_id`: wrangler finds it
  by name, and each merge creates it where it is missing.
- **`GET /health`** returns
  `{ "env": "<staging|production>", "db": "ok", "commit": "<sha>" }`, `db`
  where the App has a database. A query as cheap as `select 1` checks it.
  `/health` answers 503 when `db` is not `ok`, since the
  [monitor](../reference.md#roles) judges by the status code alone. The commit is the Worker's `COMMIT` variable,
  which each deploy and upload sets. Adopt writes a minimal worker serving it
  and `/` in a repository with no code of its own, after a trial's scaffolder
  where there is one, named in the pull request as the project's
  own, and proposes the endpoint in a project with an App.
- **Search engines never index staging.** The worker adds the
  `X-Robots-Tag: noindex` header to every response where `ENV` is `staging`, and
  never in production. An App that builds once per environment may set the header
  in its staging build instead, such as in its framework's header settings.
  Static assets skip the worker either way. So where the App has them, its
  `_headers` file adds the same header to
  `https://<app>-staging.<subdomain>.workers.dev/*`, which matches only
  staging's address. Adopt writes the code that sends the header, and the
  `_headers` rule where the App has static assets, with `/health`. It proposes
  them in a project with an App.
- **Absolute addresses come from `SITE_ORIGIN`.** In an App that builds
  absolute addresses, each worker's `SITE_ORIGIN` variable holds its
  environment's `origin` from the `delivery.json` file. The App builds
  a page's absolute addresses from it, such as its canonical link and its
  `og:url`. Staging's links then name staging, and production's name its `origin`
  even when a candidate's preview URL serves the page. In a project with an App,
  adopt proposes the code that builds them.
- **`.gitignore` lists `.wrangler/`,** since an untracked file there sends every
  promote to a worktree.
- **The workflows,** package pieces adopt writes once `roles.deploy` is
  `cloudflare`: `deploy.yml` and `promote.yml`, beside the staging gate,
  `staging.yml`, which it writes once `environments.staging` is set.
- **`delivery.json`:** `roles.deploy` `cloudflare`; the account's `subdomain`;
  `environments.production` and `environments.staging`, each with `worker` and
  `origin` (`https://<worker>.<subdomain>.workers.dev`), and `dir` where the
  worker is not at the root; and `ci.required` `["deploy (production)"]`, so
  promote refuses a commit whose upload never ran. No account id.
- **The runner:** `build`, where the App has a build step; `migrate`, which the
  project writes where it has migrations, as [Migrations](#migrations) says;
  `smoke`, whose `ORIGIN` defaults to staging's address; and
  `e2e`, with no default.
- **`smoke.steps`:** `answers`, `environment`, and, where the App has a
  database, `connected`, against `/health`, and one probe per key page, each
  with a control that must fail. The file expects staging where the origin's host has
  `-staging`, and production otherwise, a candidate's preview URL included.
- **The `robots` probe** in `smoke.steps` answers part of the right-environment
  question. It requests a key page that answers 200 without a redirect, `/` by
  default. It judges the final response's status and headers, so a page that
  sends `103 Early Hints` first passes. Like the rest of the file, it decides by
  host. Where the host has `-staging`, the response must carry the
  `X-Robots-Tag: noindex` header. On a candidate's preview URL, whose host
  starts with eight hexadecimal characters and a dash, it checks only the 200,
  since
  [Cloudflare adds the header there](https://developers.cloudflare.com/workers/versions-and-deployments/preview-urls/).
  Anywhere else, such as production or a local copy, the response must lack
  it. Its control expects the same page to lack `Content-Type`, a header every
  response has, so the control fails whenever the probe can read headers.

## The token

Give the operator this link, its `name` set to the App's name. It opens
Cloudflare's **API Tokens** page with Workers Scripts edit, D1 edit, and Account
Settings read filled in:

```
https://dash.cloudflare.com/?to=/:account/api-tokens&permissionGroupKeys=%5B%7B%22key%22%3A%22workers_scripts%22%2C%22type%22%3A%22edit%22%7D%2C%7B%22key%22%3A%22d1%22%2C%22type%22%3A%22edit%22%7D%2C%7B%22key%22%3A%22account_settings%22%2C%22type%22%3A%22read%22%7D%5D&name=<app>
```

For a new App the operator keeps **Entire Account**, since the workers do not
exist yet; for an App whose workers exist, they pick those workers. They create
the token and paste it into `gh secret set CLOUDFLARE_API_TOKEN` in a terminal
of their own, not the agent's: a command the agent runs, Claude Code's `!`
included, gives gh no input and stores an empty secret. Never ask for its
value: it reaches no chat, file, or repository. The
paste is their "yes" for the subdomain lookup below, and their "merge" of adopt's
pull request is the "yes" for what the merge creates.

## The addresses

Write `roles.deploy` in `delivery.json` and commit it on adopt's branch, since adopt's script refuses uncommitted changes. Run the script again, which writes the workflows, then push the branch. The `deploy` workflow's
`subdomain` job prints `subdomain: <name>`, and registers one from the
repository owner's name where the account has none, adding `, registered now`. Read it with `gh run view --log`. Then, before the pull
request opens, write `subdomain` and both environments in `delivery.json`. Where
the App builds absolute addresses, also write each environment's `SITE_ORIGIN`
variable in the `wrangler.jsonc` file. Where the project keeps generated types,
run `wrangler types --strict-vars=false`, as
adopt's `types` command expects. Commit them, and run
adopt's script again, so the branch has the staging gate.

Nothing checks that production's `origin` and `SITE_ORIGIN` agree, so change both
on one branch, where review sees them together. They change when production
gets a custom domain, which the operator attaches in the Cloudflare dashboard,
as Cloudflare's
[Custom Domains](https://developers.cloudflare.com/workers/configuration/routing/custom-domains/)
page shows.

## Each merge

The `deploy` workflow runs one job per environment, `deploy (staging)` and
`deploy (production)`, each with its GitHub environment's variables and secrets
in the environment, such as a build's public keys or a database's address;
keep them as environment secrets, not repository secrets, which every job
reads. Each builds with the runner's `build`, where there is one, and creates
any D1 database its config binds that is missing. Staging then applies its
migrations with the runner's `migrate`, where the `delivery.json` file's
`migrate` key is `true`, and deploys. Production deploys once where its worker
does not exist yet, so it serves that commit until the first
promote, then uploads the candidate with
`wrangler versions upload --tag <commit>`. Staging goes first, and a failure
there cancels production's upload.

## Migrations

Once an App on Workers has a D1 or Supabase database and its first migration,
set it up to migrate, on a branch. The project writes its `migrate` command;
adopt does not. A migration only adds, as the standard's
[Database migrations](../standard.md#database-migrations) says, until a later
item removes or constrains what it added.

`verify`'s `migrations` check enforces that. It fails a changed migration that
drops, deletes, updates, renames, retypes, truncates, or constrains, unless a
comment line at its top starts `-- removes:`, such as
`-- removes: users.email, unused since #12`. It fails a deleted or renamed
migration. It fails an edit to a migration on `main`, unless the edit adds a
comment line at its top that starts `-- edits:` and says why. A table made with
`CREATE TABLE IF NOT EXISTS` counts as one that already exists, so a later
change to it in the same file fails; use a plain `CREATE TABLE` for a new one.

1. Add a `migrate` command that applies the migrations to the environment the
   `CLOUDFLARE_ENV` variable names: staging, or production when it is empty.
   The workflows run it with no terminal, so it must fail, not prompt, when a
   secret is missing: a prompt with no input can exit 0, which reads as a pass.
   - With D1, where `DB` is the database's binding name in the wrangler config,
     wrangler reads `CLOUDFLARE_ENV` itself:

     ```make
     migrate:
     	@npx wrangler d1 migrations apply DB --remote
     ```

   - With Supabase, add the `supabase` package, its command-line tool, to the
     `package.json` file's `devDependencies`, so `npx` runs the pinned version.
     The command is `@npx supabase db push --yes --db-url "$${DATABASE_URL:?}"`,
     where `$$` is make's `$`. In an npm script, it is
     `"migrate": "supabase db push --yes --db-url \"${DATABASE_URL:?}\""`. The
     `:?` makes the command fail when the variable is empty or unset.

   Expected: the task runner's dry run, such as `make -n migrate`, prints the
   command.

2. With Supabase, the operator sets the `DATABASE_URL` secret in each of the
   repository's `staging` and `production` environments before the next merge,
   to that environment's address on Supabase's session pooler, port 5432; the
   direct address needs IPv6, which many hosts lack. Expected: each environment
   lists the secret.
3. Add `"migrate": true` to the `delivery.json` file. Expected: where the App has
   staging, the next merge's `deploy (staging)` job log shows the migrations
   applied before the deploy; the next promote prints a `migrate` line.
4. Copy the `migrations` line from the installed package's
   `.agents/skills/appspin-delivery/assets/checks/verify.steps` file into the
   project's `.config/appspin/verify.steps` file. Its argument is D1's folder,
   `migrations` unless the wrangler config's `migrations_dir` names another; for
   Supabase, change it to `supabase/migrations`. Expected: the task runner's
   `verify` prints
   `migrations: <n> changed file(s) only add, or say what they remove`.

Without staging, a merge runs no migration, and promote runs them first, on
production.

## Fix a migration

- **Staging's migration failed:** the agent fixes the file on a branch, since
  the database records only a file that ran, and adds an `-- edits:` line, such
  as `-- edits: failed on staging`. The `migrations` check reads the whole file
  again, so what it removes still needs `-- removes:`. Expected: the next
  merge's deploy applies it.
- **Promote refused with `the migration failed.`:** the file usually meets data
  that staging lacks. The operator fixes that data by hand, or the agent changes
  the file so that it runs and makes the same change, with an `-- edits:` line.
  Expected: the next promote's `migrate` line passes.
- **A migration that adds ran, and is wrong:** the agent adds a new one that
  adds what was meant. Expected: the next merge's deploy applies it.

## Promote

After the operator's "yes", start the `promote` workflow with
`gh workflow run promote.yml -f sha=<sha>`, noting first the newest run's
`databaseId` in `gh run list --workflow promote.yml --json databaseId,displayTitle`.
Its run is the one titled `promote <sha>` with a higher `databaseId`; if none
appears within a minute, say so and stop. Watch it with
`gh run watch <id> --exit-status`, and report each of promote's lines from its
log, or the step that refused. It runs with production's GitHub variables and
secrets, so `migrate` reaches production's database. The repository adapter
leaves that workflow's runs out of the commit's checks.

## The settings promote applies

A version carries the worker's code and bindings, not its non-versioned
settings: logpush, observability, and tail consumers. `wrangler versions deploy`
syncs those from the config in the directory it runs in. Promote therefore runs
it on the candidate's commit: in place when the checkout is that commit with a
clean tree, untracked files included, otherwise in a temporary detached worktree
of it, removed afterwards. Going back to an older commit restores that commit's
settings too, since a candidate is the build and its settings.

## Production's errors

Scheduled explore runs list production's errors from Workers Issues, which
adopt turns on. Workers Issues, free while it is in beta, groups a worker's
uncaught exceptions, failed invocations, 5xx responses, and `console.error`
lines into issues. Adopt sets
`"observability": { "issues": { "enabled": true } }` at the top level of the
`wrangler.jsonc` file, beside the keys already there, so staging's
`env.staging` block inherits it. It also raises an App's own wrangler to
4.134.0 or later, which the key needs. Promote applies it, as
[The settings promote applies](#the-settings-promote-applies) says, and going
back to a commit without it turns Issues off.

A scheduled explore run reads the 100 issues the production worker showed most
recently, from this endpoint:

```
GET /accounts/<account>/workers/observability/issues?service=<worker>&orderBy=lastObserved&order=desc&perPage=100
```

Of those, the run keeps the new ones, first seen after the last passed run that
read them, and the returned ones, active again since then. That run's time is
in the `.explore/errors-since` file; a first run looks back a day. When the
worker has more issues and all 100 were seen after that time, the report says
more may not have been read. The time then stays, so the next run looks again.
The report links the worker's Issues page, because the API gives no link per
issue.

The run reads the operator's read-only token from the
`~/.appspin/cloudflare-observability` file, made as the how-to guides'
[Set up Cloudflare](../how-to.md#set-up-cloudflare) says. It refuses a token
that reaches more than one account, so a machine's runs read one account's
errors. When it cannot read them, such as without the token, the run still
explores, and its report says why.

## The human steps

They are in the how-to guides' [Set up
Cloudflare](../how-to.md#set-up-cloudflare).
