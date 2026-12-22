terraform {
  required_version = ">= 1.10"

  required_providers {
    databricks = { source = "databricks/databricks", version = "~> 1.50" }
  }

  backend "s3" {
    bucket       = "tfstate-sarjangautam-dbx-lab"
    key          = "databricks/prod/terraform.tfstate"
    region       = "ap-southeast-2"
    use_lockfile = true
  }
}

provider "databricks" {} # reads DATABRICKS_HOST and DATABRICKS_TOKEN from the environment

module "landing_zone" {
  source       = "../../modules/landing-zone"
  environment  = "prod"
  catalog_name = "workspace"
}

output "catalog_name" {
  value = module.landing_zone.catalog_name
}