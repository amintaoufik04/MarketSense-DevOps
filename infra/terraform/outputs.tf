output "resource_group_name" {
  value = module.platform.resource_group_name
}

output "k3s_vm_name" {
  value = module.platform.k3s_vm_name
}

output "k3s_public_ip" {
  value = module.platform.k3s_public_ip
}

output "k3s_fqdn" {
  value = module.platform.k3s_fqdn
}

output "k3s_nsg_name" {
  value = module.platform.k3s_nsg_name
}

output "acr_name" {
  value = module.platform.acr_name
}

output "acr_login_server" {
  value = module.platform.acr_login_server
}

output "location" {
  value = module.platform.location
}
