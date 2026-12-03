# Lambda packages
resource "aws_s3_bucket" "equity_bucket" {
  bucket = var.code_bucket_name
}

# Submitted audit data
resource "aws_s3_bucket" "equity_data_bucket" {
  bucket = var.data_bucket_name
}

data "aws_iam_policy_document" "data_write" {
  statement {
    effect    = "Allow"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.equity_data_bucket.arn}/*"]
  }

  statement {
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.equity_data_bucket.arn]
  }
}

resource "aws_iam_policy" "data_write" {
  name        = var.data_write_policy_name
  description = "Allows Lambda functions to write to the equity-data S3 bucket."
  policy      = data.aws_iam_policy_document.data_write.json
}

resource "aws_iam_role_policy_attachment" "data_write" {
  role       = aws_iam_role.lambda["data_submission"].name
  policy_arn = aws_iam_policy.data_write.arn
}
