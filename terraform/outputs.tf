output "api_url" {
  description = "Base URL of the API on the custom domain."
  value       = local.api_url
}

output "data_bucket_name" {
  description = "Name of the bucket that receives submitted audit data."
  value       = aws_s3_bucket.equity_data_bucket.bucket
}

output "data_bucket_arn" {
  description = "ARN of the bucket that receives submitted audit data."
  value       = aws_s3_bucket.equity_data_bucket.arn
}
