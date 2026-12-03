package terraform.analysis_test

import data.terraform.analysis
import rego.v1

test_compliant_tags_allowed if {
	plan := {"resource_changes": [{
		"address": "aws_s3_bucket.data",
		"type": "aws_s3_bucket",
		"mode": "managed",
		"change": {
			"actions": ["create"],
			"after": {
				"bucket": "demo-bucket",
				"tags": {"Environment": "dev", "Owner": "platform-team"},
			},
		},
	}]}
	violations := analysis.deny with input as plan
	count(violations) == 0
}

test_missing_owner_tag_denied if {
	plan := {"resource_changes": [{
		"address": "aws_vpc.main",
		"type": "aws_vpc",
		"mode": "managed",
		"change": {
			"actions": ["create"],
			"after": {
				"cidr_block": "10.10.0.0/16",
				"tags": {"Environment": "dev"},
			},
		},
	}]}
	violations := analysis.deny with input as plan
	count(violations) == 1
	some v in violations
	v.rule_id == "aws_required_tags"
}

test_empty_environment_tag_denied if {
	plan := {"resource_changes": [{
		"address": "aws_instance.app",
		"type": "aws_instance",
		"mode": "managed",
		"change": {
			"actions": ["update"],
			"after": {
				"instance_type": "t3.micro",
				"tags": {"Environment": "   ", "Owner": "app-team"},
			},
		},
	}]}
	violations := analysis.deny with input as plan
	count(violations) == 1
	some v in violations
	v.rule_id == "aws_required_tags"
}

test_delete_action_ignored if {
	plan := {"resource_changes": [{
		"address": "aws_s3_bucket.old",
		"type": "aws_s3_bucket",
		"mode": "managed",
		"change": {
			"actions": ["delete"],
			"after": null,
		},
	}]}
	violations := analysis.deny with input as plan
	count(violations) == 0
}
