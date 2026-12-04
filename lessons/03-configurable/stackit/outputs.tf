output "bucket_name" {
  description = "The name of the bucket"
  value       = stackit_objectstorage_bucket.storefront.name
}

output "environment" {
  description = "The environment name"
  value       = var.environment
}

output "website_url" {
  description = "The Little Gamestore storefront on STACKIT"
  value       = var.make_public ? "${stackit_objectstorage_bucket.storefront.url_virtual_hosted_style}/index.html" : "private"
  #  value       = "https://${stackit_objectstorage_bucket.storefront.name}.object.storage.eu01.onstackit.cloud/index.html" could work but ist bad practice
}

output "file_urls" {
  description = "File URLs"
  value       = { for k, obj in aws_s3_object.site : k => "${stackit_objectstorage_bucket.storefront.url_virtual_hosted_style}/${obj.key}" }
}

output "s3_access_key" {
  description = "the credential accesskey"
  value       = stackit_objectstorage_credential.uploader.access_key
}

output "s3_secret_key" {
  description = "the credentials secret access key"
  value       = stackit_objectstorage_credential.uploader.secret_access_key
  sensitive   = true
}