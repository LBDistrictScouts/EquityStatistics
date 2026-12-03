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
  api_domain       = "localhost:4444"
  allowed_origins  = ["http://localhost:3100"]
  code_bucket_name = "e2e-equity-code"
  data_bucket_name = "e2e-equity-data"
  osm_url          = "https://localhost:4443"
}
