# Azure infrastructure with Terraform

A root module and eight child modules that deploy a complete Azure environment. A clean run of the original project created 48 resources, and a destroy run removed them.

Built by Qawiyy Adebayo Rabiu and Saheedat Olasumbo Abbas for an automation course at Humber Polytechnic, 2026.

This is a public edition. Names and backend settings are placeholders, and management ports are now limited to one admin address range. In the course version they were open to any source.

## What gets deployed
Everything is in eastus except PostgreSQL, which is in canadacentral.

- Resource group, virtual network, subnet and network security group
- Log Analytics workspace, Recovery Services vault and storage account
- 3 Linux VMs (Ubuntu 24.04), one per availability zone, with monitoring extensions
- 1 Windows Server 2022 VM in an availability set, with the antimalware extension
- 4 data disks (3 Linux, 1 Windows)
- Standard public load balancer in front of the Linux VMs (HTTP 80)
- PostgreSQL Flexible Server (v16, burstable)

## Security
- SSH, RDP and WinRM accept traffic only from `admin_cidr`, which has no default and cannot be `0.0.0.0/0`.
- Passwords and the state access key come from environment variables, never files.
- State is stored remotely in Azure Storage. `backend.hcl` and `*.tfvars` are ignored by Git.
- Still to improve: move WinRM to HTTPS, and replace the VMs' public addresses with Azure Bastion.

## Prerequisites
- Terraform, the Azure CLI, and an SSH key pair at `~/.ssh/id_rsa` and `~/.ssh/id_rsa.pub`
- `az login` to the subscription that will host the resources
- An existing storage account and container for the state
- These environment variables: `TF_VAR_windows_admin_password`, `TF_VAR_db_admin_password`, `ARM_ACCESS_KEY`

## Run
    cp backend.hcl.example backend.hcl            # then add your state storage details
    cp terraform.tfvars.example terraform.tfvars  # then add your prefix and address
    terraform init -backend-config=backend.hcl
    terraform validate
    terraform plan
    terraform apply
    terraform destroy

## Parameterization
All module settings are variables with defaults. The most useful ones are exposed at the root (variables.tf): VM sizes and counts, image publisher/offer/sku, VNet and subnet CIDRs, disk size, database version/SKU/storage/retention, load balancer SKU and ports, Log Analytics retention. Common tags are built once in locals and passed to every module. NSG rules are a single list variable consumed by a dynamic block.

## Design decisions
- Region eastus: it has availability zones and the needed VM SKUs are unrestricted on the subscription (Canada Central had B1s/B2s/D2s_v3 blocked).
- PostgreSQL in canadacentral: the subscription has no PostgreSQL Flexible Server offer in eastus, so the database uses its own db_location variable while every other resource stays in eastus. Cross region traffic between the VMs and the database is acceptable for this project because nothing in the deployment depends on low latency database calls.
- Load balancer uses the Standard SKU: Basic was retired by Azure on 30 Sep 2025 and cannot front zonal VMs.
- Linux VMs use for_each (keyed by zone); the Windows VM uses count; the hostname provisioner uses terraform_data so it adds no extra provider.
- Passwords are supplied as sensitive variables rather than generated in Terraform, which keeps the state at exactly 48 resources.

## Problems found and fixed
- Recovery Services vault: soft_delete_enabled cannot be set to false, so the argument was removed.
- Duplicate output definition in the network module: removed the extra block.
- Azure login blocked by Entra security defaults (AADSTS530035): logged in with az login --tenant using a browser session.
- VM SKUs unavailable in Canada Central: moved the project to eastus and F-series sizes.
- v7 VM sizes cannot boot older images (NVMe disk controller): replaced CentOS 8.2 with Ubuntu 24.04 and used Gen2 Windows image.
- Public IP DNS label containing the word "windows" is rejected as a reserved word: renamed to -win-.
- Network Watcher extension type_handler_version corrected.
