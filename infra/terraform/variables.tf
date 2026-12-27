variable "subscription_id" {
  description = "Azure subscription ID used for this environment."
  type        = string
}

variable "project" {
  description = "Short project name used to prefix Azure resources."
  type        = string
  default     = "marketsense"
}

variable "environment" {
  description = "Isolated environment name (dev, test, staging, or prod)."
  type        = string
  validation {
    condition     = contains(["dev", "test", "staging", "prod"], var.environment)
    error_message = "environment must be dev, test, staging, or prod."
  }
}

variable "location" {
  description = "Azure region for the environment."
  type        = string
  default     = "francecentral"
}

variable "node_vm_size" {
  description = "AKS system node size. Check regional quota and pricing before applying."
  type        = string
  default     = "Standard_D2as_v5"
}

variable "node_min_count" {
  description = "Minimum autoscaled AKS system pool size."
  type        = number
  default     = 1
}

variable "node_max_count" {
  description = "Maximum autoscaled AKS system pool size."
  type        = number
  default     = 2
}

variable "shared_acr_name" {
  description = "Existing shared ACR name for non-registry environments. Leave empty to create the shared registry."
  type        = string
  default     = ""
  validation {
    condition     = var.shared_acr_name == "" || var.shared_acr_resource_group_name != ""
    error_message = "Set shared_acr_resource_group_name when using an existing shared ACR."
  }
}

variable "shared_acr_resource_group_name" {
  description = "Resource group containing the shared ACR when shared_acr_name is set."
  type        = string
  default     = ""
}

variable "tags" {
  description = "Additional tags for Azure resources."
  type        = map(string)
  default     = {}
}
