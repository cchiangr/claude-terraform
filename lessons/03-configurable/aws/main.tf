locals {
  mime_types = {
    ".html" = "text/html"
    ".css"  = "text/css"
    ".svg"  = "image/svg+xml"
    ".png"  = "image/png"
    ".jpg"  = "image/jpeg"
    ".js"   = "application/javascript"
  }
}

resource "random_pet" "suffix" {
  length = 2
}

resource "aws_s3_bucket" "storefront" {
  bucket = "${local.name_prefix}-web-${random_pet.suffix.id}"
}

resource "aws_s3_bucket_public_access_block" "storefront" {
  count                   = var.make_public ? 1 : 0
  bucket                  = aws_s3_bucket.storefront.id
  block_public_acls       = true
  block_public_policy     = false
  ignore_public_acls      = true
  restrict_public_buckets = false
}

resource "aws_s3_bucket_website_configuration" "storefront" {
  bucket = aws_s3_bucket.storefront.id

  index_document {
    suffix = "index.html"
  }

  error_document {
    key = "error.html"
  }
}

resource "aws_s3_bucket_policy" "public_read" {
  count  = var.make_public ? 1 : 0
  bucket = aws_s3_bucket.storefront.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "PublicReadGetObject"
      Effect    = "Allow"
      Principal = "*"
      Action    = "s3:GetObject"
      Resource  = "${aws_s3_bucket.storefront.arn}/*"
    }]
  })
  depends_on = [aws_s3_bucket_public_access_block.storefront]
}

resource "aws_s3_object" "site" {
  for_each     = fileset(local.site_dir, "**") # every file, in all subfolders
  bucket       = aws_s3_bucket.storefront.id
  key          = each.value # e.g. "css/style.css"
  source       = "${local.site_dir}${each.value}"
  content_type = lookup(local.mime_types, regex("\\.[^.]+$", each.value), "application/octet-stream")
  etag         = filemd5("${local.site_dir}${each.value}")
}
