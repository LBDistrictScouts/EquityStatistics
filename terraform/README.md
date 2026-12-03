# Equity Audit backend

Terraform module for the API behind the web app: an API Gateway HTTP API, the Lambda functions that serve OSM's
discovery document and store submissions, and their S3 buckets. It doesn't host the website.

```hcl
module "equity_app" {
  source = "git::https://github.com/LBDistrictScouts/EquityStatistics.git//terraform?ref=terraform-v1.0.0"

  api_name         = "Equity API"
  api_domain       = "example.org" # an existing API Gateway custom domain
  allowed_origins  = ["https://equity.example.org", "http://localhost:3000"]
  code_bucket_name = "example-equity-code"
  data_bucket_name = "example-equity-data"

  providers = {
    aws     = aws
    archive = archive
  }
}
```

Those five inputs are required. The rest, in [variables.tf](variables.tf), have defaults. This repository is public, so
keep deployment-specific values in the calling configuration.

## Releasing a change

Callers pin a tag, so a change reaches them only when you push a new `terraform-vX.Y.Z` tag and update their `ref`.

## Testing

The tests mock AWS, so they need no credentials:

```
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform test
```
