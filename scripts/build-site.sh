#!/bin/sh
# Builds the site for one environment into out/. Usage: scripts/build-site.sh test|production
set -eu
cd "$(dirname "$0")/.."

settings="deploy/${1:?Usage: scripts/build-site.sh test|production}.env"
: "${NEXT_PUBLIC_CLIENT_ID:?Set NEXT_PUBLIC_CLIENT_ID to the OSM client ID for $1}"
export NEXT_PUBLIC_CLIENT_ID

set -a
. "./$settings"
set +a
exec corepack yarn build
