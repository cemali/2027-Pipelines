# Roles live here, not in infra/app, so the pipeline never needs permission to
# create or change IAM roles. It can only hand these ones to ECS.

data "aws_iam_policy_document" "assume_by_tasks" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "assume_by_ecs" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs.amazonaws.com"]
    }
  }
}

# Pulls the image and writes logs while a container starts.
resource "aws_iam_role" "execution" {
  for_each = var.environments

  name               = "${var.app_name}-${each.key}-execution"
  assume_role_policy = data.aws_iam_policy_document.assume_by_tasks.json
}

resource "aws_iam_role_policy_attachment" "execution" {
  for_each = var.environments

  role       = aws_iam_role.execution[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# The app's own identity. It has no permissions until the app needs some.
resource "aws_iam_role" "task" {
  for_each = var.environments

  name               = "${var.app_name}-${each.key}-task"
  assume_role_policy = data.aws_iam_policy_document.assume_by_tasks.json
}

# Lets ECS move load balancer traffic between blue and green.
resource "aws_iam_role" "traffic" {
  for_each = var.environments

  name               = "${var.app_name}-${each.key}-traffic"
  assume_role_policy = data.aws_iam_policy_document.assume_by_ecs.json
}

resource "aws_iam_role_policy_attachment" "traffic" {
  for_each = var.environments

  role       = aws_iam_role.traffic[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/AmazonECSInfrastructureRolePolicyForLoadBalancers"
}

# --- Deploy role: one per environment ----------------------------------------

resource "aws_iam_role" "deploy" {
  for_each = var.environments

  name                 = "${var.app_name}-${each.key}-deploy"
  assume_role_policy   = data.aws_iam_policy_document.github_trust[each.key].json
  max_session_duration = 7200
}

data "aws_iam_policy_document" "deploy" {
  for_each = var.environments

  statement {
    sid       = "ReadStateBucket"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.state.arn]
  }

  statement {
    sid       = "OwnStateFile"
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["${aws_s3_bucket.state.arn}/app/${each.key}.tfstate"]
  }

  statement {
    sid       = "OwnStateLock"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${aws_s3_bucket.state.arn}/app/${each.key}.tfstate.tflock"]
  }

  statement {
    sid       = "ReadArtifact"
    actions   = ["ecr:BatchGetImage", "ecr:DescribeImages"]
    resources = [aws_ecr_repository.app.arn]
  }

  # Staging marks the images it has proven. Tags are immutable, so this can add
  # a tag but never move one.
  dynamic "statement" {
    for_each = each.key == "staging" ? [1] : []
    content {
      sid       = "MarkArtifactVerified"
      actions   = ["ecr:PutImage"]
      resources = [aws_ecr_repository.app.arn]
    }
  }

  statement {
    sid       = "NetworkAndLoadBalancer"
    actions   = ["ec2:*", "elasticloadbalancing:*"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  # The statement above is broad. This one keeps, say, the dev role away from
  # anything tagged as another environment.
  statement {
    sid       = "StayOutOfOtherEnvironments"
    effect    = "Deny"
    actions   = ["ec2:*", "elasticloadbalancing:*", "ecs:*"]
    resources = ["*"]

    condition {
      test     = "Null"
      variable = "aws:ResourceTag/Environment"
      values   = ["false"]
    }

    condition {
      test     = "StringNotEquals"
      variable = "aws:ResourceTag/Environment"
      values   = [each.key]
    }
  }

  statement {
    sid = "EcsWithoutResourceScope"
    actions = [
      "ecs:CreateCluster",
      "ecs:DeregisterTaskDefinition",
      "ecs:Describe*",
      "ecs:List*",
      "ecs:RegisterTaskDefinition",
    ]
    resources = ["*"]
  }

  statement {
    sid     = "OwnEcsResources"
    actions = ["ecs:*"]
    resources = [
      for kind in ["cluster", "service", "service-deployment", "service-revision", "task", "task-definition"] :
      "arn:aws:ecs:${var.region}:${local.account_id}:${kind}/${var.app_name}-${each.key}*"
    ]
  }

  statement {
    sid     = "OwnLogsAndAlarms"
    actions = ["cloudwatch:*", "logs:*"]
    resources = [
      "arn:aws:cloudwatch:${var.region}:${local.account_id}:alarm:${var.app_name}-${each.key}*",
      "arn:aws:logs:${var.region}:${local.account_id}:log-group:/${var.app_name}/${each.key}*",
    ]
  }

  statement {
    sid       = "ReadLogsAndAlarms"
    actions   = ["cloudwatch:DescribeAlarms", "logs:DescribeLogGroups"]
    resources = ["*"]
  }

  statement {
    sid     = "UseOwnRoles"
    actions = ["iam:GetRole", "iam:PassRole"]
    resources = [
      aws_iam_role.execution[each.key].arn,
      aws_iam_role.task[each.key].arn,
      aws_iam_role.traffic[each.key].arn,
    ]
  }

  # AWS creates these the first time an account uses ECS or a load balancer.
  statement {
    sid       = "FirstUseServiceRoles"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "iam:AWSServiceName"
      values   = ["ecs.amazonaws.com", "elasticloadbalancing.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "deploy" {
  for_each = var.environments

  name   = "deploy"
  role   = aws_iam_role.deploy[each.key].id
  policy = data.aws_iam_policy_document.deploy[each.key].json
}
