locals {
  project_name = "vpc-peering-lab"

  # Automatically carve the first /24 subnet out of each /16 VPC CIDR
  subnet_a_cidr = cidrsubnet(var.primary_vpc_cidr, 8, 1) # 10.0.0.0/24
  subnet_b_cidr = cidrsubnet(var.secondary_vpc_cidr, 8, 1) # 10.1.0.0/24

  common_tags = {
    Project   = local.project_name
    ManagedBy = "Terraform"
  }
}
