output "website_url" {
  description = "The Little Gamestore storefront on STACKIT"
  value       = "${stackit_objectstorage_bucket.storefront.url_virtual_hosted_style}/index.html"
  #  value       = "https://${stackit_objectstorage_bucket.storefront.name}.object.storage.eu01.onstackit.cloud/index.html" could work but ist bad practice
}

output "file_urls" {
  description = "File URLs"
  value       = { for k, obj in aws_s3_object.site : k => "${stackit_objectstorage_bucket.storefront.url_virtual_hosted_style}/${obj.key}" }
}