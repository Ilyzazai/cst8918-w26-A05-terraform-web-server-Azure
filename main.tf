# Configure the Terraform runtime requirements.
terraform {
  required_version = ">= 1.1.0"

  required_providers {
    # Azure Resource Manager provider
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0.2"
    }

    # Cloud-init provider for VM startup script
    cloudinit = {
      source  = "hashicorp/cloudinit"
      version = "2.3.3"
    }
  }
}

# Configure Azure provider
provider "azurerm" {
  features {}
}

# Configure cloud-init provider
provider "cloudinit" {}