package terraform.analysis

import rego.v1

allowed_instance_types := {"t3.micro", "t3.small", "t3.medium"}

# Rule 1: S3 Bucket Public Access Block must be fully enabled
deny contains violation if {
	some res in input.resource_changes
	res.mode == "managed"
	res.type == "aws_s3_bucket_public_access_block"
	is_create_or_update(res)

	after := object.get(res.change, "after", {})
	is_public_access_allowed(after)

	violation := {
		"rule_id": "aws_s3_public_access_block",
		"resource": res.address,
		"message": "S3 Public Access Block must enable block_public_acls, block_public_policy, ignore_public_acls, and restrict_public_buckets.",
	}
}

# Rule 2: EC2 instances must require IMDSv2 (http_tokens = "required")
deny contains violation if {
	some res in input.resource_changes
	res.mode == "managed"
	res.type == "aws_instance"
	is_create_or_update(res)

	after := object.get(res.change, "after", {})
	meta := object.get(after, "metadata_options", null)
	not is_imdsv2_enforced(meta)

	violation := {
		"rule_id": "aws_ec2_imdsv2_required",
		"resource": res.address,
		"message": "EC2 instances must enforce IMDSv2 with metadata_options.http_tokens = 'required'.",
	}
}

# Rule 3: EC2 instances must use approved instance types
deny contains violation if {
	some res in input.resource_changes
	res.mode == "managed"
	res.type == "aws_instance"
	is_create_or_update(res)

	after := object.get(res.change, "after", {})
	itype := object.get(after, "instance_type", "")
	not itype in allowed_instance_types

	violation := {
		"rule_id": "aws_ec2_allowed_instance_types",
		"resource": res.address,
		"message": sprintf("Instance type '%s' is not allowed. Approved types: %v", [itype, sort([t | some t in allowed_instance_types])]),
	}
}

# Rule 4: RDS instances must enable storage encryption
deny contains violation if {
	some res in input.resource_changes
	res.mode == "managed"
	res.type == "aws_db_instance"
	is_create_or_update(res)

	after := object.get(res.change, "after", {})
	object.get(after, "storage_encrypted", false) != true

	violation := {
		"rule_id": "aws_rds_encryption_required",
		"resource": res.address,
		"message": "RDS instances must enable storage encryption (storage_encrypted = true).",
	}
}

# Rule 5: RDS instances must not be publicly accessible
deny contains violation if {
	some res in input.resource_changes
	res.mode == "managed"
	res.type == "aws_db_instance"
	is_create_or_update(res)

	after := object.get(res.change, "after", {})
	object.get(after, "publicly_accessible", false) == true

	violation := {
		"rule_id": "aws_rds_not_publicly_accessible",
		"resource": res.address,
		"message": "RDS instances must not be publicly accessible (publicly_accessible = false).",
	}
}

is_create_or_update(res) if {
	"create" in res.change.actions
}

is_create_or_update(res) if {
	"update" in res.change.actions
}

is_public_access_allowed(after) if {
	object.get(after, "block_public_acls", false) != true
}

is_public_access_allowed(after) if {
	object.get(after, "block_public_policy", false) != true
}

is_public_access_allowed(after) if {
	object.get(after, "ignore_public_acls", false) != true
}

is_public_access_allowed(after) if {
	object.get(after, "restrict_public_buckets", false) != true
}

is_imdsv2_enforced(meta) if {
	is_array(meta)
	count(meta) > 0
	meta[0].http_tokens == "required"
}

is_imdsv2_enforced(meta) if {
	is_object(meta)
	meta.http_tokens == "required"
}
