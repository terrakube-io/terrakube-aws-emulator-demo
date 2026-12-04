# Intentional apply-time failure: internet-facing ALB on a VPC with no Internet Gateway.
# Plan and OPA tag checks pass, then AWS Emulator rejects CreateLoadBalancer with 400 InvalidSubnet.
resource "aws_vpc" "isolated" {
  cidr_block = "10.99.0.0/16"

  tags = {
    Name        = "${var.name_prefix}-vpc"
    Environment = var.environment
    Owner       = var.owner
  }
}

resource "aws_subnet" "a" {
  vpc_id            = aws_vpc.isolated.id
  cidr_block        = "10.99.1.0/24"
  availability_zone = "us-east-1a"
}

resource "aws_subnet" "b" {
  vpc_id            = aws_vpc.isolated.id
  cidr_block        = "10.99.2.0/24"
  availability_zone = "us-east-1b"
}

resource "aws_security_group" "alb" {
  name   = "${var.name_prefix}-alb-sg"
  vpc_id = aws_vpc.isolated.id
}

resource "aws_lb" "broken_public_alb" {
  name               = "${var.name_prefix}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [aws_subnet.a.id, aws_subnet.b.id]

  tags = {
    Environment = var.environment
    Owner       = var.owner
  }
}
