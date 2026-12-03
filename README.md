# Equity Audit

A web application for [Letchworth, Baldock & Ashwell (LBD) District Scouts](https://lbd.org.uk). It collects members' postcodes
and ages from Online Scout Manager (OSM) so the District can compare them with the public
[Index of Multiple Deprivation (IMD)](https://www.gov.uk/government/statistics/english-indices-of-deprivation-2019), and see
whether Scouting reaches children and young people in lower-income households.

- [How it works](#how-it-works)
- [What is sent to District](#what-is-sent-to-district)
- [Getting started](#getting-started)
- [Configuration](#configuration)
- [End-to-end tests](#end-to-end-tests)
- [Project structure](#project-structure)
- [Backend and hosting](#backend-and-hosting)
- [CI/CD](#cicd)
- [Contributing](#contributing)

## How it works

1. **Log in:** a section leader logs in to [OSM](https://www.onlinescoutmanager.co.uk) using OAuth 2.0 with PKCE.
2. **Fetch:** the app requests the member records for the section and term they choose.
3. **Process:** the browser extracts postcodes, preferring the member's own address over a contact's, and drops the rest.
4. **Review:** the leader sees what will be shared and can leave members out. Adults and young leaders are excluded.
5. **Submit:** the reduced data goes to the District backend, which checks it against a schema and stores it.

```
OSM ──► authenticate.ts ──► osm-data.ts ──► district-data.ts ──► District backend
        log in              reduce to        submit
                            postcodes/ages
```

**Member records must only be processed in the browser.** The audit is loaded client-side only, through `AuditLoader.tsx`.
Don't move its OSM requests into server components, route handlers or server actions. OSM's responses are relayed to the
browser through the District's API Gateway, which doesn't store them.

## What is sent to District

| Sent | Not sent |
| --- | --- |
| Each included member's OSM member ID, age in years and months, and postcodes | Member names, dates of birth and other contact details |
| Group and section names, IDs and section type | The selected term |
| The leader's name, email address and OSM user ID | Members the leader leaves out |

This data is pseudonymous rather than anonymous: someone with access to the section in OSM could match a member ID to a person.

## Getting started

You need Node.js 22.22.2 or later (or 24.15+, 26+) with [Corepack](https://github.com/nodejs/corepack), and a token for the private Font Awesome
registry, which the District IT lead can provide. Put the token in `.env.yarn`, which is gitignored:

```
FONTAWESOME_NPM_TOKEN=<token>
```

Then install and start the app:

```
corepack yarn install
corepack yarn dev
```

| Command | Purpose |
| --- | --- |
| `corepack yarn dev` | Development server on http://localhost:3000 |
| `corepack yarn build` | Static production build, written to `out/` |
| `corepack yarn test` | Unit tests (Vitest) |
| `corepack yarn e2e` | [End-to-end tests](#end-to-end-tests) |
| `corepack yarn e2e:serve` | The end-to-end stack on http://localhost:3100, to click through by hand |
| `corepack yarn typecheck` | TypeScript |
| `corepack yarn lint` | ESLint |

To work on the audit itself, `e2e:serve` is the easiest way in: it needs no OSM account or District backend.

## Configuration

Defaults are in `.env`. Override them in `.env.local` for development. Deployed builds use `deploy/test.env` or
`deploy/production.env`, with the client ID supplied by the [workflow](#cicd). These values are built into the browser bundle, so they must never hold secrets.

| Variable | Description |
| --- | --- |
| `NEXT_PUBLIC_MANIFEST_URL` | District auth endpoint, which serves OSM's discovery document |
| `NEXT_PUBLIC_ISSUER_URL` | OAuth issuer (OSM) |
| `NEXT_PUBLIC_CLIENT_ID` | OSM OAuth client ID |
| `NEXT_PUBLIC_REDIRECT_URI` | Where OSM returns to after login; must be registered with OSM |
| `NEXT_PUBLIC_SCOPE` | OAuth scopes, e.g. `section:member:read` |
| `NEXT_PUBLIC_DATA_URL` | District endpoint that relays OSM member records |
| `NEXT_PUBLIC_SUBMIT_URL` | District data submission endpoint |

## End-to-end tests

`corepack yarn e2e` drives the built site in a browser against a local copy of the backend. Nothing contacts AWS or OSM,
and all the people in it are invented. It needs Terraform, Python 3.10+, OpenSSL and, once, `corepack yarn playwright install
chromium`. Docker isn't needed.

| Port | What runs there |
| --- | --- |
| 3100 | The static site, built with [`e2e/app.env`](e2e/app.env) |
| 4444 | [`gateway.py`](e2e/gateway.py), standing in for API Gateway |
| 4443 | [`fake_osm.py`](e2e/fake_osm.py), standing in for OSM's login and member data |
| 4566 | [Moto](https://docs.getmoto.org), standing in for AWS, with the `terraform/` module applied to it |

Moto stores HTTP APIs but doesn't serve them, so the gateway reads the deployed routes, CORS rules and Lambda settings back
from Moto and runs the deployed Lambda packages. They run on your local Python rather than AWS's Python 3.12 image, and IAM
permissions aren't enforced, so still review a real `terraform plan` before deploying.

When using `e2e:serve` by hand, first open https://localhost:4444 and https://localhost:4443 and accept the throwaway
certificate, or the audit section will say the service is unavailable.

## Project structure

| Path | Contents |
| --- | --- |
| `src/app/` | Next.js layout, page and global styles |
| `src/components/Audit/AuditLoader.tsx` | Loads the audit in the browser, and handles the backend being down |
| `src/components/Audit/OsmAudit.tsx` | Main audit workflow |
| `src/components/Audit/authenticate.ts` | OAuth login and access token |
| `src/components/Audit/osm-data.ts` | Fetches member records and extracts postcodes |
| `src/components/Audit/district-data.ts` | Submits the reduced data |
| `src/components/` | The other page sections, layout and theme |
| `src/utilities.ts` | Shared helpers (cookies, type guards, JSON types) |
| `terraform/` | The backend, as a Terraform module |
| `e2e/` | End-to-end tests and the local backend |
| `deploy/` | Public build settings for each deployed environment |
| `scripts/` | Builds the site for an environment, and uploads it |
| `.github/` | The CI/CD workflow |

## Backend and hosting

The login, data and submission endpoints under `https://lbd.org.uk/equity` are defined by the Terraform module in
[`terraform/`](terraform/README.md). DistrictInfrastructure deploys it from this repository by git tag, and also owns the
S3/CloudFront hosting that serves the contents of `out/`. While that stack is disabled, the page still loads but the audit
section says the service is unavailable. The API only accepts browser requests from the origins passed to the module,
including `http://localhost:3000`.

## CI/CD

[`cicd.yml`](.github/workflows/cicd.yml) builds the site for one environment, tests those exact files with the
[end-to-end tests](#end-to-end-tests), and deploys the same files. It also runs the unit tests, lint, type checks, Terraform
module tests and workflow checks.

| Trigger | Builds for | Deploys |
| --- | --- | --- |
| Pull request | test | No |
| Push to `main` | test | To test |
| Run by hand from `main` | test or production, as chosen | To the chosen environment |

Deploying uploads to S3 and then invalidates CloudFront. Old hashed assets are kept, so pages that are already open keep working.

Pull requests always run on GitHub's machines, because this repository is public. Pull requests from forks can't read the
Font Awesome token, so only the Terraform and workflow checks run on them.

### Setting it up

| Where | Name | Value |
| --- | --- | --- |
| Repository secret, and Dependabot secret | `FONTAWESOME_NPM_TOKEN` | Needed by every job that installs packages |
| Repository variable | `SITE_RUNNER_LABEL` | Label of the District's own runner; without it, GitHub's machines build the site |
| Repository variable | `SITE_DEPLOY_ENABLED` | `true` once the AWS stack exists; nothing deploys until then |
| Variable on the `test` and `production` environments | `OSM_CLIENT_ID` | That environment's OSM OAuth client ID |
| Variables on the `test` and `production` environments | `AWS_DEPLOY_ROLE_ARN`, `S3_BUCKET`, `CLOUDFRONT_DISTRIBUTION_ID` | The `equity_deploy` output in DistrictInfrastructure |

Restrict both environments to the `main` branch, and require a reviewer for `production`. Production runs then ask for
approval twice: before the build, which reads the client ID, and before the deployment. The redirect URIs in `deploy/*.env`
must be registered with OSM.

## Contributing

1. Create a branch, or fork the repository and create one there.
2. Make your changes, and check that `test`, `e2e`, `typecheck` and `lint` pass.
3. Open a pull request against `main` that describes the change.

For questions or development credentials, contact the District IT lead.
