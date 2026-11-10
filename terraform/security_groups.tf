resource "aws_security_group" "alb" {
  name        = "nemo-alb-sg-${var.environment}"
  description = "ALB - allows public HTTP and HTTPS"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "nemo-alb-sg-${var.environment}" }
}

resource "aws_security_group" "ec2" {
  name        = "nemo-decoder-sg-${var.environment}"
  description = "EC2 - accepts traffic from ALB only"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "WebSocket from ALB"
    from_port       = 8765
    to_port         = 8765
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  ingress {
    description     = "Health check from ALB"
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "nemo-decoder-sg-${var.environment}" }
}
