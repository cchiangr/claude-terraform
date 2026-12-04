locals {
  name_prefix = "little-gamestore-${var.environment}"
  site_dir    = "${path.module}/../../02-storefront/site/"
  s3_endpoint = "https://object.storage.${var.region}.onstackit.cloud"
}