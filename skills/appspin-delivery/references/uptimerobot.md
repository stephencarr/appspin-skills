# The monitor role on UptimeRobot

This page describes the reference implementation of an App's monitor role on
UptimeRobot, the default adopt offers, where `roles.monitor` is `uptimerobot`.
A free account requests production's `/health` every five minutes from outside
the App's host. It emails the operator when production fails and when it
recovers. It judges by the status code alone, which is why `/health` answers
503 when the App's database check fails. Last checked 2026-12.

## Register the check

Register the check once, after the first promote of a commit that sets
`roles.monitor`, as the delivery skill's Promote says. UptimeRobot's agent
sign-up registers it with no account or key. Nothing exists until the operator
clicks the **Activate** link it emails them. That click creates the account and
the check, under the email from step 1.

1. Ask the operator which email the account goes under. Expected: an address
   the operator reads.
2. Solve UptimeRobot's proof-of-work challenge and submit the check. `EMAIL`
   is that address, and `URL` is production's `origin` from the
   `delivery.json` file followed by `/health`, with no `//` between them:

   ```sh
   EMAIL=<address> URL=<origin>/health node --input-type=module -e '
   import { createHash } from "node:crypto";
   const api = "https://api.uptimerobot.com/agentic/agent-monitor", email = process.env.EMAIL, url = process.env.URL;
   const res = await fetch(`${api}/challenge?${new URLSearchParams({ email, url })}`);
   if (!res.ok) { console.log(res.status, await res.text()); process.exit(1); }
   const c = await res.json();
   const zeros = (b) => { let n = 0; for (const x of b) { if (x) return n + Math.clz32(x) - 24; n += 8; } return n; };
   let counter = 0;
   while (zeros(createHash("sha256").update(`${c.nonce}|${counter}`).digest()) < c.difficulty) counter++;
   const r = await fetch(api, { method: "POST", headers: { "content-type": "application/json" },
     body: JSON.stringify({ email, url, nonce: c.nonce, timestamp: c.timestamp, counter, signature: c.signature }) });
   console.log(r.status, await r.text());'
   ```

   It takes about 20 seconds. Expected: `200` and
   `If your email is valid, you will receive an activation email shortly.`
   UptimeRobot gives that answer for any address, so it does not confirm the
   address. On `400` with `INVALID_PROOF_OF_WORK`, run it again.

3. Tell the operator to click **Activate** in UptimeRobot's email. Expected:
   UptimeRobot's dashboard lists the check on production's `/health` as up.
   If they never click it, the account and the check never exist; run step 2
   again if they ask for a new email.
4. Tell the operator to turn on two-factor authentication in UptimeRobot's
   settings, since whoever holds the account can silence the alerts. Expected:
   the settings show it on.

The agent holds no key afterwards. The operator changes or deletes the check on
the dashboard, such as when production's `origin` changes.

## Another service

Where `roles.monitor` names another service, give the operator the steps for a
check that meets the [contract](../reference.md#roles).
