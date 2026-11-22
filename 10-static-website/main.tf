# Use of data.tf file for datasources.
# Datasource is a way to GET values before any resource creation.
# For example VPC, EC2 AMI, etc.

# We can separate data.tf into more targeted resources for big infrastructures.
# Example vpc.tf, instance.tf, network.tf, etc.
# Terraform will process every .tf file so you can split as many files as you desire.

# Implemented AWS SSO (best practice) to use AWS resources.
# Added profile = "terraform-sso" on provider section in provider.tf file.
# The session will expire each 1 hour, so you need reauthenticate with: aws sso login --profile terraform-sso


# S3 bucket for static website hosting
resource "aws_s3_bucket" "tf_s3_static_website" {
  bucket_prefix = var.bucket_prefix
  force_destroy = true # Allows terraform destroy to delete non-empty buckets
  tags          = var.common_tags
}

# Make S3 bucket private
resource "aws_s3_bucket_public_access_block" "tf_s3_pub_access_block" {
  bucket = aws_s3_bucket.tf_s3_static_website.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Origin Access Control for CloudFront
resource "aws_cloudfront_origin_access_control" "tf_cf_orig_access_control" {
  name                              = "oac-${var.bucket_prefix}"
  description                       = "Origin Access Control for static website"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_s3_bucket_policy" "tf-s3-policy" {
  bucket = aws_s3_bucket.tf_s3_static_website.id
  depends_on = [aws_s3_bucket_public_access_block.tf_s3_pub_access_block]
  policy     = data.aws_iam_policy_document.s3_cloudfront_policy.json
}

# Upload website files to S3
resource "aws_s3_object" "tf_s3_objects" {
  for_each = fileset("${path.module}/www", "**/*")

  bucket = aws_s3_bucket.tf_s3_static_website.id
  key    = each.value
  source = "${path.module}/www/${each.value}"
  etag   = filemd5("${path.module}/www/${each.value}")
  content_type = lookup(local.mime_types, element(split(".", each.value), length(split(".", each.value)) - 1), "application/octet-stream")
}

# CloudFront Distribution
resource "aws_cloudfront_distribution" "tf_s3_distribution" {
  origin {
    domain_name              = aws_s3_bucket.tf_s3_static_website.bucket_regional_domain_name
    origin_id                = local.s3_origin_id
    origin_access_control_id = aws_cloudfront_origin_access_control.tf_cf_orig_access_control.id
  }

  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = var.default_root_object
  price_class         = var.price_class
  tags                = var.common_tags

  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = local.s3_origin_id
    cache_policy_id        = data.aws_cloudfront_cache_policy.caching_optimized.id
    viewer_protocol_policy = "redirect-to-https"
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  # Route 403 and 404 errors back to index.html
  dynamic "custom_error_response" {
    for_each = local.http_error_codes
    content {
      error_code            = custom_error_response.value
      response_code         = 200
      response_page_path    = "/${var.default_root_object}"
      error_caching_min_ttl = 10
    }
  }
}

action "aws_cloudfront_create_invalidation" "invalidate_cache" {
  config {
    distribution_id = aws_cloudfront_distribution.tf_s3_distribution.id
    paths           = ["/*"]
  }
}

resource "terraform_data" "website_sync_trigger" {
  # Triggers whenever any file inside www/ is added, modified, or deleted
  input = sha1(join("", [for f in fileset("${path.module}/www", "**/*") : filemd5("${path.module}/www/${f}")]))

  lifecycle {
    action_trigger {
      events  = [after_create, after_update]
      actions = [action.aws_cloudfront_create_invalidation.invalidate_cache]
    }
  }

  depends_on = [aws_s3_object.tf_s3_objects]
}


# resource "terraform_data" "invalidate_cache" {
#   # Triggers whenever any file inside www/ is added, modified, or deleted
#   triggers_replace = [
#     sha1(join("", [for f in fileset("${path.module}/www", "**/*") : filemd5("${path.module}/www/${f}")]))
#   ]

#   # Runs the AWS CLI command to clear the CloudFront edge cache
#   provisioner "local-exec" {
#     interpreter = local.is_windows ? ["PowerShell", "-Command"] : ["/bin/sh", "-c"]
#     command     = "aws cloudfront create-invalidation --distribution-id ${aws_cloudfront_distribution.tf_s3_distribution.id} --paths '/*' --profile ${var.aws_profile}"
#   }

#   # Ensures files finish uploading to S3 before clearing the cache
#   depends_on = [aws_s3_object.tf_s3_objects]
# }
