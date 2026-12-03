# Deployment-specific values: the caller must supply these.

variable "api_name" {
  description = "Name of the API Gateway HTTP API."
  type        = string
}

variable "api_domain" {
  description = "Existing API Gateway custom domain that the API is mapped onto, e.g. example.org."
  type        = string
}

variable "allowed_origins" {
  description = "Origins allowed to call the API from a browser: the deployed site and any local development URLs."
  type        = list(string)

  validation {
    condition     = length(var.allowed_origins) > 0 && !contains(var.allowed_origins, "*")
    error_message = "allowed_origins must list at least one explicit origin; the API handles member data, so \"*\" is not allowed."
  }
}

variable "code_bucket_name" {
  description = "Name of the S3 bucket holding the Lambda packages."
  type        = string
}

variable "data_bucket_name" {
  description = "Name of the S3 bucket that receives submitted audit data."
  type        = string
}

# Settings with defaults that suit most deployments.

variable "api_base_path" {
  description = "Path on api_domain under which the API is served. The web app's NEXT_PUBLIC_* URLs must match."
  type        = string
  default     = "equity"
}

variable "environments" {
  description = "API stages to create."
  type        = set(string)
  default     = ["dev", "prod"]
}

variable "live_environment" {
  description = "Stage that api_domain is mapped to."
  type        = string
  default     = "prod"

  validation {
    condition     = contains(var.environments, var.live_environment)
    error_message = "live_environment must be one of environments."
  }
}

variable "osm_url" {
  description = "Base URL of Online Scout Manager, without a trailing slash."
  type        = string
  default     = "https://www.onlinescoutmanager.co.uk"

  validation {
    condition     = can(regex("^https://[^/]+$", var.osm_url))
    error_message = "osm_url must be an https:// origin with no path or trailing slash."
  }
}

variable "well_known_function_name" {
  description = "Name of the Lambda function that serves the OpenID discovery document."
  type        = string
  default     = "EquityWellKnownAuthServerless"
}

variable "well_known_role_name" {
  description = "Name of the discovery function's IAM role."
  type        = string
  default     = "equity_well_known_serverless_lambda"
}

variable "data_submission_function_name" {
  description = "Name of the Lambda function that validates and stores submissions."
  type        = string
  default     = "EquityDataSubmissionServerless"
}

variable "data_submission_role_name" {
  description = "Name of the submission function's IAM role."
  type        = string
  default     = "equity_data_serverless_lambda"
}

variable "data_write_policy_name" {
  description = "Name of the IAM policy that lets the submission function write to the data bucket."
  type        = string
  default     = "EquityS3WritePolicy"
}

variable "access_log_group_prefix" {
  description = "Prefix for the API access log groups; the stage name is appended."
  type        = string
  default     = "/aws/api_gw/equity_stats_api"
}

variable "log_level" {
  description = "Log level for both Lambda functions."
  type        = string
  default     = "WARNING"
}

variable "log_retention_days" {
  description = "Days to keep Lambda and API access logs."
  type        = number
  default     = 30
}

variable "site_deploy" {
  description = "Creates a role that lets a GitHub Actions environment publish the website to an existing bucket and CloudFront distribution. Null creates none."
  type = object({
    role_name          = string
    github_repository  = string # owner/name
    github_environment = string
    oidc_provider_arn  = string
    bucket_arn         = string
    distribution_arn   = string
  })
  default = null
}
