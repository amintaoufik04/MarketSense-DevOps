module "platform" {
  source = "./modules/platform"

  project                        = var.project
  environment                    = var.environment
  location                       = var.location
  node_vm_size                   = var.node_vm_size
  ssh_public_key                 = var.ssh_public_key
  node_min_count                 = var.node_min_count
  node_max_count                 = var.node_max_count
  shared_acr_name                = var.shared_acr_name
  shared_acr_resource_group_name = var.shared_acr_resource_group_name
  tags                           = var.tags
}
