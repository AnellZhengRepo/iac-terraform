# Use of data.tf file for datasources.
# Datasource is a way to GET values before any resource creation.
# For example VPC, EC2 AMI, etc.

# We can separate data.tf into more targeted resources for big infrastructures.
# Example vpc.tf, instance.tf, network.tf, etc.
# Terraform will process every .tf file so you can split as many files as you desire.


# S3 bucket for static website hosting
resource "aws_s3_bucket" "tf_s3_static_website" {
  bucket_prefix = var.bucket_prefix
}

# Make S3 bucket private
resource "aws_s3_bucket_public_access_block" "tf_s3_pub_access_block" {
  bucket = aws_s3_bucket.tf_s3_static_website.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Origin Access Control for CloudFront (Recommended over OAI)
resource "aws_cloudfront_origin_access_control" "tf_cf_orig_access_control" {
  name                              = "tf_cf_orig_access_control-${var.bucket_prefix}"
  description                       = "Origin Access Control for static website"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_s3_bucket_policy" "tf-s3-policy" {
  bucket = aws_s3_bucket.tf_s3_static_website.id

  depends_on = [aws_s3_bucket_public_access_block.tf_s3_pub_access_block]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudFrontServicePrincipal"
        Effect = "Allow"
        Principal = {
          Service = "cloudfront.amazonaws.com"
        }
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.tf_s3_static_website.arn}/*"
        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.s3_distribution.arn
          }
        }
      }
    ]
  })
}

# Upload website files to S3
resource "aws_s3_object" "tf_s3_objects" {
  for_each = fileset("${path.module}/www", "**/*")

  bucket = aws_s3_bucket.tf_s3_static_website.id
  key    = each.value
  source = "${path.module}/www/${each.value}"
  etag   = filemd5("${path.module}/www/${each.value}")
  content_type = lookup({
    "html" = "text/html",
    "css"  = "text/css",
    "js"   = "application/javascript",
    "json" = "application/json",
    "png"  = "image/png",
    "jpg"  = "image/jpeg",
    "jpeg" = "image/jpeg",
    "gif"  = "image/gif",
    "svg"  = "image/svg+xml",
    "ico"  = "image/x-icon",
    "txt"  = "text/plain"
  }, split(".", each.value)[length(split(".", each.value)) - 1], "application/octet-stream")
}



# CloudFront Distribution
resource "aws_cloudfront_distribution" "tf_s3_distribution" {
  origin {
    domain_name              = aws_s3_bucket.tf_s3_static_website.bucket_regional_domain_name
    origin_id                = "S3-${aws_s3_bucket.tf_s3_static_website.id}"
    origin_access_control_id = aws_cloudfront_origin_access_control.tf_cf_orig_access_control.id
  }

  enabled             = true
  is_ipv6_enabled     = true
  default_root_object = "index.html"

  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = "S3-${aws_s3_bucket.tf_s3_static_website.id}"

    forwarded_values {
      query_string = false
      cookies {
        forward = "none"
      }
    }

    viewer_protocol_policy = "redirect-to-https"
    min_ttl                = 0
    default_ttl            = 3600
    max_ttl                = 86400
  }

  price_class = "PriceClass_100"

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}