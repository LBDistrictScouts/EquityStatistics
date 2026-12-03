# Lets one GitHub Actions environment publish the website, using short-lived credentials instead of stored keys.
locals {
  site_deploy = var.site_deploy == null ? {} : { site = var.site_deploy }
}

data "aws_iam_policy_document" "site_deploy_trust" {
  for_each = local.site_deploy

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [each.value.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${each.value.github_repository}:environment:${each.value.github_environment}"]
    }
  }
}

data "aws_iam_policy_document" "site_deploy" {
  for_each = local.site_deploy

  statement {
    sid       = "ListSite"
    actions   = ["s3:ListBucket"]
    resources = [each.value.bucket_arn]
  }

  statement {
    sid       = "PublishSite"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["${each.value.bucket_arn}/*"]
  }

  statement {
    sid       = "InvalidateCache"
    actions   = ["cloudfront:CreateInvalidation"]
    resources = [each.value.distribution_arn]
  }
}

resource "aws_iam_role" "site_deploy" {
  for_each = local.site_deploy

  name               = each.value.role_name
  assume_role_policy = data.aws_iam_policy_document.site_deploy_trust[each.key].json
}

resource "aws_iam_role_policy" "site_deploy" {
  for_each = local.site_deploy

  name   = "publish-site"
  role   = aws_iam_role.site_deploy[each.key].id
  policy = data.aws_iam_policy_document.site_deploy[each.key].json
}
