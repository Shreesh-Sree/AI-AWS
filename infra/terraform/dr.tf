resource "aws_kms_key" "platform_dr" {
  provider                = aws.dr
  count                   = var.dr_enabled ? 1 : 0
  description             = "DR region KMS key for GrievanceFlow"
  deletion_window_in_days = var.kms_deletion_window_days
  enable_key_rotation     = true
}

resource "aws_kms_alias" "platform_dr" {
  provider      = aws.dr
  count         = var.dr_enabled ? 1 : 0
  name          = "alias/${local.prefix}-platform-dr"
  target_key_id = aws_kms_key.platform_dr[0].key_id
}

resource "aws_s3_bucket" "raw_media_dr" {
  provider = aws.dr
  count    = var.dr_enabled ? 1 : 0
  bucket   = "${local.prefix}-raw-media-dr"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "raw_media_dr" {
  provider = aws.dr
  count    = var.dr_enabled ? 1 : 0
  bucket   = aws_s3_bucket.raw_media_dr[0].id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.platform_dr[0].arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "raw_media_dr" {
  provider                = aws.dr
  count                   = var.dr_enabled ? 1 : 0
  bucket                  = aws_s3_bucket.raw_media_dr[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_iam_role" "s3_replication" {
  count = var.dr_enabled ? 1 : 0
  name  = "${local.prefix}-s3-replication-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "s3.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

data "aws_iam_policy_document" "s3_replication" {
  count = var.dr_enabled ? 1 : 0

  statement {
    effect = "Allow"
    actions = [
      "s3:GetReplicationConfiguration",
      "s3:ListBucket",
    ]
    resources = [aws_s3_bucket.raw_media.arn]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionTagging",
    ]
    resources = ["${aws_s3_bucket.raw_media.arn}/*"]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags",
    ]
    resources = ["${aws_s3_bucket.raw_media_dr[0].arn}/*"]
  }
}

resource "aws_iam_role_policy" "s3_replication" {
  count  = var.dr_enabled ? 1 : 0
  role   = aws_iam_role.s3_replication[0].id
  name   = "${local.prefix}-s3-replication-inline"
  policy = data.aws_iam_policy_document.s3_replication[0].json
}

resource "aws_s3_bucket_versioning" "raw_media_dr" {
  provider = aws.dr
  count    = var.dr_enabled ? 1 : 0
  bucket   = aws_s3_bucket.raw_media_dr[0].id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_replication_configuration" "raw_media" {
  count  = var.dr_enabled ? 1 : 0
  bucket = aws_s3_bucket.raw_media.id
  role   = aws_iam_role.s3_replication[0].arn

  rule {
    id     = "raw-media-to-dr"
    status = "Enabled"

    destination {
      bucket        = aws_s3_bucket.raw_media_dr[0].arn
      storage_class = "STANDARD"
    }
  }
}
