locals {
  name_prefix = "little-gamestore-${var.environment}"
  site_dir    = "${path.module}/../../02-storefront/site/"
  common_tags = {
    Project     = "the-little-gamestore"
    ManagedBy   = "terraform"
    Lesson      = "03"
    Environment = var.environment
  }
}
