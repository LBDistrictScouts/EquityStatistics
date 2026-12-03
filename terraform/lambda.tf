locals {
  submit_route           = { method = "POST", path = "/submit" }
  auth_route             = { method = "POST", path = "/token" }
  well_known_route       = { method = "GET", path = "/auth/.well-known/openid-configuration" }
  resource_route_options = { method = "OPTIONS", path = "/resource" }
  resource_route         = { method = "GET", path = "/resource" }
  data_route             = { method = "POST", path = "/data" }

  api_url = "https://${data.aws_api_gateway_domain_name.api.domain_name}/${var.api_base_path}"

  lambdas = {
    well_known = {
      function_name = var.well_known_function_name
      role_name     = var.well_known_role_name
      source_dir    = "${path.module}/app"
      package_key   = "equity-app.zip"
    }
    data_submission = {
      function_name = var.data_submission_function_name
      role_name     = var.data_submission_role_name
      source_dir    = "${path.module}/data-submission"
      package_key   = "data-submission.zip"
    }
  }
}

# Fixed file modes and exclusions keep the package hash stable while the code is unchanged.
data "archive_file" "lambda" {
  for_each = local.lambdas

  type             = "zip"
  source_dir       = each.value.source_dir
  output_path      = "${path.module}/${each.value.package_key}"
  output_file_mode = "0644"
  excludes = setunion(
    ["venv", ".venv", "tests", ".pytest_cache", "__pycache__", ".DS_Store", "requirements.txt", "requirements-test.txt"],
    [for name in fileset(each.value.source_dir, "**") : name
    if can(regex("(^|/)(__pycache__|\\.pytest_cache|\\.DS_Store)(/|$)|\\.py[co]$", name))]
  )
}

resource "aws_s3_object" "lambda" {
  for_each = local.lambdas

  bucket = aws_s3_bucket.equity_bucket.id
  key    = each.value.package_key
  source = data.archive_file.lambda[each.key].output_path
  etag   = data.archive_file.lambda[each.key].output_md5
}

resource "aws_iam_role" "lambda" {
  for_each = local.lambdas

  name = each.value.role_name
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_basic" {
  for_each = local.lambdas

  role       = aws_iam_role.lambda[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_cloudwatch_log_group" "lambda" {
  for_each = local.lambdas

  name              = "/aws/lambda/${each.value.function_name}"
  retention_in_days = var.log_retention_days
}

# Serves OSM's discovery document with the token and userinfo endpoints pointed at this API.
resource "aws_lambda_function" "well_known" {
  function_name    = var.well_known_function_name
  role             = aws_iam_role.lambda["well_known"].arn
  runtime          = "python3.12"
  architectures    = ["arm64"]
  handler          = "equity.lambda_handler"
  s3_bucket        = aws_s3_object.lambda["well_known"].bucket
  s3_key           = aws_s3_object.lambda["well_known"].key
  source_code_hash = data.archive_file.lambda["well_known"].output_base64sha256

  environment {
    variables = {
      BASE_URL            = trimprefix(var.osm_url, "https://")
      WELL_KNOWN_URL      = "${var.osm_url}/.well-known/openid-configuration"
      ISSUER_URL          = var.osm_url
      TOKEN_URL           = "${local.api_url}${local.auth_route.path}"
      RESOURCE_URL        = "${local.api_url}${local.resource_route.path}"
      WELL_KNOWN_RESOURCE = "/.well-known/openid-configuration"
      LOG_LEVEL           = var.log_level
    }
  }
}

# Validates submissions against the JSON schema and writes them to the data bucket.
resource "aws_lambda_function" "data_submission" {
  function_name    = var.data_submission_function_name
  role             = aws_iam_role.lambda["data_submission"].arn
  runtime          = "python3.12"
  architectures    = ["arm64"]
  handler          = "data.lambda_handler"
  s3_bucket        = aws_s3_object.lambda["data_submission"].bucket
  s3_key           = aws_s3_object.lambda["data_submission"].key
  source_code_hash = data.archive_file.lambda["data_submission"].output_base64sha256

  environment {
    variables = {
      S3_DATA_BUCKET = aws_s3_bucket.equity_data_bucket.bucket
      LOG_LEVEL      = var.log_level
    }
  }
}
