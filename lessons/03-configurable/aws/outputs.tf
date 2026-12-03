output "website_url" {
  description = "The Little Gamestore storefront"
  value       = var.make_public ? "http://${aws_s3_bucket_website_configuration.storefront.website_endpoint}" : "private"
}

output "bucket_name" {
  description = "The Little Gamestore storefront bucket"
  value       = aws_s3_bucket.storefront.id
}

output "environment" {
  description = "The Little Gamestore storefront environment"
  value       = var.environment
}