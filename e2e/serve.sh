#!/bin/sh
# Runs the whole stack locally until interrupted. By default it first builds the site with e2e/app.env.
# To test a finished build, set E2E_SITE_DIR to its folder and E2E_ENV_FILE to the settings it was built with.
set -eu
cd "$(dirname "$0")/.."
mkdir -p .e2e

if ! cmp -s e2e/requirements.txt .e2e/venv/requirements.txt; then
    rm -rf .e2e/venv
    python3 -m venv .e2e/venv
    .e2e/venv/bin/pip install --quiet --disable-pip-version-check -r e2e/requirements.txt
    cp e2e/requirements.txt .e2e/venv/requirements.txt
fi

set -a
. "./${E2E_ENV_FILE:-e2e/app.env}"
set +a

if [ -z "${E2E_SITE_DIR:-}" ]; then
    NEXT_OUT_DIR=.e2e/site corepack yarn build
fi

exec .e2e/venv/bin/python e2e/backend.py
