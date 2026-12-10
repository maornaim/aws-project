data "aws_ec2_managed_prefix_list" "cloudfront" {
  provider = aws.frankfurt

  name = "com.amazonaws.global.cloudfront.origin-facing"
}

resource "aws_security_group" "cloudfront_load_balancer" {
  provider = aws.frankfurt

  name        = "maor-devops-cloudfront-lb-sg"
  description = "Allow HTTP traffic from CloudFront to the load balancer"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "HTTP from CloudFront origin-facing servers"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    prefix_list_ids = [data.aws_ec2_managed_prefix_list.cloudfront.id]
  }

  egress {
    description = "Allow traffic from the load balancer to the cluster"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  tags = {
    Name    = "maor-devops-cloudfront-lb-sg"
    Project = "maor-devops"
  }
}

data "aws_ec2_managed_prefix_list" "cloudfront_tel_aviv" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

resource "aws_security_group" "cloudfront_load_balancer_tel_aviv" {
  name        = "maor-devops-cloudfront-lb-sg"
  description = "Allow HTTP traffic from CloudFront to the load balancer"
  vpc_id      = aws_vpc.tel_aviv.id

  ingress {
    description     = "HTTP from CloudFront origin-facing servers"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    prefix_list_ids = [data.aws_ec2_managed_prefix_list.cloudfront_tel_aviv.id]
  }

  egress {
    description = "Allow traffic from the load balancer to the cluster"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.tel_aviv.cidr_block]
  }

  tags = {
    Name    = "maor-devops-cloudfront-lb-sg"
    Project = "maor-devops"
  }
}

output "cloudfront_load_balancer_security_group_id" {
  description = "Security group ID for the Kubernetes load balancer"
  value       = aws_security_group.cloudfront_load_balancer_tel_aviv.id
}
