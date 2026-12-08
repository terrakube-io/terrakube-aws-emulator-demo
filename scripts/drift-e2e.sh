#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TFVARS_FILE="${REPO_ROOT}/terrakube-bootstrap/terraform.tfvars"

read_tfvar_string() {
  local key="$1"
  if [[ -f "${TFVARS_FILE}" ]]; then
    sed -nE "s/^[[:space:]]*${key}[[:space:]]*=[[:space:]]*\"([^\"]+)\".*/\\1/p" "${TFVARS_FILE}" | head -n 1 || true
  fi
}

read_tfvar_bool() {
  local key="$1"
  if [[ -f "${TFVARS_FILE}" ]]; then
    sed -nE "s/^[[:space:]]*${key}[[:space:]]*=[[:space:]]*(true|false).*/\\1/p" "${TFVARS_FILE}" | head -n 1 || true
  fi
}

TFVAR_TERRAKUBE_ENDPOINT="$(read_tfvar_string "terrakube_endpoint")"
TFVAR_ORGANIZATION_NAME="$(read_tfvar_string "organization_name")"
TFVAR_AWS_EMULATOR_ENDPOINT="$(read_tfvar_string "aws_emulator_endpoint")"
TFVAR_INSECURE_TLS="$(read_tfvar_bool "insecure_http_client")"

TERRAKUBE_API_URL="${TERRAKUBE_API_URL:-${TFVAR_TERRAKUBE_ENDPOINT:-https://terrakube-api.localhost}}"
ORGANIZATION_NAME="${ORGANIZATION_NAME:-${TFVAR_ORGANIZATION_NAME:-simple-aws-emulator}}"
AWS_EMULATOR_URL="${AWS_EMULATOR_URL:-${TFVAR_AWS_EMULATOR_ENDPOINT:-https://aws-emulator.localhost}}"
AWS_REGION="${AWS_REGION:-us-east-1}"
INSECURE_TLS="${INSECURE_TLS:-${TFVAR_INSECURE_TLS:-false}}"
POLL_INTERVAL_SECONDS="${POLL_INTERVAL_SECONDS:-3}"
POLL_TIMEOUT_SECONDS="${POLL_TIMEOUT_SECONDS:-180}"
AUTO_PAUSE_CHECKS="${AUTO_PAUSE_CHECKS:-5}"

DRIFT_WORKSPACES=(
  "12-drift-manual-remediate"
  "13-drift-auto-remediate"
  "14-drift-scheduled-custom"
  "15-drift-auto-pause-error"
)

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Error: required command '$1' not found in PATH." >&2
    exit 1
  fi
}

require_cmd curl
require_cmd jq

CURL_FLAGS=(-sS)
if [[ "${INSECURE_TLS}" == "true" ]]; then
  CURL_FLAGS+=(-k)
fi

resolve_token() {
  if [[ -n "${TERRAKUBE_TOKEN:-}" ]]; then
    return 0
  fi
  if [[ -f "${TFVARS_FILE}" ]]; then
    local parsed
    parsed="$(sed -nE 's/^[[:space:]]*terrakube_token[[:space:]]*=[[:space:]]*"([^"]+)".*/\1/p' "${TFVARS_FILE}" | head -n 1 || true)"
    if [[ -n "${parsed}" ]]; then
      TERRAKUBE_TOKEN="${parsed}"
      return 0
    fi
  fi
  echo "Error: TERRAKUBE_TOKEN is not set and terrakube_token was not found in ${TFVARS_FILE}." >&2
  exit 1
}

api_request() {
  local method="$1"
  local path="$2"
  local body="${3:-}"
  local content_type="${4:-application/vnd.api+json}"

  local url="${TERRAKUBE_API_URL%/}${path}"
  local tmp_file http_code
  tmp_file="$(mktemp)"

  if [[ -n "${body}" ]]; then
    http_code="$(curl "${CURL_FLAGS[@]}" -o "${tmp_file}" -w "%{http_code}" \
      -X "${method}" \
      -H "Authorization: Bearer ${TERRAKUBE_TOKEN}" \
      -H "Content-Type: ${content_type}" \
      -H "Accept: application/vnd.api+json, application/json" \
      --data "${body}" \
      "${url}")"
  else
    http_code="$(curl "${CURL_FLAGS[@]}" -o "${tmp_file}" -w "%{http_code}" \
      -X "${method}" \
      -H "Authorization: Bearer ${TERRAKUBE_TOKEN}" \
      -H "Accept: application/vnd.api+json, application/json" \
      "${url}")"
  fi

  if [[ "${http_code}" -lt 200 || "${http_code}" -ge 300 ]]; then
    echo "HTTP ${http_code} ${method} ${url}" >&2
    cat "${tmp_file}" >&2
    echo "" >&2
    rm -f "${tmp_file}"
    return 1
  fi

  cat "${tmp_file}"
  rm -f "${tmp_file}"
}

resolve_org_id() {
  local resp org_id
  resp="$(api_request GET "/api/v1/organization")"
  org_id="$(printf '%s' "${resp}" | jq -r --arg name "${ORGANIZATION_NAME}" '.data[] | select(.attributes.name == $name) | .id' | head -n 1)"
  if [[ -z "${org_id}" || "${org_id}" == "null" ]]; then
    echo "Error: organization '${ORGANIZATION_NAME}' not found at ${TERRAKUBE_API_URL}." >&2
    exit 1
  fi
  printf '%s' "${org_id}"
}

resolve_workspace_id() {
  local org_id="$1"
  local ws_name="$2"
  local resp ws_id
  resp="$(api_request GET "/api/v1/organization/${org_id}/workspace?filter%5Bworkspace%5D=name==${ws_name}")"
  ws_id="$(printf '%s' "${resp}" | jq -r --arg name "${ws_name}" '.data[] | select(.attributes.name == $name) | .id' | head -n 1)"
  if [[ -z "${ws_id}" || "${ws_id}" == "null" ]]; then
    echo "Error: workspace '${ws_name}' not found in organization '${ORGANIZATION_NAME}'." >&2
    exit 1
  fi
  printf '%s' "${ws_id}"
}

resolve_template_id() {
  local org_id="$1"
  local tpl_name="$2"
  local resp tpl_id
  resp="$(api_request GET "/api/v1/organization/${org_id}/template")"
  tpl_id="$(printf '%s' "${resp}" | jq -r --arg name "${tpl_name}" '.data[] | select(.attributes.name == $name) | .id' | head -n 1)"
  if [[ -z "${tpl_id}" || "${tpl_id}" == "null" ]]; then
    echo "Error: template '${tpl_name}' not found in organization '${ORGANIZATION_NAME}'." >&2
    exit 1
  fi
  printf '%s' "${tpl_id}"
}

patch_workspace_drift() {
  local org_id="$1"
  local ws_name="$2"
  local attributes_json="$3"
  local ws_id payload

  ws_id="$(resolve_workspace_id "${org_id}" "${ws_name}")"
  payload="$(jq -nc --arg id "${ws_id}" --argjson attrs "${attributes_json}" \
    '{data: {type: "workspace", id: $id, attributes: $attrs}}')"

  api_request PATCH "/api/v1/organization/${org_id}/workspace/${ws_id}" "${payload}" >/dev/null
  echo "Configured drift settings on ${ws_name} (${ws_id}): ${attributes_json}"
}

poll_job() {
  local org_id="$1"
  local job_id="$2"
  local deadline=$(( $(date +%s) + POLL_TIMEOUT_SECONDS ))
  local status=""

  while (( $(date +%s) <= deadline )); do
    local resp
    resp="$(api_request GET "/api/v1/organization/${org_id}/job/${job_id}")"
    status="$(printf '%s' "${resp}" | jq -r '.data.attributes.status // ""')"
    case "${status}" in
      completed|failed|cancelled|rejected)
        printf '%s' "${status}"
        return 0
        ;;
    esac
    sleep "${POLL_INTERVAL_SECONDS}"
  done

  echo "Error: timed out waiting for job ${job_id} (last status: ${status:-unknown})." >&2
  return 1
}

get_latest_workspace_job_id() {
  local org_id="$1"
  local ws_id="$2"
  local resp
  resp="$(api_request GET "/api/v1/organization/${org_id}/job?filter%5Bjob%5D=workspace.id==${ws_id}&sort=-id&page%5Blimit%5D=1")"
  printf '%s' "${resp}" | jq -r '.data[0].id // ""'
}

print_workspace_drift_summary() {
  local org_id="$1"
  local ws_name="$2"
  local ws_id resp
  ws_id="$(resolve_workspace_id "${org_id}" "${ws_name}")"
  resp="$(api_request GET "/api/v1/organization/${org_id}/workspace/${ws_id}")"
  printf '%s' "${resp}" | jq -r --arg name "${ws_name}" '
    .data.attributes as $a |
    "\($name) | enabled=\($a.driftDetectionEnabled // false) mode=\($a.driftScheduleMode // "NIGHTLY_BATCH") autoRemediate=\($a.driftAutoRemediate // false) status=\($a.driftStatus // "never_checked") counts=+\($a.driftAdd // 0)~\($a.driftChange // 0)-\($a.driftDestroy // 0) failures=\($a.driftConsecutiveFailures // 0) paused=\($a.driftAutoPaused // false)"
  '
}

cmd_configure() {
  resolve_token
  local org_id
  org_id="$(resolve_org_id)"

  patch_workspace_drift "${org_id}" "12-drift-manual-remediate" \
    '{"driftDetectionEnabled":true,"driftScheduleMode":"NIGHTLY_BATCH","driftAutoRemediate":false}'

  patch_workspace_drift "${org_id}" "13-drift-auto-remediate" \
    '{"driftDetectionEnabled":true,"driftScheduleMode":"NIGHTLY_BATCH","driftAutoRemediate":true}'

  patch_workspace_drift "${org_id}" "14-drift-scheduled-custom" \
    '{"driftDetectionEnabled":true,"driftScheduleMode":"CUSTOM","driftCron":"0 */5 * * * ?","driftTimezone":"UTC","driftAutoRemediate":false}'

  patch_workspace_drift "${org_id}" "15-drift-auto-pause-error" \
    '{"driftDetectionEnabled":true,"driftScheduleMode":"NIGHTLY_BATCH","driftAutoRemediate":false}'
}

cmd_baseline() {
  resolve_token
  local org_id tpl_id
  org_id="$(resolve_org_id)"
  tpl_id="$(resolve_template_id "${org_id}" "Plan and Apply")"

  local baseline_workspaces=(
    "12-drift-manual-remediate"
    "13-drift-auto-remediate"
    "14-drift-scheduled-custom"
  )

  for ws_name in "${baseline_workspaces[@]}"; do
    local ws_id payload resp job_id final_status
    ws_id="$(resolve_workspace_id "${org_id}" "${ws_name}")"
    payload="$(jq -nc --arg tpl "${tpl_id}" --arg ws "${ws_id}" '{
      data: {
        type: "job",
        attributes: {
          templateReference: $tpl,
          via: "API"
        },
        relationships: {
          workspace: {
            data: { type: "workspace", id: $ws }
          }
        }
      }
    }')"
    resp="$(api_request POST "/api/v1/organization/${org_id}/job" "${payload}")"
    job_id="$(printf '%s' "${resp}" | jq -r '.data.id')"
    echo "Triggered baseline Plan & Apply job #${job_id} on ${ws_name}..."
    final_status="$(poll_job "${org_id}" "${job_id}")"
    echo "Baseline job #${job_id} (${ws_name}) finished with status: ${final_status}"
    if [[ "${final_status}" != "completed" ]]; then
      echo "Error: baseline job #${job_id} on ${ws_name} failed (${final_status})." >&2
      return 1
    fi
  done
}

s3_request() {
  local method="$1"
  local url="$2"
  local body="${3:-}"

  local amz_date
  amz_date="$(date -u +%Y%m%d)"
  local auth_header="AWS4-HMAC-SHA256 Credential=test/${amz_date}/${AWS_REGION}/s3/aws4_request, SignedHeaders=host, Signature=0000000000000000000000000000000000000000000000000000000000000000"
  local tmp_file http_code
  tmp_file="$(mktemp)"

  if [[ -n "${body}" ]]; then
    http_code="$(curl "${CURL_FLAGS[@]}" -o "${tmp_file}" -w "%{http_code}" \
      -X "${method}" \
      -H "Authorization: ${auth_header}" \
      -H "X-Amz-Content-Sha256: UNSIGNED-PAYLOAD" \
      -H "Content-Type: application/xml" \
      --data "${body}" \
      "${url}")"
  else
    http_code="$(curl "${CURL_FLAGS[@]}" -o "${tmp_file}" -w "%{http_code}" \
      -X "${method}" \
      -H "Authorization: ${auth_header}" \
      -H "X-Amz-Content-Sha256: UNSIGNED-PAYLOAD" \
      "${url}")"
  fi

  if [[ "${http_code}" -lt 200 || "${http_code}" -ge 300 ]]; then
    echo "HTTP ${http_code} ${method} ${url}" >&2
    cat "${tmp_file}" >&2
    echo "" >&2
    rm -f "${tmp_file}"
    return 1
  fi

  rm -f "${tmp_file}"
}

cmd_induce_drift() {
  local bucket="${1:-}"
  if [[ -z "${bucket}" ]]; then
    echo "Usage: $0 induce-drift <bucket-name>" >&2
    exit 1
  fi

  local base="${AWS_EMULATOR_URL%/}/${bucket}"

  echo "Mutating bucket '${bucket}' out-of-band on ${AWS_EMULATOR_URL}..."

  # 1. Suspend S3 versioning (~1 change)
  s3_request PUT "${base}?versioning" \
    '<VersioningConfiguration xmlns="http://s3.amazonaws.com/doc/2006-03-01/"><Status>Suspended</Status></VersioningConfiguration>'

  # 2. Alter S3 bucket tags (~1 change)
  s3_request PUT "${base}?tagging" \
    '<Tagging xmlns="http://s3.amazonaws.com/doc/2006-03-01/"><TagSet><Tag><Key>Environment</Key><Value>dev</Value></Tag><Tag><Key>Owner</Key><Value>out-of-band-user</Value></Tag><Tag><Key>DriftedBy</Key><Value>manual-console</Value></Tag></TagSet></Tagging>'

  # 3. Delete S3 Public Access Block (+1 add on next plan)
  s3_request DELETE "${base}?publicAccessBlock"

  echo "Out-of-band drift induced on bucket '${bucket}' (expected plan: +1 ~2 -0)."
}

cmd_check() {
  local ws_name="${1:-}"
  if [[ -z "${ws_name}" ]]; then
    echo "Usage: $0 check <workspace-name>" >&2
    exit 1
  fi

  resolve_token
  local org_id ws_id resp job_id final_status
  org_id="$(resolve_org_id)"
  ws_id="$(resolve_workspace_id "${org_id}" "${ws_name}")"

  resp="$(api_request POST "/drift/v1/organization/${org_id}/workspace/${ws_id}/check" "" "application/json")"
  job_id="$(printf '%s' "${resp}" | jq -r '.jobId')"
  echo "Triggered drift check job #${job_id} on ${ws_name}..."
  final_status="$(poll_job "${org_id}" "${job_id}")"
  echo "Drift check job #${job_id} finished with status: ${final_status}"

  # Wait briefly for post-completion hooks and any triggered auto-remediation job
  sleep 2
  local latest_job_id
  latest_job_id="$(get_latest_workspace_job_id "${org_id}" "${ws_id}")"
  if [[ -n "${latest_job_id}" && "${latest_job_id}" != "${job_id}" ]]; then
    echo "Detected follow-up job #${latest_job_id} (auto-remediation) on ${ws_name}, waiting for completion..."
    local rem_status
    rem_status="$(poll_job "${org_id}" "${latest_job_id}")"
    echo "Follow-up job #${latest_job_id} finished with status: ${rem_status}"
  fi

  print_workspace_drift_summary "${org_id}" "${ws_name}"
}

cmd_status() {
  resolve_token
  local org_id
  org_id="$(resolve_org_id)"

  echo "=== Drift Workspaces (${ORGANIZATION_NAME} / ${org_id}) ==="
  for ws_name in "${DRIFT_WORKSPACES[@]}"; do
    print_workspace_drift_summary "${org_id}" "${ws_name}"
  done

  local gql_payload gql_resp
  gql_payload="$(jq -nc --arg orgId "${org_id}" '{
    query: "query ($orgId: String!, $filter: String) { organization(ids: [$orgId]) { edges { node { projectSummary(filter: $filter) { edges { node { name workspaceCount driftedCount attentionCount } } } } } } }",
    variables: { orgId: $orgId, filter: "name==drift-detection" }
  }')"
  if gql_resp="$(api_request POST "/graphql/api/v1" "${gql_payload}" "application/json" 2>/dev/null)"; then
    printf '%s' "${gql_resp}" | jq -r '
      .data.organization.edges[0].node.projectSummary.edges[0].node // empty |
      "Project summary: name=\(.name) workspaces=\(.workspaceCount) drifted=\(.driftedCount) attention=\(.attentionCount)"
    '
  fi
}

cmd_full() {
  echo "=== Step 1/6: Configuring drift settings ==="
  cmd_configure

  echo "=== Step 2/6: Running baseline applies ==="
  cmd_baseline

  echo "=== Step 3/6: Inducing drift on manual workspace (12-drift-manual-remediate) ==="
  cmd_induce_drift "terrakube-drift-manual-demo"
  cmd_check "12-drift-manual-remediate"

  echo "=== Step 4/6: Inducing drift on auto-remediate workspace (13-drift-auto-remediate) ==="
  cmd_induce_drift "terrakube-drift-auto-demo"
  cmd_check "13-drift-auto-remediate"

  echo "=== Step 5/6: Triggering ${AUTO_PAUSE_CHECKS} failing checks on 15-drift-auto-pause-error ==="
  for i in $(seq 1 "${AUTO_PAUSE_CHECKS}"); do
    echo "-- Failure check ${i}/${AUTO_PAUSE_CHECKS} --"
    cmd_check "15-drift-auto-pause-error"
  done

  echo "=== Step 6/6: Final Drift Status ==="
  cmd_status
}

cmd_help() {
  cat <<EOF
Terrakube Drift Detection E2E Helper (AWS Emulator)

Usage:
  $(basename "$0") <command> [args]

Commands:
  configure                 Configure drift settings on the 4 drift-detection workspaces
  baseline                  Run initial Plan & Apply on the 3 S3 drift workspaces
  induce-drift <bucket>     Mutate an S3 bucket directly in AWS Emulator (+1 ~2 -0 drift)
  check <workspace>         Trigger an on-demand drift check and poll until finished
  status                    Print drift status, counts, and drift-detection project summary
  full                      Run complete E2E validation (manual, auto-remediate, auto-pause)
  help                      Show this help message

Environment Variables:
  TERRAKUBE_API_URL         Terrakube API base URL (fallback: tfvars terrakube_endpoint or https://terrakube-api.localhost)
  TERRAKUBE_TOKEN           Terrakube PAT (fallback: tfvars terrakube_token)
  ORGANIZATION_NAME         Organization name (fallback: tfvars organization_name or simple-aws-emulator)
  AWS_EMULATOR_URL          AWS Emulator endpoint (fallback: tfvars aws_emulator_endpoint or https://aws-emulator.localhost)
  AWS_REGION                AWS region used for S3 routing header (default: us-east-1)
  INSECURE_TLS              Set 'true' to pass -k to curl (fallback: tfvars insecure_http_client or false)
  AUTO_PAUSE_CHECKS         Failure checks run by 'full' on 15-drift-auto-pause-error (default: 5)
EOF
}

main() {
  local cmd="${1:-help}"
  shift || true

  case "${cmd}" in
    configure)    cmd_configure "$@" ;;
    baseline)     cmd_baseline "$@" ;;
    induce-drift) cmd_induce_drift "$@" ;;
    check)        cmd_check "$@" ;;
    status)       cmd_status "$@" ;;
    full)         cmd_full "$@" ;;
    help|-h|--help) cmd_help ;;
    *)
      echo "Unknown command: ${cmd}" >&2
      cmd_help >&2
      exit 1
      ;;
  esac
}

main "$@"
