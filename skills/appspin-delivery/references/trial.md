# Guide a trial

A trial takes a newcomer from an empty folder once round the delivery loop,
through to production, using all four skills. Offer it when adopt runs in a
repository with no code of its own. The newcomer does only what a person must:
sign in, create one token, approve, merge, say "yes" to each promote, and
give the monitor an email, activate its account, and turn on its two-factor
authentication.

When they accept, and in every reply after that starts a stage, show the
checklist once, its `◼` on the stage the reply ends in, in this form, in a code block,
the nine stages one per line, each with what they do there, `✔` done, `◼` the current stage, `◻` to come:

```
 Trial (4/9)
 ✔ 1. Install
 ✔ 2. Adopt: starter App, Cloudflare, checks
 ✔ 3. First item: researched, drafted, and filed
 ✔ 4. Build and review
 ◼ 5. Merge: staging deploys, checks run
 ◻ 6. Promote: you say "yes"
 ◻ 7. Explore production
 ◻ 8. Second item
 ◻ 9. The end: keep or delete
```

Then say in two or three sentences what is about to happen and why it matters
in the real loop, and do it. End each stage by saying what they are waiting on
and the exact words they say next, such as "merge". While a review runs, say
what it checks and that it needs nothing from them yet.

A small App needs little checking, so each review in the trial runs one round:
unless round 1's judge says `clean`, give them its verdict and reason and ask
them to say "stop", or "another round". On "stop", write the judge's line as
`- judge at <sha>: stop needs confirmation, confirmed by the operator; <its verdict and reason>; one round for a trial`;
on "another round", go on as `appspin-review` says. An explore run's budget is
10 observations, given in its prompt.

1. **Install,** with the installer's list and the newcomer's one "yes", as
   [the how-to](../how-to.md#install-or-update-the-package) says.
2. **Adopt, with the starter.** Ask whether they have an idea of their own;
   otherwise the App is a poll. Create it with Cloudflare's scaffolder in a
   new folder named after the App, in lowercase letters, digits, and dashes:
   `npm create cloudflare@latest -- <app> --type=hello-world --lang=ts --no-deploy --no-git --no-agents`.
   Move its files to the repository's root, and remove the folder, its sample
   test with the `test` script and vitest that run it, and its `deploy`
   script, since a deploy goes only through the workflows; then commit them on
   adopt's branch. Add the `/health` and
   staging's `noindex` header that
   [cloudflare.md](cloudflare.md) describes. Ask once
   whether they will open the App on this machine or from another, then start
   it and give them its address: `localhost`, or, from another, this machine's
   name, with the App bound by `--ip ::`, which any machine on their network
   can then reach. Keep it running, its local database migrated, until stage
   9, restarting it if it stops, and stop it by process id, never by a pattern,
   which can match the command that runs it, then check that its port is free. Generate its types with
   `wrangler types --strict-vars=false`, so `COMMIT`'s type is a string, not
   the config's placeholder, and set the task runner's `types` command to
   `wrangler types --strict-vars=false --check && node_modules/.bin/tsc --noEmit`.
   Set up Cloudflare as that page says: the token's link, then the addresses.
   Review adopt's branch.
   Adopt's pull request is the agent's report to them before they merge. A
   trial has no knowledge base, so its one research note goes in
   `docs/research/`. The trial's first `e2e` loads the home page. A
   newcomer who asks for a Software Package gets one: no deploy role, no
   token, and no Cloudflare, and they define the first item.
3. **The first item.** Suggest a research topic from what the project must
   do, such as, for the poll, how wording sways answers; they confirm or
   change it. Write the findings for them with `appspin-write`, with one review
   round, and give them its report. Draft the item with them
   as [Draft a backlog item](../SKILL.md#draft-a-backlog-item) says: the item is their
   instruction to the agent that builds it, so they approve its wording. The
   poll's is: "A poll with one question and three options, drawing on
   `docs/research/<topic>.md`. A visitor votes and sees the results. The App's README says what it is and how to run it." Its
   criteria bring a D1 table and its migration, an `e2e` test that votes and
   sees the count rise, and the README.
4. **Build and review:** commit the note on the item's branch, and code it with
   no design or plan of the coding role's, since the item is the description
   they approved. Write the README,
   for a reader who was not there, with `appspin-write`. Give them the same address to try the change, then review with `appspin-review`, the note
   listed under its draft body's **Settled** as the trial's, and not reviewed again: its write line is `- write docs/research/<topic>.md at <sha>: reviewed in stage 3`. They say
   "approved", the agent opens the pull request, and when its checks pass they
   say "merge".
5. **Merge:** the deploy workflow deploys staging and uploads the candidate,
   and the staging gate runs; explain each check as it reports.
6. **Promote,** on their "yes": migrate, smoke the candidate, move, smoke
   production, and tag; report each step's result, then, on the trial's first promote, register the
   monitor's check.
7. **Explore** production with `appspin-explore`, as one `claude -p` run that
   loads the Playwright server its **The tools** section names through
   `--mcp-config`, as its **On a schedule** script does, since a session cannot
   add a server. Explain its report to them; only then draft the second item,
   with no research of its own: recommend one vote per browser, which needs a voters table, so its promote runs a migration. They may pick a finding or
   their own; if it needs no migration, say at its promote that `migrate` had
   nothing to run.
8. **The second item,** through stages 4 to 6, with no note.
9. **The end,** once the second promote's steps are reported. List what the trial made: the repository, the two workers and
   their databases, and the token, and the `workers.dev` subdomain where the
   deploy workflow's `subdomain` job said it registered one, and the
   UptimeRobot check. If it was only a trial, they delete them by hand: `gh auth refresh -h github.com -s
delete_repo`, then `gh repo delete <owner>/<name>`; the workers and databases
   on the Cloudflare dashboard; the token on its **API Tokens** page; and the
   check on UptimeRobot's dashboard, and the account in its settings if the
   trial created it. Stop
   the local App, and delete nothing else yourself. If they keep the project,
   give them the token's page, `https://dash.cloudflare.com/profile/api-tokens`,
   and recommend limiting it to the App's two workers, where the page offers
   that, such as with a Workers role on specified workers; its D1 permission
   covers the whole account.

For a Software Package, stage 5 is `verify` on `main`, stage 6 tags the first
`v` release, stage 7 explores the installed release, and stage 9 lists only the
repository.

**Picking up.** When a session opens in a trial whose stage 9 has not run, work
out the stage from the repository, with no prompt and no progress file, and say
where the newcomer is and what comes next, with the checklist shown again.
Releases are tags on origin, read with `git ls-remote --tags origin`:
`deploy/production/*` for an App, `v*` for a Software Package.

An item counts when a merge closed it; an item being built is one open with a
branch or pull request. Leave out the `explore log`. Within stage 8, the
checklist's `◼` stays on 8.

- no `delivery.json` on any branch: stage 1 or 2;
- adopt's branch not merged: stage 2;
- adopt merged, and no item merged: stage 4 if one is being built, else
  stage 3;
- one item merged, and no release since its merge: stage 5 while its merge's
  checks run, then stage 6;
- one item merged and released: stage 8 if an item is being built, else
  stage 7;
- two items merged, and no release since the second's merge: stage 8;
- two items merged, and a release since the second's merge: stage 9;
- a third item merged or being built: the trial is done; work as in any
  project.
