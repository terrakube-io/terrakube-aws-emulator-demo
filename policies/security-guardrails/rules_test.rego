package terraform.analysis_test

import data.terraform.analysis
import rego.v1

test_s3_public_access_blocked_passes if {
	plan := {"resource_changes": [{
		"address": "aws_s3_bucket_public_access_block.this",
		"type": "aws_s3_bucket_public_access_block",
		"mode": "managed",
		"change": {
			"actions": ["create"],
			"after": {
				"block_public_acls": true,
				"block_public_policy": true,
				"ignore_public_acls": true,
				"restrict_public_buckets": true,
			},
		},
	}]}
	violations := analysis.deny with input as plan
	count(violations) == 0
}

test_s3_public_access_allowed_denied if {
	plan := {"resource_changes": [{
		"address": "aws_s3_bucket_public_access_block.this",
		"type": "aws_s3_bucket_public_access_block",
		"mode": "managed",
		"change": {
			"actions": ["create"],
			"after": {
				"block_public_acls": false,
				"block_public_policy": false,
				"ignore_public_acls": false,
				"restrict_public_buckets": false,
			},
		},
	}]}
	violations := analysis.deny with input as plan
	count(violations) == 1
	some v in violations
	v.rule_id == "aws_s3_public_access_block"
}

test_ec2_compliant_passes if {
	plan := {"resource_changes": [{
		"address": "aws_instance.app",
		"type": "aws_instance",
		"mode": "managed",
		"change": {
			"actions": ["create"],
			"after": {
				"instance_type": "t3.micro",
				"metadata_options": [{"http_tokens": "required"}],
			},
		},
	}]}
	violations := analysis.deny with input as plan
	count(violations) == 0
}

test_ec2_imdsv1_denied if {
	plan := {"resource_changes": [{
		"address": "aws_instance.app",
		"type": "aws_instance",
		"mode": "managed",
		"change": {
			"actions": ["create"],
			"after": {
				"instance_type": "t3.micro",
				"metadata_options": [{"http_tokens": "optional"}],
			},
		},
	}]}
	violations := analysis.deny with input as plan
	count(violations) == 1
	some v in violations
	v.rule_id == "aws_ec2_imdsv2_required"
}

test_ec2_disallowed_instance_type_denied if {
	plan := {"resource_changes": [{
		"address": "aws_instance.app",
		"type": "aws_instance",
		"mode": "managed",
		"change": {
			"actions": ["create"],
			"after": {
				"instance_type": "m5.4xlarge",
				"metadata_options": [{"http_tokens": "required"}],
			},
		},
	}]}
	violations := analysis.deny with input as plan
	count(violations) == 1
	some v in violations
	v.rule_id == "aws_ec2_allowed_instance_types"
}
