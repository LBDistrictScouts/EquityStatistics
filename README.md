# Equity Audit

Letchworth, Baldock & Ashwell Scouts' equity audit: a [Next.js](https://nextjs.org) app that reads section
data from Online Scout Manager (OSM), reduces it to ages and postcodes in the browser, and submits the result to District.

**Member data must stay in the browser.** The audit (`src/components/Audit`) is loaded client-side only, through
`AuditLoader.tsx`. Don't move its OSM requests into server components, route handlers or server actions.

## Setup

The icons come from a private Font Awesome registry. Create `.env.yarn` (gitignored) containing:

```
FONTAWESOME_NPM_TOKEN=<token>
```

Then install with the Yarn version pinned in `package.json`:

```
corepack yarn install
```

## Scripts

| Command | Purpose |
| --- | --- |
| `corepack yarn dev` | Development server on http://localhost:3000 |
| `corepack yarn build` | Static production build, written to `out/` |
| `corepack yarn test` | Tests (Vitest) |
| `corepack yarn e2e` | End-to-end tests (see below) |
| `corepack yarn e2e:serve` | The end-to-end stack on http://localhost:3100, to click through by hand |
| `corepack yarn typecheck` | TypeScript |
| `corepack yarn lint` | ESLint |

## Configuration

The `NEXT_PUBLIC_*` values in `.env` are built into the browser bundle, so they must never hold secrets. Override them
for production in `.env.production` or the build environment.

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

## Backend

The sign-in, data and submission endpoints under `https://lbd.org.uk/equity` are defined by the Terraform module in
[`terraform/`](terraform/README.md). DistrictInfrastructure deploys it from this repository by git tag, and also owns the
S3/CloudFront hosting. While that stack is disabled, the page still loads but the audit section says the service is
unavailable. The API only accepts browser requests from the origins passed to the module, including `http://localhost:3000`.
