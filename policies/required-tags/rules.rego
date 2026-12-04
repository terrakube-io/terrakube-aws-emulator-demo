package terraform.analysis

import rego.v1

taggable_types := {
	"aws_s3_bucket",
	"aws_vpc",
	"aws_instance",
	"aws_lb",
	"aws_lambda_function",
	"aws_db_instance",
	"aws_eks_cluster",
}

required_tag_keys := {"Environment", "Owner"}

deny contains violation if {
	some res in input.resource_changes
	res.mode == "managed"
	res.type in taggable_types
	is_create_or_update(res)

	after := object.get(res.change, "after", {})
	tags := effective_tags(after)

	missing := [k |
		some k in required_tag_keys
		not has_non_empty_tag(tags, k)
	]
	count(missing) > 0

	violation := {
		"rule_id": "aws_required_tags",
		"resource": res.address,
		"message": sprintf("Resource %s is missing required non-empty tags: %v", [res.address, sort(missing)]),
	}
}

is_create_or_update(res) if {
	"create" in res.change.actions
}

is_create_or_update(res) if {
	"update" in res.change.actions
}

effective_tags(after) := tags if {
	is_object(after)
	t := object.get(after, "tags", {})
	is_object(t)
	tags := t
} else := {}

has_non_empty_tag(tags, key) if {
	val := object.get(tags, key, "")
	is_string(val)
	trim_space(val) != ""
}
