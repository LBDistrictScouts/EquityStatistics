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

## Letting GitHub Actions deploy the website

Set `site_deploy` to create a role that a GitHub Actions workflow can assume without stored AWS keys. Only jobs in the given
repository and GitHub environment can use it, and it can only update the given bucket and invalidate the given distribution.
The bucket, distribution and GitHub OIDC provider must already exist.

```hcl
  site_deploy = {
    role_name          = "example-equity-deploy"
    github_repository  = "example/equity"
    github_environment = "production"
    oidc_provider_arn  = aws_iam_openid_connect_provider.github.arn
    bucket_arn         = aws_s3_bucket.site.arn
    distribution_arn   = aws_cloudfront_distribution.site.arn
  }
```

The role's ARN is the `site_deploy_role_arn` output.

## Releasing a change

Callers pin a tag, so a change reaches them only when you push a new `terraform-vX.Y.Z` tag and update their `ref`.

## Testing

The tests mock AWS, so they need no credentials:

```
terraform -chdir=terraform init -backend=false
terraform -chdir=terraform test
```
