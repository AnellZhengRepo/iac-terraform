output "vpc_peering_status" {
  description = "Active status of the cross-region VPC peering connection"
  value       = aws_vpc_peering_connection_accepter.secondary_accepter.accept_status
}

output "step_1_connect_ec2_a" {
  description = "Run this in your local terminal to connect to Primary EC2 via SSM"
  value       = "aws ssm start-session --target ${aws_instance.ec2_a.id} --region ${var.primary_region}"
}

output "step_2_test_peering_from_ec2_a" {
  description = "Run these commands inside the EC2 A SSM session to verify peering"
  value       = "ping -c 3 ${aws_instance.ec2_b.private_ip} && curl http://${aws_instance.ec2_b.private_ip}"
}
