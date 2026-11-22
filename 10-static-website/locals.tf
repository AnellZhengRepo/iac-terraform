locals {
  s3_origin_id = "S3-${aws_s3_bucket.tf_s3_static_website.id}"
  http_error_codes  = [403, 404] # Add any other 4xx codes here (e.g., 400, 405)
  mime_types = {
    "html" = "text/html"
    "css"  = "text/css"
    "js"   = "application/javascript"
    "json" = "application/json"
    "png"  = "image/png"
    "jpg"  = "image/jpeg"
    "jpeg" = "image/jpeg"
    "gif"  = "image/gif"
    "svg"  = "image/svg+xml"
    "ico"  = "image/x-icon"
    "txt"  = "text/plain"
  }
  is_windows = substr(pathexpand("~"), 0, 1) != "/"
}