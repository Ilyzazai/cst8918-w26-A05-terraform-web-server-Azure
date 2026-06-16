# CST8918 Lab A05 – Terraform Web Server on Azure

## Lab overview

In this lab, I used Terraform to deploy a simple Apache web server on Microsoft Azure. The purpose of this lab was to understand how Infrastructure as Code works using Terraform. Instead of creating Azure resources manually from the Azure Portal, I wrote Terraform code in `main.tf`, and Terraform created the infrastructure for me.

The final deployment created:

- Azure Resource Group
- Virtual Network
- Subnet
- Public IP Address
- Network Security Group
- Network Interface Card
- Ubuntu Linux Virtual Machine
- Apache Web Server installed automatically using cloud-init

The web server was publicly accessible through HTTP, and I was also able to connect to the VM using SSH.

---

## Architecture diagram

```mermaid
flowchart LR
    A[My Laptop<br/>WSL Ubuntu + Terraform] --> B[Azure CLI Login<br/>az login --use-device-code]
    B --> C[Terraform AzureRM Provider]
    C --> RG[Resource Group<br/>ilyaszazai-A05-RG]

    RG --> NET[VNet 10.0.0.0/16<br/>Subnet 10.0.1.0/24]
    RG --> PUB[Public IP<br/>4.205.30.51]
    RG --> NSG[NSG<br/>Allow SSH 22<br/>Allow HTTP 80]

    PUB --> NIC[Network Interface Card]
    NET --> NIC
    NSG --> NIC

    NIC --> VM[Ubuntu VM<br/>Apache Web Server]
    VM --> INIT[cloud-init<br/>runs init.sh]
```

---

## Step 1 – Created the project folder

I started by creating a new folder for the lab inside my DevOps IaC course directory.

```bash
cd ~/level2/devops_IAC
mkdir lab5-terraform-webserver
cd lab5-terraform-webserver
```

This folder is used to keep all Terraform files, scripts, screenshots, and documentation for this lab.

---

## Step 2 – Created the required project files

Inside the project folder, I created the starting files.

```bash
touch main.tf init.sh .gitignore README.md
```

The purpose of each file:

| File | Purpose |
|---|---|
| `main.tf` | Main Terraform configuration file |
| `init.sh` | Startup script that installs Apache on the VM |
| `.gitignore` | Prevents local/secrets/state files from being pushed to GitHub |
| `README.md` | Documentation for the lab |

---

## Step 3 – Added `.gitignore`

I added a `.gitignore` file to avoid pushing Terraform state files, local folders, and sensitive files to GitHub.

```gitignore
# mac specific
.DS_Store

.ansible
.azure/
.bash_history

# don't check storage creds into GitHub
.boto
.cache

*.code-workspace

# may contain gcloud files
.config
.gitconfig
.local

# .netrc contains secrets for service tokens
.netrc

*.plan
.sentinel

# .ssh dir may contain private keys
.ssh

.terrascan

# Terraform dot files
.terraform
.terraformrc
**/.terraform/*
.terraform.d
*.tfstate
*.tfstate.*

.vscode
.idea
```

This is important because Terraform creates files such as `terraform.tfstate`, and those files should not be uploaded to GitHub.

---

## Step 4 – Added the Apache install script

I added this code inside `init.sh`.

```bash
#!/bin/bash
sudo apt-get update
sudo apt-get install -y apache2
```

This script runs when the VM starts for the first time. It updates Ubuntu packages and installs Apache automatically.

---

## Step 5 – Installed and checked Terraform

Terraform was not installed at first, so I installed it in WSL Ubuntu. After installation, I checked the version.

```bash
terraform -version
```

Output:

```text
Terraform v1.15.6
on linux_amd64
```

This confirmed that Terraform CLI was installed and ready.

---

## Step 6 – Checked Azure CLI

I also checked that Azure CLI was installed.

```bash
az version
```

Output showed:

```text
azure-cli 2.82.0
```

This confirmed that Azure CLI was available.

---

## Step 7 – Logged in to Azure

I logged in to Azure from WSL using device code login.

```bash
az login --use-device-code
```

After login, I checked the active subscription.

```bash
az account list --output table
```

The active subscription was:

```text
MOC DS - 10278
```

Terraform uses this Azure CLI login through the AzureRM provider. I did not put any Azure password or secret inside Terraform code.

---

## Step 8 – Created SSH key for the VM

The Linux VM uses SSH key authentication instead of a password.

```bash
test -f ~/.ssh/a05_azure.pub || ssh-keygen -t rsa -b 4096 -f ~/.ssh/a05_azure -N "" -C "cst8918-a05"
```

This created:

| File | Purpose |
|---|---|
| `~/.ssh/a05_azure` | Private SSH key, stays on my laptop |
| `~/.ssh/a05_azure.pub` | Public SSH key, used by Azure VM |

The private key should not be pushed to GitHub.

---

## Step 9 – Wrote the Terraform code

Below is the full `main.tf` file I used for this lab.

```hcl
# Configure Terraform version and required providers.
# azurerm is used to create Azure resources.
# cloudinit is used to pass the init.sh script to the VM.
terraform {
  required_version = ">= 1.1.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0.2"
    }

    cloudinit = {
      source  = "hashicorp/cloudinit"
      version = "2.3.3"
    }
  }
}

# Azure provider configuration.
# Terraform uses the Azure CLI login session from az login.
provider "azurerm" {
  features {}
}

# Cloud-init provider configuration.
provider "cloudinit" {}

# Prefix used in Azure resource names.
variable "labelPrefix" {
  description = "Your college username. This will form the beginning of resource names."
  type        = string
}

# Azure region for the deployment.
variable "region" {
  description = "Azure region where resources will be created."
  type        = string
  default     = "canadacentral"
}

# Admin username for SSH connection to the Linux VM.
variable "admin_username" {
  description = "Admin username for the Linux virtual machine."
  type        = string
  default     = "azureadmin"
}

# Path to the SSH public key.
# Terraform reads this public key and adds it to the VM.
variable "ssh_public_key_path" {
  description = "Path to the SSH public key for the VM."
  type        = string
  default     = "~/.ssh/a05_azure.pub"
}

# Resource group to contain all resources for this lab.
resource "azurerm_resource_group" "rg" {
  name     = "${var.labelPrefix}-A05-RG"
  location = var.region
}

# Public IP address for browser and SSH access.
resource "azurerm_public_ip" "pip" {
  name                = "${var.labelPrefix}-A05-PIP"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard"
}

# Virtual network for the web server environment.
resource "azurerm_virtual_network" "vnet" {
  name                = "${var.labelPrefix}-A05-VNET"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  address_space       = ["10.0.0.0/16"]
}

# Subnet inside the virtual network.
resource "azurerm_subnet" "subnet" {
  name                 = "${var.labelPrefix}-A05-SUBNET"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

# Network Security Group.
# This works like a firewall for the VM network traffic.
resource "azurerm_network_security_group" "nsg" {
  name                = "${var.labelPrefix}-A05-NSG"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  # Allow SSH access on port 22.
  security_rule {
    name                       = "Allow-SSH"
    priority                   = 1001
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  # Allow HTTP web traffic on port 80.
  security_rule {
    name                       = "Allow-HTTP"
    priority                   = 1002
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

# Network Interface Card for the VM.
# It connects the VM to the subnet and public IP.
resource "azurerm_network_interface" "nic" {
  name                = "${var.labelPrefix}-A05-NIC"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.pip.id
  }
}

# Attach the Network Security Group to the NIC.
# This applies the SSH and HTTP firewall rules to the VM.
resource "azurerm_network_interface_security_group_association" "nic_nsg" {
  network_interface_id      = azurerm_network_interface.nic.id
  network_security_group_id = azurerm_network_security_group.nsg.id
}

# Cloud-init configuration.
# This sends init.sh to the VM and runs it during first boot.
data "cloudinit_config" "web_server" {
  gzip          = false
  base64_encode = true

  part {
    filename     = "init.sh"
    content_type = "text/x-shellscript"
    content      = file("${path.module}/init.sh")
  }
}

# Ubuntu Linux Virtual Machine.
# This VM runs Apache after cloud-init installs it.
resource "azurerm_linux_virtual_machine" "vm" {
  name                = "${var.labelPrefix}-A05-VM"
  computer_name       = "${var.labelPrefix}-a05-vm"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location

  # I used Standard_B2s because Standard_B1s was blocked by the Azure policy in this lab subscription.
  size           = "Standard_B2s"
  admin_username = var.admin_username

  # Password login is disabled. SSH key login is used instead.
  disable_password_authentication = true

  # Attach the VM to the network interface.
  network_interface_ids = [
    azurerm_network_interface.nic.id
  ]

  # Add SSH public key to the VM.
  admin_ssh_key {
    username   = var.admin_username
    public_key = file(pathexpand(var.ssh_public_key_path))
  }

  # OS disk configuration.
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  # Ubuntu 22.04 LTS image.
  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  # Run cloud-init script to install Apache.
  custom_data = data.cloudinit_config.web_server.rendered
}

# Output the resource group name after deployment.
output "resource_group_name" {
  value = azurerm_resource_group.rg.name
}

# Output the public IP address after deployment.
output "public_ip_address" {
  value = azurerm_public_ip.pip.ip_address
}
```

---

## Step 10 – Initialized Terraform

After writing the provider code, I initialized Terraform.

```bash
terraform init
```

Terraform downloaded the required providers:

- `hashicorp/azurerm`
- `hashicorp/cloudinit`

Terraform also created:

```text
.terraform.lock.hcl
```

This lock file records the provider versions used in the project. It should be committed to GitHub, but the `.terraform/` folder should not be committed.

---

## Step 11 – Formatted and validated the Terraform code

I formatted and validated the Terraform code.

```bash
terraform fmt
terraform validate
```

The validation output was:

```text
Success! The configuration is valid.
```

This confirmed that Terraform understood my configuration.

---

## Step 12 – Previewed the Terraform plan

Before deploying, I used `terraform plan`.

```bash
terraform plan -var="labelPrefix=ilyaszazai"
```

Terraform showed the resources that it planned to create.

The final plan showed:

```text
Plan: 8 to add, 0 to change, 0 to destroy.
```

This meant Terraform was ready to create eight Azure resources.

---

## Step 13 – Applied the Terraform configuration

I deployed the infrastructure using:

```bash
terraform apply -var="labelPrefix=ilyaszazai"
```

Terraform asked for confirmation:

```text
Enter a value: yes
```

I typed:

```text
yes
```

Terraform started creating the Azure resources.

---

## Step 14 – Fixed VM size policy issue

The first VM deployment failed because the lab Azure subscription policy did not allow:

```text
Standard_B1s
```

The policy allowed `Standard_B2s`, so I changed this line in the VM resource:

```hcl
size = "Standard_B1s"
```

to:

```hcl
size = "Standard_B2s"
```

Then I ran:

```bash
terraform fmt
terraform validate
terraform apply -var="labelPrefix=ilyaszazai"
```

The VM was created successfully.

---

## Step 15 – Deployment output

After the successful deployment, Terraform showed these outputs:

```text
public_ip_address = "4.205.30.51"
resource_group_name = "ilyaszazai-A05-RG"
```

This public IP was used to test the Apache web server and SSH access.

---

## Step 16 – Verified Apache in the browser

I opened this URL in the browser:

```text
http://4.205.30.51
```

The Apache2 Ubuntu default page loaded successfully.

This confirmed that:

- Apache was installed
- HTTP port 80 was open
- The public IP was working
- The VM was reachable from the internet

---

## Step 17 – Verified SSH access to the VM

I connected to the VM using SSH.

```bash
ssh -i ~/.ssh/a05_azure azureadmin@4.205.30.51
```

After connecting, I checked the hostname.

```bash
hostname
```

The output showed the VM hostname:

```text
ilyaszazai-a05-vm
```

Then I checked the Apache service status.

```bash
systemctl status apache2 --no-pager
```

Apache was active and running.

```text
Active: active (running)
```

This confirmed that the web server was running properly inside the VM.

---

## Step 18 – Screenshots for submission

The lab requires these two image files:

| Screenshot | Purpose |
|---|---|
| `a05-architecture.png` | Architecture diagram |
| `a05-demo.png` | Browser Apache page + SSH terminal proof |

For `a05-demo.png`, I took one screenshot showing:

- Browser open at `http://4.205.30.51`
- Apache2 Ubuntu default page
- Terminal connected to VM using SSH
- `systemctl status apache2 --no-pager` showing Apache active/running

---

## Step 19 – Files that should be in the final GitHub repo

The final repo should include:

```text
.gitignore
README.md
main.tf
init.sh
.terraform.lock.hcl
a05-architecture.png
a05-demo.png
```

The repo should not include:

```text
.terraform/
terraform.tfstate
terraform.tfstate.backup
.ssh/
```

---

## Step 20 – GitHub commands

At the end, I can push the project to GitHub.

```bash
git status
git add .
git commit -m "complete terraform web server lab"
```

Then create a new public GitHub repository and connect it.

```bash
git remote add origin https://github.com/<your-github-username>/cst8918-w26-A05-<your-username>.git
git branch -M main
git push -u origin main
```

After pushing, I submit the GitHub repository link on Brightspace.

---

## Step 21 – Clean up Azure resources

After screenshots and submission files are ready, I destroy the Azure resources to avoid extra cost.

```bash
terraform destroy -var="labelPrefix=ilyaszazai"
```

Terraform asks for confirmation. I type:

```text
yes
```

After the destroy finishes, I can verify the resource group is deleted.

```bash
az group exists --name ilyaszazai-A05-RG
```

Expected result:

```text
false
```

---

## What I learned

In this lab, I learned how Terraform can be used to create cloud infrastructure in Azure. I learned how Terraform uses providers, variables, resources, and outputs. I also learned how Azure CLI login gives Terraform permission to create resources in Azure.

I created a full web server environment using code instead of manually creating resources in the Azure Portal. I also used cloud-init to install Apache automatically when the VM started. Finally, I verified the deployment by opening the Apache page in a browser and connecting to the VM using SSH.

---

*AI is used for Documentation*