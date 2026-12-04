variable "environment" {
  description = "Which copy of the shop: dev or prod"
  type        = string
  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be \"dev\" or \"prod\"."
  }
}

variable "project_id" {
  description = "Enter the stackit project id"
  type        = string
  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.project_id))
    error_message = "project_id must be a UUID like 65cd781e-b874-4e92-a47f-7b438aa4cb92."
  }
}

variable "region" {
  description = "Enter the stackit region"
  type        = string
  default     = "eu01"
}

variable "make_public" {
  description = "Do you want to make the bucket public"
  type        = bool
  default     = true
}