output "website_url" {
  description = "The Little Gamestore storefront"
  value       = "http://${aws_s3_bucket_website_configuration.storefront.website_endpoint}"
}

output "file_urls" {
  description = "File URLs"
  value       = { for k, obj in aws_s3_object.site : k => "http://${aws_s3_bucket_website_configuration.storefront.website_endpoint}/${obj.key}" }
}