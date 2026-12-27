output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "aks_name" {
  value = azurerm_kubernetes_cluster.main.name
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
