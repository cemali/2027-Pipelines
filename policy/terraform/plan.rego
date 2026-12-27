# Guardrails for every Terraform plan. Input is `terraform show -json tfplan`.
package terraform

import rego.v1

# What will exist after the plan is applied.
planned contains resource if {
	some resource in input.resource_changes
	resource.mode == "managed"
	resource.change.after != null
}

is_prod if input.variables.environment.value == "prod"

# --- Never public -------------------------------------------------------------

deny contains msg if {
	some resource in planned
	resource.type == "aws_vpc_security_group_ingress_rule"
	resource.change.after.cidr_ipv4 == "0.0.0.0/0"
	not resource.change.after.from_port in {80, 443}
	msg := sprintf("%s opens port %v to the internet. Only 80 and 443 may be public.", [resource.address, resource.change.after.from_port])
}

deny contains msg if {
	some resource in planned
	resource.type == "aws_s3_bucket_public_access_block"
	some setting in ["block_public_acls", "block_public_policy", "ignore_public_acls", "restrict_public_buckets"]
	resource.change.after[setting] != true
	msg := sprintf("%s must set %s = true.", [resource.address, setting])
}

deny contains msg if {
	buckets := count([r | some r in planned; r.type == "aws_s3_bucket"])
	blocks := count([r | some r in planned; r.type == "aws_s3_bucket_public_access_block"])
	buckets > blocks
	msg := "Every S3 bucket needs an aws_s3_bucket_public_access_block."
}

# --- Tags ---------------------------------------------------------------------

deny contains msg if {
	some resource in planned
	is_object(resource.change.after.tags_all)
	some tag in ["Application", "ManagedBy"]
	not resource.change.after.tags_all[tag]
	msg := sprintf("%s has no %s tag.", [resource.address, tag])
}

# --- Size ---------------------------------------------------------------------

deny contains msg if {
	some resource in planned
	resource.type == "aws_ecs_task_definition"
	to_number(resource.change.after.cpu) > 1024
	msg := sprintf("%s asks for %v CPU units. The limit is 1024.", [resource.address, resource.change.after.cpu])
}

deny contains msg if {
	some resource in planned
	resource.type == "aws_ecs_service"
	resource.change.after.desired_count > 6
	msg := sprintf("%s asks for %v containers. The limit is 6.", [resource.address, resource.change.after.desired_count])
}

# --- Safe releases ------------------------------------------------------------

deny contains msg if {
	some container in containers
	not regex.match(`@sha256:[0-9a-f]{64}$`, container.image)
	msg := sprintf("Container %s must be pinned by digest, not %s.", [container.name, container.image])
}

deny contains msg if {
	some container in containers
	not container.readonlyRootFilesystem
	msg := sprintf("Container %s must have a read-only root file system.", [container.name])
}

containers contains container if {
	some resource in planned
	resource.type == "aws_ecs_task_definition"
	some container in json.unmarshal(resource.change.after.container_definitions)
}

deny contains msg if {
	some service in services
	not blue_green(service)
	msg := sprintf("%s must use the BLUE_GREEN strategy with a bake time of at least 1 minute.", [service.address])
}

deny contains msg if {
	some service in services
	not rolls_back_on_alarm(service)
	msg := sprintf("%s must roll back when a CloudWatch alarm fires.", [service.address])
}

deny contains msg if {
	some service in services
	not waits_for_approval(service)
	msg := sprintf("%s must pause after the test traffic shift and roll back if nobody answers.", [service.address])
}

services contains resource if {
	some resource in planned
	resource.type == "aws_ecs_service"
}

blue_green(service) if {
	some config in service.change.after.deployment_configuration
	config.strategy == "BLUE_GREEN"
	to_number(config.bake_time_in_minutes) >= 1
}

rolls_back_on_alarm(service) if {
	some alarms in service.change.after.alarms
	alarms.enable
	alarms.rollback
}

waits_for_approval(service) if {
	some config in service.change.after.deployment_configuration
	some hook in config.lifecycle_hook
	hook.target_type == "PAUSE"
	"POST_TEST_TRAFFIC_SHIFT" in hook.lifecycle_stages
	some timeout in hook.timeout_configuration
	timeout.action == "ROLLBACK"
}

# --- No destruction in prod ---------------------------------------------------

# Replacing any of these takes the site down. If you mean to, change this policy
# in the same pull request, so the exception is reviewed too.
protected := {
	"aws_ecs_cluster",
	"aws_ecs_service",
	"aws_lb",
	"aws_lb_listener",
	"aws_lb_listener_rule",
	"aws_lb_target_group",
	"aws_nat_gateway",
	"aws_subnet",
	"aws_vpc",
}

deny contains msg if {
	is_prod
	some resource in input.resource_changes
	resource.type in protected
	"delete" in resource.change.actions
	msg := sprintf("%s would be destroyed or replaced in prod.", [resource.address])
}

deny contains msg if {
	is_prod
	some service in services
	some network in service.change.after.network_configuration
	network.assign_public_ip
	msg := sprintf("%s must not give containers public IP addresses in prod.", [service.address])
}
