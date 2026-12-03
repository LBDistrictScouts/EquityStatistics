#!/bin/sh
# Uploads out/ to S3 and clears CloudFront's cache. Needs AWS credentials, S3_BUCKET and CLOUDFRONT_DISTRIBUTION_ID.
set -eu
cd "$(dirname "$0")/.."

: "${S3_BUCKET:?Set S3_BUCKET}"
: "${CLOUDFRONT_DISTRIBUTION_ID:?Set CLOUDFRONT_DISTRIBUTION_ID}"
test -s out/index.html
test -d out/_next/static

# File names under _next/static change with their contents. They go first so a new page never refers to a missing file,
# and old ones stay so that pages already open keep working.
aws s3 sync out/_next/static "s3://$S3_BUCKET/_next/static" --only-show-errors \
    --cache-control "public, max-age=31536000, immutable"
aws s3 sync out "s3://$S3_BUCKET" --delete --exclude "_next/static/*" --only-show-errors \
    --cache-control "public, max-age=60"

aws cloudfront create-invalidation --distribution-id "$CLOUDFRONT_DISTRIBUTION_ID" --paths "/*" \
    --query Invalidation.Id --output text
