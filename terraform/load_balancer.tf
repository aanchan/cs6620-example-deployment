# ---------------------------------------------------------------
# ACM Certificate — ca-central-1 (for ALB)
# ---------------------------------------------------------------

resource "aws_acm_certificate" "backend" {
  domain_name       = var.backend_domain
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = { Name = "nemo-backend-cert-${var.environment}" }
}

# Outputs the DNS records needed to validate the certificate.
# Add these CNAME records to your DNS provider before running terraform apply.
# Terraform will wait here until validation completes.
resource "aws_acm_certificate_validation" "backend" {
  certificate_arn = aws_acm_certificate.backend.arn
}

# ---------------------------------------------------------------
# Application Load Balancer
# ---------------------------------------------------------------

resource "aws_lb" "main" {
  name               = "nemo-alb-${var.environment}"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [aws_subnet.public_1a.id, aws_subnet.public_1b.id]

  tags = { Name = "nemo-alb-${var.environment}" }
}

# ---------------------------------------------------------------
# Target Groups
# ---------------------------------------------------------------

resource "aws_lb_target_group" "websocket" {
  name     = "nemo-ws-tg-${var.environment}"
  port     = 8765
  protocol = "HTTP"
  vpc_id   = aws_vpc.main.id

  health_check {
    path                = "/health"
    port                = "8080"
    protocol            = "HTTP"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    interval            = 30
  }

  tags = { Name = "nemo-ws-tg-${var.environment}" }
}

resource "aws_lb_target_group_attachment" "websocket" {
  target_group_arn = aws_lb_target_group.websocket.arn
  target_id        = aws_instance.nemo_decoder.id
  port             = 8765
}

# ---------------------------------------------------------------
# Listeners
# ---------------------------------------------------------------

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate_validation.backend.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.websocket.arn
  }
}

resource "aws_lb_listener" "http_redirect" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}
