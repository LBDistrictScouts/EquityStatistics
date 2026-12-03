# Runs offline: every AWS call is mocked.
mock_provider "aws" {
  mock_data "aws_api_gateway_domain_name" {
    defaults = { domain_name = "example.org" }
  }
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::123456789012:role/test" }
  }
  mock_resource "aws_iam_policy" {
    defaults = { arn = "arn:aws:iam::123456789012:policy/test" }
  }
  mock_resource "aws_cloudwatch_log_group" {
    defaults = { arn = "arn:aws:logs:eu-west-1:123456789012:log-group:test" }
  }
  mock_resource "aws_apigatewayv2_api" {
    defaults = { execution_arn = "arn:aws:execute-api:eu-west-1:123456789012:test" }
  }
  mock_resource "aws_lambda_function" {
    defaults = { invoke_arn = "arn:aws:apigateway:eu-west-1:lambda:path/2015-03-31/functions/test/invocations" }
  }
}

variables {
  api_name         = "Test API"
  api_domain       = "example.org"
  allowed_origins  = ["https://equity.example.org"]
  code_bucket_name = "example-equity-code"
  data_bucket_name = "example-equity-data"
}

run "uses_caller_values" {
  command = apply

  assert {
    condition     = output.api_url == "https://example.org/equity"
    error_message = "api_url should combine the domain and base path."
  }
  assert {
    condition     = aws_lambda_function.well_known.environment[0].variables.TOKEN_URL == "https://example.org/equity/token"
    error_message = "The discovery document must point at this API's token route."
  }
  assert {
    condition     = aws_lambda_function.well_known.environment[0].variables.BASE_URL == "www.onlinescoutmanager.co.uk"
    error_message = "BASE_URL must be a bare hostname."
  }
  assert {
    condition     = aws_lambda_function.data_submission.environment[0].variables.S3_DATA_BUCKET == "example-equity-data"
    error_message = "Submissions must go to the caller's bucket."
  }
  assert {
    condition     = aws_apigatewayv2_api.api_gateway.cors_configuration[0].allow_origins == toset(["https://equity.example.org"])
    error_message = "CORS origins must come from the caller."
  }
}

run "rejects_wildcard_origin" {
  command = plan
  variables {
    allowed_origins = ["*"]
  }
  expect_failures = [var.allowed_origins]
}

run "rejects_unknown_live_environment" {
  command = plan
  variables {
    live_environment = "staging"
  }
  expect_failures = [var.live_environment]
}

run "no_deploy_role_by_default" {
  command = plan

  assert {
    condition     = length(aws_iam_role.site_deploy) == 0
    error_message = "The deploy role is opt-in."
  }
}

run "deploy_role_trusts_one_environment" {
  command = plan

  variables {
    site_deploy = {
      role_name          = "example-deploy"
      github_repository  = "example/equity"
      github_environment = "production"
      oidc_provider_arn  = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
      bucket_arn         = "arn:aws:s3:::example-site"
      distribution_arn   = "arn:aws:cloudfront::123456789012:distribution/EXAMPLE"
    }
  }

  assert {
    condition = anytrue([
      for condition in data.aws_iam_policy_document.site_deploy_trust["site"].statement[0].condition :
      condition.variable == "token.actions.githubusercontent.com:sub" && condition.test == "StringEquals" &&
      toset(condition.values) == toset(["repo:example/equity:environment:production"])
    ])
    error_message = "Only the named environment of the named repository may assume the deploy role."
  }
}
