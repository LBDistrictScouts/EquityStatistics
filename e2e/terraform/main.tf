# Applies the real module to Moto. Never point this at AWS: the credentials and endpoints are fake on purpose.
terraform {
  backend "local" {
    path = "../../.e2e/terraform.tfstate"
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.64"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4.0"
    }
  }
}

# Set by backend.py from the settings the site was built with.
variable "api_domain" {
  type = string
}

variable "api_base_path" {
  type = string
}

variable "site_origin" {
  type = string
}

variable "osm_url" {
  type = string
}

locals {
  moto = "http://localhost:4566"
}

provider "aws" {
  region                      = "eu-west-1"
  access_key                  = "testing"
  secret_key                  = "testing"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true

  endpoints {
    apigateway   = local.moto
    apigatewayv2 = local.moto
    iam          = local.moto
    lambda       = local.moto
    logs         = local.moto
    s3           = local.moto
    sts          = local.moto
  }
}

module "equity_app" {
  source = "../../terraform"

  api_name         = "Equity E2E"
  api_domain       = var.api_domain
  api_base_path    = var.api_base_path
  allowed_origins  = [var.site_origin]
  code_bucket_name = "e2e-equity-code"
  data_bucket_name = "e2e-equity-data"
  osm_url          = var.osm_url

  site_deploy = {
    role_name          = "e2e-equity-deploy"
    github_repository  = "example/equity"
    github_environment = "test"
    oidc_provider_arn  = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
    bucket_arn         = "arn:aws:s3:::e2e-equity-site"
    distribution_arn   = "arn:aws:cloudfront::123456789012:distribution/E2E"
  }
}
