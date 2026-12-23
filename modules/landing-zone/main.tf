terraform {
  required_providers {
    databricks = { source = "databricks/databricks" }
  }
}

variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "catalog_name" {
  type    = string
  default = "workspace" # the catalog that already exists in your Free Edition workspace
}

variable "schemas" {
  type    = list(string)
  default = ["bronze", "silver", "gold", "platinum"]
}

# One schema per layer, prefixed with the environment, e.g. dev_bronze or prod_gold
resource "databricks_schema" "layers" {
  for_each      = toset(var.schemas)
  catalog_name  = var.catalog_name
  name          = "${var.environment}_${each.value}"
  comment       = "${each.value} layer (${var.environment}), managed by Terraform"
  force_destroy = true # lets destroy remove a schema even if it contains tables
}

output "catalog_name" {
  value = var.catalog_name
}

output "schema_names" {
  value = [for s in databricks_schema.layers : s.name]
}