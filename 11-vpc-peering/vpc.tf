# --- VPC A (Primary: us-east-1) ---
resource "aws_vpc" "vpc_a" {
  provider             = aws.primary
  cidr_block           = var.primary_vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags                 = { Name = "${local.project_name}-vpc-a" }
}

resource "aws_subnet" "subnet_a" {
  provider                = aws.primary
  vpc_id                  = aws_vpc.vpc_a.id
  cidr_block              = local.subnet_a_cidr
  map_public_ip_on_launch = true
  tags                    = { Name = "${local.project_name}-subnet-a" }
}

resource "aws_internet_gateway" "igw_a" {
  provider = aws.primary
  vpc_id   = aws_vpc.vpc_a.id
  tags     = { Name = "${local.project_name}-igw-a" }
}

resource "aws_route_table" "rt_a" {
  provider = aws.primary
  vpc_id   = aws_vpc.vpc_a.id
  tags     = { Name = "${local.project_name}-rt-a" }
}

resource "aws_route" "rt_a_igw" {
  provider               = aws.primary
  route_table_id         = aws_route_table.rt_a.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw_a.id
}

resource "aws_route_table_association" "rta_a" {
  provider       = aws.primary
  subnet_id      = aws_subnet.subnet_a.id
  route_table_id = aws_route_table.rt_a.id
}

# --- VPC B (Secondary: us-west-2) ---
resource "aws_vpc" "vpc_b" {
  provider             = aws.secondary
  cidr_block           = var.secondary_vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags                 = { Name = "${local.project_name}-vpc-b" }
}

resource "aws_subnet" "subnet_b" {
  provider                = aws.secondary
  vpc_id                  = aws_vpc.vpc_b.id
  cidr_block              = local.subnet_b_cidr
  map_public_ip_on_launch = true
  tags                    = { Name = "${local.project_name}-subnet-b" }
}

resource "aws_internet_gateway" "igw_b" {
  provider = aws.secondary
  vpc_id   = aws_vpc.vpc_b.id
  tags     = { Name = "${local.project_name}-igw-b" }
}

resource "aws_route_table" "rt_b" {
  provider = aws.secondary
  vpc_id   = aws_vpc.vpc_b.id
  tags     = { Name = "${local.project_name}-rt-b" }
}

resource "aws_route" "rt_b_igw" {
  provider               = aws.secondary
  route_table_id         = aws_route_table.rt_b.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw_b.id
}

resource "aws_route_table_association" "rta_b" {
  provider       = aws.secondary
  subnet_id      = aws_subnet.subnet_b.id
  route_table_id = aws_route_table.rt_b.id
}
