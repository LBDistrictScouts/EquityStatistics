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
| `corepack yarn typecheck` | TypeScript |
| `corepack yarn lint` | ESLint |

## Configuration

The `NEXT_PUBLIC_*` values in `.env` are built into the browser bundle, so they must never hold secrets. Override them
for production in `.env.production` or the build environment.

## Backend

The sign-in, data and submission endpoints under `https://lbd.org.uk/equity` are defined by the Terraform module in
[`terraform/`](terraform/README.md). DistrictInfrastructure deploys it from this repository by git tag, and also owns the
S3/CloudFront hosting. While that stack is disabled, the page still loads but the audit section says the service is
unavailable. The API only accepts browser requests from the origins passed to the module, including `http://localhost:3000`.
