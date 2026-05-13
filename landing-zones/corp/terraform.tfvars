# Example: Production Finance landing zone
# Copy and rename per workload: e.g. finance.prd.tfvars

workload_subscription_id    = "00000000-0000-0000-0000-000000000010"
tfstate_storage_account_name = "deypltnewtfstateXXX" # From bootstrap output
alz_platform_sp_object_id   = "00000000-0000-0000-0000-000000000000"

workload_name = "finance"
environment   = "prd"
location      = "northeurope"

spoke_address_space = "10.10.0.0/24"

subnets = {
  AppSubnet = {
    cidr                    = "10.10.0.0/26"
    private_endpoint_subnet = false
    delegation              = null
  }
  DataSubnet = {
    cidr                    = "10.10.0.64/26"
    private_endpoint_subnet = false
    delegation              = null
  }
  PrivateEndpointSubnet = {
    cidr                    = "10.10.0.128/27"
    private_endpoint_subnet = true
    delegation              = null
  }
}

monthly_budget_eur = 10000

tags = {
  ManagedBy          = "Terraform"
  CostCenter         = "FIN-001"
  Owner              = "finance-team@education.gov.ie"
  Environment        = "prd"
  DataClassification = "Confidential"
  Repo               = "https://github.com/sateeshway02/alz"
}
