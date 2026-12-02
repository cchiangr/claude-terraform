output "website_url" {
  description = "The Little Gamestore storefront"
  value       = "http://${aws_s3_bucket_website_configuration.storefront.website_endpoint}"
}