# --- Global IAM Role & Instance Profile for SSM Session Manager ---
# Note: IAM is global, so we use provider = aws.primary (created once, usable in all regions)
resource "aws_iam_role" "ssm_role" {
  provider = aws.primary
  name     = "${local.project_name}-ssm-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = format("%s.%s", "ec2", "amazonaws.com") }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  provider   = aws.primary
  role       = aws_iam_role.ssm_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "ssm_profile" {
  provider = aws.primary
  name     = "${local.project_name}-ssm-profile"
  role     = aws_iam_role.ssm_role.name
}

# --- Security Group for Primary VPC (Zero 0.0.0.0/0 Inbound) ---
resource "aws_security_group" "sg_a" {
  provider    = aws.primary
  name        = "${local.project_name}-sg-a"
  description = "Allow HTTP and ICMP strictly from Secondary VPC"
  vpc_id      = aws_vpc.vpc_a.id

  ingress {
    description = "HTTP from Secondary VPC"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.secondary_vpc_cidr]
  }

  ingress {
    description = "ICMP (Ping) from Secondary VPC"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [var.secondary_vpc_cidr]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.project_name}-sg-a" }
}

# --- Security Group for Secondary VPC (Zero 0.0.0.0/0 Inbound) ---
resource "aws_security_group" "sg_b" {
  provider    = aws.secondary
  name        = "${local.project_name}-sg-b"
  description = "Allow HTTP and ICMP strictly from Primary VPC"
  vpc_id      = aws_vpc.vpc_b.id

  ingress {
    description = "HTTP from Primary VPC"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.primary_vpc_cidr]
  }

  ingress {
    description = "ICMP (Ping) from Primary VPC"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [var.primary_vpc_cidr]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${local.project_name}-sg-b" }
}
