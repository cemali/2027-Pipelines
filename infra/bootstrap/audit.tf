# --- Audit log and evidence (optional, off by default) -----------------------

# CloudTrail records who did what in the AWS account. The pipeline stores its scan
# reports in the same bucket, because GitHub deletes them after 90 days by default.

locals {
  audit_bucket = "${var.app_name}-audit-${local.account_id}"
  trail_name   = "${var.app_name}-audit"
  trail_arn    = "arn:aws:cloudtrail:${var.region}:${local.account_id}:trail/${local.trail_name}"
}

resource "aws_s3_bucket" "audit" {
  count = var.audit_log ? 1 : 0

  bucket = local.audit_bucket
}

resource "aws_s3_bucket_public_access_block" "audit" {
  count = var.audit_log ? 1 : 0

  bucket                  = aws_s3_bucket.audit[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Keeps the original when somebody overwrites or deletes a file.
resource "aws_s3_bucket_versioning" "audit" {
  count = var.audit_log ? 1 : 0

  bucket = aws_s3_bucket.audit[0].id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "audit" {
  count = var.audit_log ? 1 : 0

  bucket = aws_s3_bucket.audit[0].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "audit" {
  count = var.audit_log ? 1 : 0

  bucket = aws_s3_bucket.audit[0].id

  rule {
    id     = "delete-after-retention"
    status = "Enabled"
    filter {}

    expiration {
      days = var.audit_retention_days
    }

    noncurrent_version_expiration {
      noncurrent_days = var.audit_retention_days
    }
  }

  depends_on = [aws_s3_bucket_versioning.audit]
}

data "aws_iam_policy_document" "audit_bucket" {
  count = var.audit_log ? 1 : 0

  statement {
    sid       = "DenyPlainHttp"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.audit[0].arn, "${aws_s3_bucket.audit[0].arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }

  statement {
    sid       = "CloudTrailChecksTheBucket"
    actions   = ["s3:GetBucketAcl"]
    resources = [aws_s3_bucket.audit[0].arn]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }

  statement {
    sid       = "CloudTrailWritesLogs"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.audit[0].arn}/AWSLogs/${local.account_id}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }
}

resource "aws_s3_bucket_policy" "audit" {
  count = var.audit_log ? 1 : 0

  bucket = aws_s3_bucket.audit[0].id
  policy = data.aws_iam_policy_document.audit_bucket[0].json
}

resource "aws_cloudtrail" "audit" {
  count = var.audit_log ? 1 : 0

  name                       = local.trail_name
  s3_bucket_name             = aws_s3_bucket.audit[0].id
  is_multi_region_trail      = true
  enable_log_file_validation = true

  depends_on = [aws_s3_bucket_policy.audit]
}

# The build job may add evidence. It can't read, list or delete any.
data "aws_iam_policy_document" "evidence" {
  count = var.audit_log ? 1 : 0

  statement {
    sid       = "AddEvidence"
    actions   = ["s3:PutObject"]
    resources = ["${aws_s3_bucket.audit[0].arn}/evidence/*"]
  }
}

resource "aws_iam_role_policy" "evidence" {
  count = var.audit_log ? 1 : 0

  name   = "add-evidence"
  role   = aws_iam_role.build.id
  policy = data.aws_iam_policy_document.evidence[0].json
}
