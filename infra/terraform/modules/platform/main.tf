resource "random_string" "suffix" {
  length  = 5
  upper   = false
  special = false
}

locals {
  prefix = "${var.project}-${var.environment}-${random_string.suffix.result}"
  tags   = merge(var.tags, {
    project     = var.project
    environment = var.environment
    managed_by  = "terraform"
  })
}

resource "azurerm_resource_group" "main" {
  name     = "${local.prefix}-rg"
  location = var.location
  tags     = local.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "${local.prefix}-vnet"
  address_space       = ["10.20.0.0/16"]
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tags                = local.tags
}

resource "azurerm_subnet" "aks" {
  name                 = "aks"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.20.0.0/20"]
}

resource "azurerm_container_registry" "main" {
  count               = var.shared_acr_name == "" ? 1 : 0
  name                = replace("${var.project}${var.environment}${random_string.suffix.result}", "-", "")
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = local.tags
}

data "azurerm_container_registry" "shared" {
  count               = var.shared_acr_name == "" ? 0 : 1
  name                = var.shared_acr_name
  resource_group_name = var.shared_acr_resource_group_name
}

locals {
  acr_id           = var.shared_acr_name == "" ? azurerm_container_registry.main[0].id : data.azurerm_container_registry.shared[0].id
  acr_name         = var.shared_acr_name == "" ? azurerm_container_registry.main[0].name : data.azurerm_container_registry.shared[0].name
  acr_login_server = var.shared_acr_name == "" ? azurerm_container_registry.main[0].login_server : data.azurerm_container_registry.shared[0].login_server
}

resource "azurerm_kubernetes_cluster" "main" {
  name                   = "${local.prefix}-aks"
  location               = azurerm_resource_group.main.location
  resource_group_name    = azurerm_resource_group.main.name
  dns_prefix             = "${local.prefix}-dns"
  sku_tier               = "Free"
  local_account_disabled = false

  default_node_pool {
    name                 = "system"
    vm_size              = var.node_vm_size
    vnet_subnet_id       = azurerm_subnet.aks.id
    auto_scaling_enabled = true
    min_count            = var.node_min_count
    max_count            = var.node_max_count
    os_disk_size_gb      = 64
    type                 = "VirtualMachineScaleSets"
  }

  identity {
    type = "SystemAssigned"
  }

  network_profile {
    network_plugin      = "azure"
    network_plugin_mode = "overlay"
    network_policy      = "azure"
    pod_cidr            = "10.244.0.0/16"
    service_cidr        = "10.21.0.0/16"
    dns_service_ip      = "10.21.0.10"
    load_balancer_sku   = "standard"
  }

  tags = local.tags
}

resource "azurerm_role_assignment" "aks_acr_pull" {
  scope                = local.acr_id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_kubernetes_cluster.main.kubelet_identity[0].object_id
}
