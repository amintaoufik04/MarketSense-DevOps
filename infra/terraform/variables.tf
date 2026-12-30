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
  description = "Azure VM size for the self-managed K3s node. Check quota and pricing before applying."
  type        = string
  default     = "Standard_D2s_v3"
}

variable "node_min_count" {
  description = "Unused by the single-node K3s VM; retained for compatibility with existing tfvars files."
  type        = number
  default     = 1
}

variable "node_max_count" {
  description = "Unused by the single-node K3s VM; retained for compatibility with existing tfvars files."
  type        = number
  default     = 2
}

variable "ssh_public_key" {
  description = "OpenSSH public key installed for azureuser on the K3s VM."
  type        = string

  validation {
    condition     = startswith(var.ssh_public_key, "ssh-ed25519 ") || startswith(var.ssh_public_key, "ssh-rsa ")
    error_message = "ssh_public_key must contain an OpenSSH ssh-ed25519 or ssh-rsa public key."
  }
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
