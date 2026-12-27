# Runs against a fake AWS, so it needs no account and costs nothing.
mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }
  mock_data "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/example"
    }
  }
  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/example/0123456789abcdef"
    }
  }
}

variables {
  app_version = "1.0.0-abc1234"
  image       = "123456789012.dkr.ecr.us-east-1.amazonaws.com/bluegreen-demo@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

  # Overridden per run.
  environment   = "dev"
  vpc_cidr      = "10.10.0.0/16"
  private_tasks = false
  task_count    = 1
  bake_minutes  = 2
}

run "dev_is_cheap" {
  command = plan

  assert {
    condition     = length(aws_nat_gateway.main) == 0
    error_message = "Dev should not pay for a NAT gateway."
  }
}

run "prod_is_private" {
  command = plan

  variables {
    environment   = "prod"
    private_tasks = true
    task_count    = 2
  }

  assert {
    condition     = length(aws_nat_gateway.main) == 1 && !aws_ecs_service.app.network_configuration[0].assign_public_ip
    error_message = "Prod containers must sit in private subnets."
  }
}

run "users_start_on_blue" {
  command = plan

  assert {
    condition     = [for g in aws_lb_listener_rule.production.action[0].forward[0].target_group : g.weight] == [100, 0] || [for g in aws_lb_listener_rule.production.action[0].forward[0].target_group : g.weight] == [0, 100]
    error_message = "Exactly one color must receive user traffic."
  }
}

run "tags_are_refused" {
  command = plan

  variables {
    image = "123456789012.dkr.ecr.us-east-1.amazonaws.com/bluegreen-demo:latest"
  }

  expect_failures = [var.image]
}

run "prod_refuses_a_simulated_failure" {
  command = plan

  variables {
    environment      = "prod"
    simulate_failure = true
  }

  expect_failures = [var.simulate_failure]
}

run "https_is_two_settings" {
  command = plan

  variables {
    certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-2222-3333-4444-555555555555"
    domain_name     = "demo.example.com"
  }

  assert {
    condition     = aws_lb_listener.main.protocol == "HTTPS" && aws_lb_listener.redirect[0].default_action[0].redirect[0].status_code == "HTTP_301"
    error_message = "With a certificate, users must get HTTPS and plain HTTP must redirect."
  }

  assert {
    condition     = output.url == "https://demo.example.com"
    error_message = "The release tests must call the name on the certificate."
  }
}

run "a_certificate_needs_its_domain" {
  command = plan

  variables {
    certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-2222-3333-4444-555555555555"
  }

  expect_failures = [var.domain_name]
}
