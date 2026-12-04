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

resource "stackit_objectstorage_bucket" "storefront" {
  name       = "${local.name_prefix}-web-${random_pet.suffix.id}"
  project_id = var.project_id
}

resource "stackit_objectstorage_credentials_group" "uploader" {
  project_id = var.project_id
  name       = "${local.name_prefix}-uploader"
}

resource "stackit_objectstorage_credential" "uploader" {
  project_id           = var.project_id
  credentials_group_id = stackit_objectstorage_credentials_group.uploader.credentials_group_id
}

resource "aws_s3_bucket_policy" "public_read" {
  count    = var.make_public ? 1 : 0
  provider = aws.stackit
  bucket   = stackit_objectstorage_bucket.storefront.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "PublicReadGetObject"
      Effect    = "Allow"
      Principal = "*"
      Action    = "s3:GetObject"
      Resource  = "arn:aws:s3:::${stackit_objectstorage_bucket.storefront.name}/*"
    }]
  })
}

resource "aws_s3_object" "site" {
  provider     = aws.stackit
  for_each     = fileset(local.site_dir, "**") # every file, in all subfolders
  bucket       = stackit_objectstorage_bucket.storefront.name
  key          = each.value # e.g. "css/style.css"
  source       = "${local.site_dir}${each.value}"
  content_type = lookup(local.mime_types, regex("\\.[^.]+$", each.value), "application/octet-stream")
  etag         = filemd5("${local.site_dir}${each.value}")
}