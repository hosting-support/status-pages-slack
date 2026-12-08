# Status pages to Slack

A GitHub Actions workflow that checks vendor status pages every 5 minutes and posts to Slack
(#hostingsupport, through a separate Slack app per vendor) when:

- the overall status changes (where the page has one)
- an incident gets a new update (investigating / identified / monitoring / resolved)

| Service | Status page | Settings file | Webhook secret | Variable prefix |
|---|---|---|---|---|
| Cloudflare | https://www.cloudflarestatus.com | `services/cloudflare.json` | `SLACK_WEBHOOK_URL_CLOUDFLARE` | `CF_` |
| SMTP2GO | https://smtp2gostatus.com | `services/smtp2go.json` | `SLACK_WEBHOOK_URL_SMTP2GO` | `SMTP2GO_` |
| AWS | https://health.aws.amazon.com/health/status | `services/aws.json` | `SLACK_WEBHOOK_URL_AWS` | `AWS_` |
| OCI (Oracle Cloud Infrastructure) | https://ocistatus.oraclecloud.com | `services/oci.json` | `SLACK_WEBHOOK_URL_OCI` | `OCI_` |
| Slack | https://slack-status.com | `services/slack.json` | `SLACK_WEBHOOK_URL_SLACK` | `SLACK_` |
| Salesforce (instance looked up from `cmicglobal`, now CAN36) | https://status.salesforce.com/instances/CAN36 | `services/salesforce.json` | `SLACK_WEBHOOK_URL_SALESFORCE` | `SF_` |
| Dynatrace | https://dynatrace.status.io | `services/dynatrace.json` | `SLACK_WEBHOOK_URL_DYNATRACE` | `DT_` |
| Jira | https://jira-software.status.atlassian.com | `services/jira.json` | `SLACK_WEBHOOK_URL_JIRA` | `JIRA_` |
| Microsoft (Microsoft 365, Azure, and consumer Copilot as an early warning for Microsoft 365 Copilot) | https://status.cloud.microsoft | `services/microsoft.json` | `SLACK_WEBHOOK_URL_MICROSOFT` | `MS_` |
| Claude | https://status.claude.com | `services/claude.json` | `SLACK_WEBHOOK_URL_CLAUDE` | `CLAUDE_` |
| Luciq | https://statuspage.luciq.ai | `services/luciq.json` | `SLACK_WEBHOOK_URL_LUCIQ` | `LUCIQ_` |
| 1Password (USA/Global region, cmicglobal.1password.com) | https://status.1password.com | `services/1password.json` | `SLACK_WEBHOOK_URL_1PASSWORD` | `OP_` |
| Calendly | https://calendlystatus.com | `services/calendly.json` | `SLACK_WEBHOOK_URL_CALENDLY` | `CALENDLY_` |
| Onehub (CMiC File Share), plus a direct check of portal.cmicshare.com | https://status.onehub.com | `services/onehub.json` | `SLACK_WEBHOOK_URL_ONEHUB` | `ONEHUB_` |
| DocuSign (North America accounts) | https://docusign.statuspage.io | `services/docusign.json` | `SLACK_WEBHOOK_URL_DOCUSIGN` | `DOCUSIGN_` |
| OpenAI (API only, not ChatGPT or Codex) | https://status.openai.com | `services/openai.json` | `SLACK_WEBHOOK_URL_OPENAI` | `OPENAI_` |
| Jitterbit (NA Harmony, the Salesforce to Jira sync) | https://jitterbit.statuspage.io | `services/jitterbit.json` | `SLACK_WEBHOOK_URL_JITTERBIT` | `JITTERBIT_` |
| Vertex (payroll tax: Cloud Payroll Tax, Q Series, Address Cleansing) | https://status.vertexinc.com | `services/vertex.json` | `SLACK_WEBHOOK_URL_VERTEX` | `VERTEX_` |
| Greenshades (tax reporting and filing) | https://status.greenshadesonline.com | `services/greenshades.json` | `SLACK_WEBHOOK_URL_GREENSHADES` | `GREENSHADES_` |
| Atlassian Statuspage (runs status.cmiccloud.com; page only) | https://metastatuspage.com | `services/atlassian-statuspage.json` | none | `ATLASSIAN_SP_` |

## Accounts: where this lives and who can change it

This project is **not** in CMiC's company GitHub (CMiC-Hosting-Support / CMiC-Workspace).
It's in **`hosting-support`**, a separate, free GitHub organization outside CMiC's enterprise,
because it has to stay public: the status page reads its data from this public repository,
and public repositories get GitHub Actions minutes for free. CMiC's enterprise only allows
private or internal repositories, and it bills their Actions minutes.

| What | Where | Sign in as |
|---|---|---|
| This repository, its settings and secrets | https://github.com/hosting-support/status-pages-slack | a personal GitHub account that's an owner of `hosting-support` (today: `nlazarevski`) |
| GitHub App the Worker signs in with ("Status Pages Trigger") | `hosting-support` → **Settings** → **GitHub Apps** | same |
| 5-minute timer (Worker `status-pages-trigger`) | Cloudflare account `novica-lazarevski.workers.dev` | that Cloudflare account's login |
| Status page | https://hosting-support.github.io/status-pages-slack/ | nobody, it's public |
| Slack posts and ✅ acknowledgements | #hostingsupport (one Slack app per vendor, plus "Status Acknowledgements") | Slack |

**Check which GitHub account you're signed in as.** If GitHub shows **"Users managed by
ComputerMethods"** at the top right, you're on a CMiC company account. That account can see
this public repo but can't change it: there's no **Add file** button and no **Settings** tab,
and the hosting-support settings pages show a 404. Switch to your personal account. Keeping
each account in its own browser profile avoids mix-ups.

To help maintain it, a teammate needs a personal GitHub account added to `hosting-support`
(**People** → **Invite member**). Viewing the page or acknowledging incidents in Slack needs
no GitHub account.

## How it fits together

- `status-to-slack.ps1`: the shared part. Remembers what was already posted, applies the
  filters, formats and sends the Slack posts. The same for every service.
- `providers/*.ps1`: one small adapter per *kind* of status page. It reads that page's data
  and maps its own wording (AWS "Service disruption", Slack "outage", OCI "ServiceDisruption" ...)
  onto a common impact scale (`none` < `minor` < `major` < `critical`) and a post color.
  `statuspage.ps1` covers every Atlassian Statuspage site (Cloudflare, SMTP2GO, GitHub, Okta ...).
- `services/*.json`: one per service. Which provider and URL, the Slack header, and the
  default filters.
- `.github/workflows/status-to-slack.yml`: one workflow; each run checks all services side by
  side (a failure in one doesn't stop the others).

## Setup

1. In Slack, create an incoming webhook for each channel (api.slack.com/apps → your app →
   Incoming Webhooks → Add New Webhook to Workspace → pick the channel).
2. In this repo: **Settings → Secrets and variables → Actions → New repository secret**, one per
   service, named as in the table above, with the webhook URL as the value.
   A service without its secret is skipped (with a warning), not failed.
3. **Actions** tab → **Status pages to Slack** → **Run workflow**.

The first run for each service only records the current state and posts nothing. After that,
each run posts what changed since the previous one.

## Filters and settings

Each service's defaults are in its `services/<id>.json`:

| Setting | Example | Effect |
|---|---|---|
| `categories` | `["us-east-1", "Amazon Elastic Compute Cloud*"]` | Only updates affecting a matching name (see below). `*` wildcards. Empty = everything. |
| `minImpact` | `"major"` | Skip incidents below this impact: `none` (default), `minor`, `major`, `critical`. |
| `skipUntagged` | `true` | With `categories`, also drop incidents that list nothing they affect. |
| `skipOverallStatus` | `true` | Don't post overall status changes. |
| `includeMaintenance` | `true` | Also post scheduled maintenance (Statuspage sites, Slack and Salesforce). |
| `components` | `["Dashboard", "*Workers*"]` | Also post when one of these components changes status (Statuspage sites). |
| `label` | `":cloud: *Cloudflare Status*"` | Small header on every post. |
| `subgroup` | `"Integrations into CMiC"` | Subsection inside the section, with `subgroupOrder` (lowest first). Customer-Affecting Vendors has "Core Vendors" (1) and "Integrations into CMiC" (2). |
| `slack` | `false` | **Page only**: checked and shown on the status page as usual, never posted to Slack, and no webhook secret needed. Its incidents can't be acknowledged with ✅, since there's no post to react to. Today: Calendly, 1Password, Claude, Onehub, Slack, Jitterbit. |

Any of the first four, and the label, can also be overridden without editing files: under
**Settings → Secrets and variables → Actions → Variables**, add `<prefix>CATEGORIES`,
`<prefix>MIN_IMPACT`, `<prefix>SKIP_UNTAGGED`, `<prefix>SKIP_OVERALL_STATUS` or
`<prefix>SLACK_LABEL` (e.g. `AWS_CATEGORIES`). In a variable, separate categories with `;` or
new lines (names contain commas). Changing a filter never replays old updates.

What `categories` matches, and what the impact levels mean, per service:

| Service | `categories` matches | Impact mapping |
|---|---|---|
| Cloudflare, SMTP2GO, Jira | component names, group names (Cloudflare regions: `North America`, `Europe` ...), or `Group / Component` for one component in one group | the incident's own impact |
| AWS | service name (`Amazon Elastic Compute Cloud`), region name (`N. Virginia`), region code (`us-east-1`), service code (`ec2-us-east-1`) | informational = minor, degraded = major, disruption = critical |
| Oracle Cloud | service name (`Networking`), region (`US East (Ashburn)`), category (`Cloud Services`) | service disruption = major, other degraded states = minor |
| Slack | service (`Messaging`, `Login/SSO`, `Huddles`, `Notifications`, `Apps/Integrations/APIs` ...) | notice = none, incident = minor, outage = major |
| Salesforce | service key or name: `coreService` / `Core service`, `Communities` / `Experience Cloud`, `liveAgent` / `Chat` ... (defaults to the services a support portal relies on; Data Cloud, Marketing Cloud and Agentforce are left out) | disruption or major severity = major, otherwise minor |
| Dynatrace | container names: `Analyze-AWS-americas` (Process / Retain / Analyze / Automate, per cloud and region) and the global services, which all start with `Dynatrace` (`Dynatrace Support Portal`, `Dynatrace Hub` ...). Default: `*-AWS-americas` and `Dynatrace *` | degraded = minor, partial disruption = major, disruption or security event = critical |

### DocuSign and OpenAI

- **DocuSign** (`providers/docusign.ps1`): the old `docusign.statuspage.io` page is abandoned, so
  this reads the data behind DocuSign's status center (health.docusign.com). Categories match
  site names; the default is the eSignature production sites `NA1`-`NA4` and `CA`, which CMiC
  customers' accounts are on (`DEMO` is the developer sandbox).
- **OpenAI** (`"incidentio": true` in `services/openai.json`): status.openai.com runs on
  incident.io, whose Statuspage-style API doesn't say which components an incident affects.
  The Statuspage reader then also reads incident.io's own page data for the components of
  ongoing incidents and remembers them until the incident is resolved. Categories are the APIs
  CMiC's AI features call (Chat Completions, Responses, Files, Agents), so ChatGPT and Codex
  incidents don't count; `skipUntagged` is on for the same reason.

### Public Cloud APIs

A section of its own: one tile per core CMiC REST API on PROD (`services/api-*.json`: SYS, AP, AR,
GL, JC, PM, PO, HCM, ECM, Field), each checked on ATLAS PROD and NOVA PROD every run, **without a
login** (`providers/cmicapi.ps1`). Page only. Two kinds of check:

- **ws-ping** (ECM, Field): `<api>/ws-ping` must answer 200 `{"ping":"pong"}`, the app's own
  no-login health check. Shows the web tier, WebLogic and the app are up.
- **login page** (the others, whose PROD builds have no ws-ping yet): `<api>/jersey/v1/api-info`
  must answer WebLogic's "401--Unauthorized". Shows the web tier and WebLogic answer and the app
  is deployed there, but not that it started cleanly.

Neither proves the database works; that needs a login (a version that does it, from the check
machine inside CMiC, is parked in `Documents\Claude\parked\api-login-check`). A 404, 5xx,
timeout, redirect or an unexpected page counts as a problem; two in a row mark that cluster down
on the tile, and it shows "Back up" in the tile's history when it recovers.

### Direct website check

A service can also open one public web page itself, next to what its vendor's status page
says: add `"website"` to its settings file. `services/onehub.json` does this for CMiC's File
Share portal (`portal.cmicshare.com`, hosted by Onehub), so a problem with the portal shows
even when Onehub reports all clear. Code: `providers/website.ps1`.

It only loads the page anyone sees before signing in, with **no account or credentials**, so
it tells you the portal is up and showing its sign-in page, not that signing in or
downloading works. It reports, as incidents that can be acknowledged with ✅ like any other:

- **down**: no answer, an error response, a page without the `expect` text (e.g. `Sign In`),
  or slower than `slowSeconds`, for `failAfter` checks in a row (default 2, so one blip
  doesn't post). One "Down" post, then one "Back up" post with how long it was down.
- **certificate expiring**: `certWarnDays` (default 14) before the site's security
  certificate runs out, until it's renewed.

The tile's subtitle adds the result, e.g. "All Systems Operational · portal.cmicshare.com up
(0.4 s)". The checks run from GitHub's servers, so a problem only inside CMiC's network
won't show.

## Adding another status page

1. If it's an Atlassian Statuspage site (`<url>/api/v2/summary.json` returns JSON), copy
   `services/smtp2go.json` and change `name`, `url` and `label`. Otherwise it needs a new
   adapter in `providers/` (copy the closest one).
2. In `.github/workflows/status-to-slack.yml`, add a line under `matrix: include:` and the id to
   the `options:` list near the top.
3. Add the webhook secret.

## Trying it locally

```powershell
.\status-to-slack.ps1 -Service aws -DryRun            # first run: baseline
.\status-to-slack.ps1 -Service aws -DryRun -TestPost  # print the newest update as it would post
```


## Status page

Every run also publishes a one-page overview of all services to GitHub Pages:
`https://<your-user>.github.io/<repo>/`. Services are split into sections by
`"group"` in their settings file (the section title), ordered by `"groupOrder"`, and each card
shows `"purpose"` after the vendor's name (e.g. "AWS - SaaS (Public Cloud Environments)"). One card per service, worst first, each with its open
incidents (same filters as the Slack posts) and the last few closed ones. It refreshes itself
every minute. A service whose data is over 20 minutes old shows as "No recent data".

**WebLogic check watch.** The WebLogic Logs tile is fed by a utility server inside CMiC's
network (CMiC-Hosting-Support/log-monitoring), not by this workflow. If that server stops
sending results, `watch-weblogic-check.ps1` (run by the publish job) posts to #hostingsupport:
once when the results are over 30 minutes old, a reminder every 24 hours while they stay old,
and once when they're back. It needs the repository secret `SLACK_WEBHOOK_URL_WEBLOGIC`, the
webhook of the Slack app the WebLogic check posts as. Without it, the run log only shows what it
would post. What it already posted is kept in the `status-data` branch as `weblogic-watch.json`.

- **(?) help icon** next to every name. Hover shows a one-sentence summary; a click opens
  `site/help.html` at that service's full description. The text comes from `"about"` (one
  sentence: what it checks and what an outage means) and `"details"` (the full description) in
  each settings file. For the Public Cloud APIs, the summary is built from the endpoints, so
  `"about"` is left out and `"details"` only says what breaks. Add both for every new service.
- **Public Cloud APIs** shows as small chips (`COMPACT_SECTIONS` in `site/index.html`). Click a chip to open it as a full tile, or "Show full tiles" for all of them.
- **Search box and "Only show issues"** above the sections. The search matches a vendor's
  name, its label (e.g. "E-Signature") and its section; press `/` to jump to it and Esc to
  clear it. "Only show issues" hides every operational tile and is remembered in that
  browser. `?issues=1` in the address turns it on too.
- `?embed=1` hides the page header, toolbar and history, for dashboards or iframes.
- `?theme=dark` or `?theme=light` forces a theme (default follows the viewer's system).
- The data behind it is `status.json` on the `status-data` branch
  (`https://raw.githubusercontent.com/<your-user>/<repo>/status-data/status.json`), if another
  tool wants to read it.

Setup: **Settings → Pages → Build and deployment → Source: GitHub Actions**. The page is public
for a public repo (it only shows what the vendors' status pages already publish).

Files: `site/index.html` (the page), `build-status-page.ps1` (combines each service's
snapshot from `status-to-slack.ps1` into `status.json`), and two jobs in the workflow:
`publish` saves `status.json` to the `status-data` branch on every run (a quick git push; the
branch holds a single commit that is replaced each time), and `deploy-site` redeploys the page
to GitHub Pages only when `site/` changes, hourly, or on a manual run with **deploy_page**.
Deploying Pages every 5 minutes doesn't work: a deployment can take longer than that.

### Acknowledging an incident

When an open incident doesn't affect us, react to its Slack post with ✅ (`:white_check_mark:`;
✔️ and ☑️ also work). Within 5 minutes the page shows the incident as acknowledged, with who
reacted, when the page first saw it, and a comment, and it no longer turns the tile red or amber.
The comment is the newest reply in that post's thread ("Not impacting us" if there's none).
Removing the reaction undoes it; once the incident is resolved it leaves the open list anyway.
Slack still gets every update. Other emoji can be set with the `ACK_EMOJI` variable
(comma-separated names).

This needs a Slack app that can read the channels: a **bot token** with the scopes
`channels:history`, `groups:history`, `channels:read`, `groups:read` and `users:read`, saved as
the repository secret `SLACK_BOT_TOKEN`, and the app added to each vendor channel (and to any
channel where the posts are shared, e.g. #hostingsupport). The `publish` job reads the last 30
days of those channels, only while some incident is open. Without the secret, nothing is
acknowledged.

## Timing: the Cloudflare Worker

GitHub's own schedule is best-effort: on this repo it ran every 3-8 hours instead of every
5 minutes. So a Cloudflare Worker (`cloudflare-worker/trigger.js`) starts the workflow every
5 minutes through GitHub's API, the same as pressing **Run workflow**. The workflow's own
hourly schedule stays as a backup in case the Worker stops.

The Worker signs in as a **GitHub App** owned by the hosting-support org ("Status Pages
Trigger"), so nothing expires. The app has one permission, **Actions: Read and write**, and is
installed on this repository only. The Worker's secrets are `GITHUB_APP_ID` (the App ID) and
`GITHUB_APP_PRIVATE_KEY` (the whole `.pem` file from the app's **Generate a private key**).
On each run it signs a short-lived JWT with the key and swaps it for a 1-hour token.

If the Worker's logs show an error, its message says which step failed: finding the app's
installation (404 = the app isn't installed on this repository), getting a token, or starting
the workflow. To replace the key, generate a new one on the app's settings page, update the
secret, then delete the old key there. Without the two app secrets the Worker falls back to a
`GITHUB_TOKEN` secret (a fine-grained personal token with the same permission), which is how it
worked before.

This only works for a public repo on a free account: a private repo would run out of the
2,000 free Actions minutes a month within a few days.
