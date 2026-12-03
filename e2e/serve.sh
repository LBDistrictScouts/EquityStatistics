#!/bin/sh
# Builds the site against the local backend, then runs the whole stack until interrupted.
set -eu
cd "$(dirname "$0")/.."
mkdir -p .e2e

if ! cmp -s e2e/requirements.txt .e2e/venv/requirements.txt; then
    rm -rf .e2e/venv
    python3 -m venv .e2e/venv
    .e2e/venv/bin/pip install --quiet --disable-pip-version-check -r e2e/requirements.txt
    cp e2e/requirements.txt .e2e/venv/requirements.txt
fi

(set -a; . e2e/app.env; set +a; corepack yarn build)

exec .e2e/venv/bin/python e2e/backend.py
