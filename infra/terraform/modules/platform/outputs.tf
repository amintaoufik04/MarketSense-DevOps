output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "k3s_vm_name" {
  value = azurerm_linux_virtual_machine.k3s.name
}

output "k3s_public_ip" {
  value = azurerm_public_ip.k3s.ip_address
}

output "k3s_fqdn" {
  value = azurerm_public_ip.k3s.fqdn
}

output "k3s_nsg_name" {
  value = azurerm_network_security_group.k3s.name
}

output "acr_name" {
  value = local.acr_name
}

output "acr_login_server" {
  value = local.acr_login_server
}

output "location" {
  value = azurerm_resource_group.main.location
}
