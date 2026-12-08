resource "aws_instance" "ec2_a" {
  provider               = aws.primary
  ami                    = data.aws_ami.al2023_primary.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.subnet_a.id
  vpc_security_group_ids = [aws_security_group.sg_a.id]
  iam_instance_profile   = aws_iam_instance_profile.ssm_profile.name

  user_data = <<-EOF
              #!/bin/bash
              dnf update -y
              dnf install -y nginx
              echo "<h1>Hello from Primary VPC (${var.primary_region})</h1>" > /usr/share/nginx/html/index.html
              echo "<p>Private IP: $(hostname -I)</p>" >> /usr/share/nginx/html/index.html
              systemctl enable --now nginx
              EOF

  tags = { Name = "${local.project_name}-ec2-a" }
}

resource "aws_instance" "ec2_b" {
  provider               = aws.secondary
  ami                    = data.aws_ami.al2023_secondary.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.subnet_b.id
  vpc_security_group_ids = [aws_security_group.sg_b.id]
  iam_instance_profile   = aws_iam_instance_profile.ssm_profile.name

  user_data = <<-EOF
              #!/bin/bash
              dnf update -y
              dnf install -y nginx
              echo "<h1>Hello from Secondary VPC (${var.secondary_region})</h1>" > /usr/share/nginx/html/index.html
              echo "<p>Private IP: $(hostname -I)</p>" >> /usr/share/nginx/html/index.html
              systemctl enable --now nginx
              EOF

  tags = { Name = "${local.project_name}-ec2-b" }
}
