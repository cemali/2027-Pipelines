package terraform_test

import rego.v1

import data.terraform

digest := "123456789012.dkr.ecr.us-east-1.amazonaws.com/app@sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

change(type, actions, after) := {
	"address": sprintf("%s.x", [type]),
	"mode": "managed",
	"type": type,
	"change": {"actions": actions, "after": after},
}

plan(environment, changes) := {
	"variables": {"environment": {"value": environment}},
	"resource_changes": changes,
}

task(image, read_only) := change("aws_ecs_task_definition", ["create"], {
	"cpu": "256",
	"container_definitions": json.marshal([{"name": "app", "image": image, "readonlyRootFilesystem": read_only}]),
})

good_service := {
	"desired_count": 2,
	"alarms": [{"enable": true, "rollback": true}],
	"network_configuration": [{"assign_public_ip": false}],
	"deployment_configuration": [{
		"strategy": "BLUE_GREEN",
		"bake_time_in_minutes": "5",
		"lifecycle_hook": [{
			"target_type": "PAUSE",
			"lifecycle_stages": ["POST_TEST_TRAFFIC_SHIFT"],
			"timeout_configuration": [{"action": "ROLLBACK"}],
		}],
	}],
}

service(patch) := change("aws_ecs_service", ["create"], object.union(good_service, patch))

ingress(port) := change("aws_vpc_security_group_ingress_rule", ["create"], {"cidr_ipv4": "0.0.0.0/0", "from_port": port})

test_good_plan_passes if {
	count(terraform.deny) == 0 with input as plan("prod", [task(digest, true), service({}), ingress(443)])
}

test_tagged_image_is_refused if {
	count(terraform.deny) == 1 with input as plan("dev", [task("app:latest", true)])
}

test_writable_container_is_refused if {
	count(terraform.deny) == 1 with input as plan("dev", [task(digest, false)])
}

test_rolling_update_is_refused if {
	count(terraform.deny) == 2 with input as plan("dev", [service({"deployment_configuration": [{"strategy": "ROLLING"}]})])
}

test_missing_alarm_rollback_is_refused if {
	count(terraform.deny) == 1 with input as plan("dev", [service({"alarms": []})])
}

test_too_many_containers_is_refused if {
	count(terraform.deny) == 1 with input as plan("dev", [service({"desired_count": 50})])
}

test_open_ssh_is_refused if {
	count(terraform.deny) == 1 with input as plan("dev", [ingress(22)])
}

test_bucket_without_public_access_block_is_refused if {
	count(terraform.deny) == 1 with input as plan("dev", [change("aws_s3_bucket", ["create"], {})])
}

test_partial_public_access_block_is_refused if {
	block := {"block_public_acls": true, "block_public_policy": false, "ignore_public_acls": true, "restrict_public_buckets": true}
	count(terraform.deny) == 1 with input as plan("dev", [
		change("aws_s3_bucket", ["create"], {}),
		change("aws_s3_bucket_public_access_block", ["create"], block),
	])
}

test_missing_tag_is_refused if {
	count(terraform.deny) == 1 with input as plan("dev", [change("aws_vpc", ["create"], {"tags_all": {"ManagedBy": "terraform"}})])
}

test_replacing_the_load_balancer_is_refused_only_in_prod if {
	replacement := change("aws_lb", ["delete", "create"], {})
	count(terraform.deny) == 1 with input as plan("prod", [replacement])
	count(terraform.deny) == 0 with input as plan("dev", [replacement])
}

test_removing_the_service_is_refused_in_prod if {
	count(terraform.deny) == 1 with input as plan("prod", [change("aws_ecs_service", ["delete"], null)])
}

test_public_ip_is_refused_only_in_prod if {
	public := service({"network_configuration": [{"assign_public_ip": true}]})
	count(terraform.deny) == 1 with input as plan("prod", [public])
	count(terraform.deny) == 0 with input as plan("dev", [public])
}
