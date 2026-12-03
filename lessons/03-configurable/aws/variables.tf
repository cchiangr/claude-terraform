variable "environment" {
  description = "Which copy of the shop: dev or prod"
  type        = string
  # no default → Terraform will insist on a value

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be \"dev\" or \"prod\"."
  }
}

variable "aws_region" {
  description = "AWS Region"
  type        = string
  default     = "eu-central-1"
}

variable "aws_profile" {
  description = "AWS Profile"
  type        = string
  default     = "carlos-cli"
}

variable "make_public" {
  description = "Make public"
  type        = bool
  default     = true
}

variable "extra_tags" {
  description = "Additional Tags"
  type        = map(string)
  default     = {}
}