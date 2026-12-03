resource "aws_apigatewayv2_api" "api_gateway" {
  name          = var.api_name
  protocol_type = "HTTP"

  cors_configuration {
    allow_origins = var.allowed_origins
    allow_headers = ["Content-Type", "Authorization", "Accept", "Access-Control-Allow-Methods", "Access-Control-Allow-Origin", "Access-Control-Allow-Headers"]
    allow_methods = ["OPTIONS", "GET", "POST"]
  }
}

resource "aws_cloudwatch_log_group" "gateway_log_group" {
  name = "/aws/api-gateway/${aws_apigatewayv2_api.api_gateway.id}"

  retention_in_days = 1
}

resource "aws_apigatewayv2_integration" "auth_route_http_integration" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  integration_uri    = "${var.osm_url}/oauth/openid/token"
  integration_type   = "HTTP_PROXY"
  integration_method = "POST"
}

resource "aws_apigatewayv2_route" "auth_route" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  route_key = "${local.auth_route.method} ${local.auth_route.path}"
  target    = "integrations/${aws_apigatewayv2_integration.auth_route_http_integration.id}"
}

resource "aws_apigatewayv2_integration" "well_known_route_integration" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  integration_uri  = aws_lambda_function.well_known.invoke_arn
  integration_type = "AWS_PROXY"

  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "well_known_route" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  route_key = "${local.well_known_route.method} ${local.well_known_route.path}"
  target    = "integrations/${aws_apigatewayv2_integration.well_known_route_integration.id}"
}

resource "aws_apigatewayv2_integration" "data_route_http_integration" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  integration_uri    = "${var.osm_url}/ext/members/contact/grid/?action=getMembers"
  integration_type   = "HTTP_PROXY"
  integration_method = "POST"
}

resource "aws_apigatewayv2_route" "data_route" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  route_key = "${local.data_route.method} ${local.data_route.path}"
  target    = "integrations/${aws_apigatewayv2_integration.data_route_http_integration.id}"
}

resource "aws_apigatewayv2_integration" "resource_route_http_integration" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  integration_uri    = "${var.osm_url}/oauth/resource"
  integration_type   = "HTTP_PROXY"
  integration_method = "GET"
}

resource "aws_apigatewayv2_route" "resource_route" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  route_key = "${local.resource_route.method} ${local.resource_route.path}"
  target    = "integrations/${aws_apigatewayv2_integration.resource_route_http_integration.id}"
}

resource "aws_apigatewayv2_integration" "resource_route_options_http_integration" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  integration_uri    = "${var.osm_url}/oauth/resource"
  integration_type   = "HTTP_PROXY"
  integration_method = "OPTIONS"
}

resource "aws_apigatewayv2_route" "resource_route_options" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  route_key = "${local.resource_route_options.method} ${local.resource_route_options.path}"
  target    = "integrations/${aws_apigatewayv2_integration.resource_route_options_http_integration.id}"
}

resource "aws_apigatewayv2_integration" "submit_route_integration" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  integration_uri  = aws_lambda_function.data_submission.invoke_arn
  integration_type = "AWS_PROXY"

  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "submit_route" {
  api_id = aws_apigatewayv2_api.api_gateway.id

  route_key = "${local.submit_route.method} ${local.submit_route.path}"
  target    = "integrations/${aws_apigatewayv2_integration.submit_route_integration.id}"
}

resource "aws_lambda_permission" "submit_route_lambda_permission" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.data_submission.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.api_gateway.execution_arn}/*"
}

resource "aws_lambda_permission" "well_known_route_lambda_permission" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.well_known.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.api_gateway.execution_arn}/*"
}

resource "aws_apigatewayv2_stage" "api_environment" {
  for_each = var.environments

  api_id = aws_apigatewayv2_api.api_gateway.id

  name        = "${var.api_base_path}_api_${each.value}"
  auto_deploy = true

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_gw_log_group[each.value].arn

    format = jsonencode({
      requestId               = "$context.requestId"
      sourceIp                = "$context.identity.sourceIp"
      requestTime             = "$context.requestTime"
      protocol                = "$context.protocol"
      httpMethod              = "$context.httpMethod"
      resourcePath            = "$context.resourcePath"
      routeKey                = "$context.routeKey"
      status                  = "$context.status"
      responseLength          = "$context.responseLength"
      integrationErrorMessage = "$context.integrationErrorMessage"
      }
    )
  }
}

resource "aws_cloudwatch_log_group" "api_gw_log_group" {
  for_each = var.environments

  name = "${var.access_log_group_prefix}/${each.value}"

  retention_in_days = var.log_retention_days
}

data "aws_api_gateway_domain_name" "api" {
  domain_name = var.api_domain
}

resource "aws_apigatewayv2_api_mapping" "equity_api_domain_mapping" {
  api_id          = aws_apigatewayv2_api.api_gateway.id
  stage           = aws_apigatewayv2_stage.api_environment[var.live_environment].id
  domain_name     = data.aws_api_gateway_domain_name.api.domain_name
  api_mapping_key = var.api_base_path
}
