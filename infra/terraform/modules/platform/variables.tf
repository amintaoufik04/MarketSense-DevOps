variable "project" {
  type = string
}

variable "environment" {
  type = string
}

variable "location" {
  type = string
}

variable "node_vm_size" {
  type = string
}

variable "ssh_public_key" {
  type = string
}

variable "node_min_count" {
  type = number
}

variable "node_max_count" {
  type = number
}

variable "shared_acr_name" {
  type    = string
  default = ""
}

variable "shared_acr_resource_group_name" {
  type    = string
  default = ""
}

variable "tags" {
  type = map(string)
}
