provider "stackit" {
  # No key path here: the provider reads STACKIT_SERVICE_ACCOUNT_KEY_PATH
  default_region = "eu01"
}

# The AWS provider, but talking to the Stackit AWS endpoint instead
# "alias" allows us to have multiple providers of the same type in a single configuration. It gives this configuration a name, so resources can opt in with:
# provider = aws.stackit

provider "aws" {
  alias  = "stackit"
  region = "eu01"
  # NOT the service account key, and no secret pasted here: these are
  # references to the S3 key that Terraform creates in main.tf.
  # The values end up in terraform.tfstate, never in git.
  access_key = stackit_objectstorage_credential.uploader.access_key
  secret_key = stackit_objectstorage_credential.uploader.secret_access_key
  endpoints {
    s3 = "https://object.storage.eu01.onstackit.cloud"
  }

  # Each skip_* turn off ONE automatic AWS startup check that would otherwise fail because Stackit is not AWS.
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  skip_region_validation      = true
}
