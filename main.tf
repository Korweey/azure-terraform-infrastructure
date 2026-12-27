locals {
  common_tags = {
    Project        = var.project_tag
    Name           = var.owner_name
    ExpirationDate = "2027-12-31"
    Environment    = var.environment
  }
}

module "rgroup" {
  source   = "./modules/rgroup"
  rg_name  = "${var.name_prefix}-RG"
  location = var.location
  tags     = local.common_tags
}

module "network" {
  source          = "./modules/network"
  admin_cidr      = var.admin_cidr
  address_space   = var.vnet_address_space
  subnet_prefixes = var.subnet_prefixes
  rg_name         = module.rgroup.rg_name
  location        = var.location
  vnet_name       = "${var.name_prefix}-VNET"
  subnet_name     = "${var.name_prefix}-SUBNET"
  nsg_name        = "${var.name_prefix}-NSG"
  tags            = local.common_tags
}

module "common" {
  source             = "./modules/common"
  law_retention_days = var.law_retention_days
  rg_name            = module.rgroup.rg_name
  location           = var.location
  law_name           = "${var.name_prefix}-LAW"
  rsv_name           = "${var.name_prefix}-RSV"
  sa_name            = "${var.name_prefix}sa"
  tags               = local.common_tags
}

module "vmlinux" {
  source               = "./modules/vmlinux"
  vm_size              = var.linux_vm_size
  image_publisher      = var.linux_image_publisher
  image_offer          = var.linux_image_offer
  image_sku            = var.linux_image_sku
  rg_name              = module.rgroup.rg_name
  location             = var.location
  name_prefix          = var.name_prefix
  subnet_id            = module.network.subnet_id
  admin_username       = var.admin_username
  ssh_public_key       = file(pathexpand(var.ssh_public_key_path))
  ssh_private_key_path = pathexpand(var.ssh_private_key_path)
  storage_account_uri  = module.common.storage_account_primary_blob_endpoint
  tags                 = local.common_tags
}

module "vmwindows" {
  source              = "./modules/vmwindows"
  vm_size             = var.windows_vm_size
  vm_count            = var.windows_vm_count
  image_publisher     = var.windows_image_publisher
  image_offer         = var.windows_image_offer
  image_sku           = var.windows_image_sku
  rg_name             = module.rgroup.rg_name
  location            = var.location
  name_prefix         = var.name_prefix
  subnet_id           = module.network.subnet_id
  admin_username      = var.admin_username
  storage_account_uri = module.common.storage_account_primary_blob_endpoint
  tags                = local.common_tags
  admin_password      = var.windows_admin_password
}

module "datadisk" {
  source         = "./modules/datadisk"
  disk_size_gb   = var.data_disk_size_gb
  rg_name        = module.rgroup.rg_name
  location       = var.location
  name_prefix    = var.name_prefix
  linux_vm_ids   = module.vmlinux.vm_ids
  linux_vm_zones = module.vmlinux.vm_zones
  windows_vm_ids = module.vmwindows.vm_ids
  tags           = local.common_tags
}

module "loadbalancer" {
  source        = "./modules/loadbalancer"
  sku           = var.lb_sku
  probe_port    = var.lb_probe_port
  frontend_port = var.lb_frontend_port
  backend_port  = var.lb_backend_port
  rg_name       = module.rgroup.rg_name
  location      = var.location
  name_prefix   = var.name_prefix
  linux_nic_ids = module.vmlinux.nic_ids
  tags          = local.common_tags
}

module "database" {
  source                = "./modules/database"
  pg_version            = var.db_pg_version
  sku_name              = var.db_sku_name
  storage_mb            = var.db_storage_mb
  backup_retention_days = var.db_backup_retention_days
  rg_name               = module.rgroup.rg_name
  location              = var.db_location
  name_prefix           = var.name_prefix
  admin_password        = var.db_admin_password
  tags                  = local.common_tags
}