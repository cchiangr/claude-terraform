resource "random_pet" "suffix" {
  length = 2
}

resource "stackit_objectstorage_bucket" "assets" {
  name       = "little-gamestore-assets-${random_pet.suffix.id}"
  project_id = "65cd781e-b874-4e92-a47f-7b438aa4cb92"
}

resource "stackit_objectstorage_credentials_group" "uploader" {
  project_id = "65cd781e-b874-4e92-a47f-7b438aa4cb92"
  name       = "little-gamestore-uploader"
}

resource "stackit_objectstorage_credential" "uploader" {
  project_id           = "65cd781e-b874-4e92-a47f-7b438aa4cb92"
  credentials_group_id = stackit_objectstorage_credentials_group.uploader.credentials_group_id
}

resource "aws_s3_object" "logo" {
  provider     = aws.stackit
  bucket       = stackit_objectstorage_bucket.assets.name
  key          = "brand/logo.svg"
  source       = "${path.module}/assets/logo.svg"
  content_type = "image/svg+xml"
  etag         = filemd5("${path.module}/assets/logo.svg")
}

resource "aws_s3_object" "text" {
  provider     = aws.stackit
  bucket       = stackit_objectstorage_bucket.assets.name
  key          = "brand/welcome.txt"
  source       = "${path.module}/assets/welcome.txt"
  content_type = "text/plain"
  etag         = filemd5("${path.module}/assets/welcome.txt")
}