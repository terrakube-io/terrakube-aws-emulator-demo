#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="${SCRIPT_DIR}"
BOOTSTRAP_DIR="${REPO_ROOT}/terrakube-bootstrap"
TFVARS_FILE="${BOOTSTRAP_DIR}/terraform.tfvars"
TFSTATE_FILE="${BOOTSTRAP_DIR}/terraform.tfstate"

# ---------------------------------------------------------------------------
# Color & Logging Helpers
# ---------------------------------------------------------------------------
if [[ -t 1 ]]; then
  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_RED=$'\033[31m'
  C_GREEN=$'\033[32m'
  C_YELLOW=$'\033[33m'
  C_BLUE=$'\033[34m'
  C_CYAN=$'\033[36m'
else
  C_RESET="" C_BOLD="" C_DIM="" C_RED="" C_GREEN="" C_YELLOW="" C_BLUE="" C_CYAN=""
fi

log_info()  { printf '%s[INFO]%s  %s\n' "${C_BLUE}" "${C_RESET}" "$*"; }
log_ok()    { printf '%s[OK]%s    %s\n' "${C_GREEN}" "${C_RESET}" "$*"; }
log_warn()  { printf '%s[WARN]%s  %s\n' "${C_YELLOW}" "${C_RESET}" "$*"; }
log_err()   { printf '%s[ERR]%s   %s\n' "${C_RED}" "${C_RESET}" "$*" >&2; }
log_step()  { printf '\n%s%s==> %s%s\n' "${C_BOLD}" "${C_CYAN}" "$*" "${C_RESET}"; }

# ---------------------------------------------------------------------------
# Defaults & tfvars Fallback Resolution
# ---------------------------------------------------------------------------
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
TFVAR_DEMO_BRANCH="$(read_tfvar_string "demo_repository_branch")"

TERRAKUBE_API_URL="${TFVAR_TERRAKUBE_ENDPOINT:-https://terrakube-api.localhost}"
TERRAKUBE_REGISTRY_URL="${TERRAKUBE_REGISTRY_URL:-${TERRAKUBE_API_URL/terrakube-api./terrakube-registry.}}"
TERRAKUBE_UI_URL="${TERRAKUBE_UI_URL:-${TERRAKUBE_API_URL/terrakube-api./terrakube.}}"
ORGANIZATION_NAME="${ORGANIZATION_NAME:-${TFVAR_ORGANIZATION_NAME:-simple-aws-emulator}}"
AWS_EMULATOR_URL="${AWS_EMULATOR_URL:-${TFVAR_AWS_EMULATOR_ENDPOINT:-https://aws-emulator.localhost}}"
AWS_REGION="${AWS_REGION:-us-east-1}"
INSECURE_TLS="${INSECURE_TLS:-${TFVAR_INSECURE_TLS:-false}}"
POLL_INTERVAL_SECONDS="${POLL_INTERVAL_SECONDS:-3}"
POLL_TIMEOUT_SECONDS="${POLL_TIMEOUT_SECONDS:-240}"
AUTO_PAUSE_CHECKS="${AUTO_PAUSE_CHECKS:-5}"

PROFILE="default"
FLEET_PER_PROJECT=""
PARALLELISM=""
PARALLELISM_EXPLICIT="false"
DEMO_BRANCH="${DEMO_BRANCH:-${TFVAR_DEMO_BRANCH:-}}"
INFRACOST_KEY_OVERRIDE=""
CLI_TOKEN=""
SAVE_TOKEN="false"
WITH_DEMO="false"
WITH_DRIFT="false"
FORCE_RESET="false"
NON_INTERACTIVE="false"
RESET_DESTROY="false"

MODULES=(
  "network"
  "s3-bucket"
  "app-compute"
  "rds-database"
  "eks-cluster"
  "ec2-service"
)

DRIFT_WORKSPACES=(
  "12-drift-manual-remediate"
  "13-drift-auto-remediate"
  "14-drift-scheduled-custom"
  "15-drift-auto-pause-error"
)

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    log_err "Required command '$1' was not found in PATH."
    exit 1
  fi
}

CURL_FLAGS=(-sS)
init_curl_flags() {
  CURL_FLAGS=(-sS)
  if [[ "${INSECURE_TLS}" == "true" ]]; then
    CURL_FLAGS+=(-k)
  fi
}

# ---------------------------------------------------------------------------
# Argument Parsing (supports flags before or after subcommand)
# ---------------------------------------------------------------------------
POSITIONAL_ARGS=()
parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --profile)
        PROFILE="${2:-}"
        shift 2
        ;;
      --profile=*)
        PROFILE="${1#*=}"
        shift
        ;;
      --fleet)
        FLEET_PER_PROJECT="${2:-}"
        shift 2
        ;;
      --fleet=*)
        FLEET_PER_PROJECT="${1#*=}"
        shift
        ;;
      --parallelism)
        PARALLELISM="${2:-}"
        PARALLELISM_EXPLICIT="true"
        shift 2
        ;;
      --parallelism=*)
        PARALLELISM="${1#*=}"
        PARALLELISM_EXPLICIT="true"
        shift
        ;;
      --branch)
        DEMO_BRANCH="${2:-}"
        shift 2
        ;;
      --branch=*)
        DEMO_BRANCH="${1#*=}"
        shift
        ;;
      --api-url)
        TERRAKUBE_API_URL="${2:-}"
        TERRAKUBE_REGISTRY_URL="${TERRAKUBE_API_URL/terrakube-api./terrakube-registry.}"
        TERRAKUBE_UI_URL="${TERRAKUBE_API_URL/terrakube-api./terrakube.}"
        shift 2
        ;;
      --api-url=*)
        TERRAKUBE_API_URL="${1#*=}"
        TERRAKUBE_REGISTRY_URL="${TERRAKUBE_API_URL/terrakube-api./terrakube-registry.}"
        TERRAKUBE_UI_URL="${TERRAKUBE_API_URL/terrakube-api./terrakube.}"
        shift
        ;;
      --infracost-key)
        INFRACOST_KEY_OVERRIDE="${2:-}"
        shift 2
        ;;
      --infracost-key=*)
        INFRACOST_KEY_OVERRIDE="${1#*=}"
        shift
        ;;
      --token)
        CLI_TOKEN="${2:-}"
        shift 2
        ;;
      --token=*)
        CLI_TOKEN="${1#*=}"
        shift
        ;;
      --save-token)
        SAVE_TOKEN="true"
        shift
        ;;
      --with-demo)
        WITH_DEMO="true"
        shift
        ;;
      --with-drift)
        WITH_DRIFT="true"
        shift
        ;;
      --force-reset)
        FORCE_RESET="true"
        shift
        ;;
      --non-interactive|--yes|-y)
        NON_INTERACTIVE="true"
        shift
        ;;
      --destroy)
        RESET_DESTROY="true"
        shift
        ;;
      -h|--help)
        POSITIONAL_ARGS+=("help")
        shift
        ;;
      --)
        shift
        POSITIONAL_ARGS+=("$@")
        break
        ;;
      -*)
        log_err "Unknown option: $1"
        cmd_help >&2
        exit 1
        ;;
      *)
        POSITIONAL_ARGS+=("$1")
        shift
        ;;
    esac
  done
}

resolve_profile_settings() {
  local profile_fleet profile_par
  case "${PROFILE}" in
    minimal)
      profile_fleet=0
      profile_par=15
      ;;
    default)
      profile_fleet=7
      profile_par=20
      ;;
    1k)
      profile_fleet=165
      profile_par=30
      ;;
    2k)
      profile_fleet=332
      profile_par=30
      ;;
    *)
      log_err "Invalid --profile '${PROFILE}'. Valid options: minimal, default, 1k, 2k."
      exit 1
      ;;
  esac

  if [[ -z "${FLEET_PER_PROJECT}" ]]; then
    FLEET_PER_PROJECT="${profile_fleet}"
  fi
  if [[ -z "${PARALLELISM}" ]]; then
    PARALLELISM="${profile_par}"
  fi
}

# ---------------------------------------------------------------------------
# Health, Auth & tfvars Persistence
# ---------------------------------------------------------------------------
check_service_health() {
  local name="$1"
  local url="$2"
  local code
  code="$(curl "${CURL_FLAGS[@]}" -o /dev/null -w "%{http_code}" --max-time 5 "${url}" 2>/dev/null)" || code="000"
  code="${code:-000}"
  if [[ "${code}" -ge 200 && "${code}" -lt 400 ]]; then
    log_ok "${name} healthy (${url} -> HTTP ${code})"
    return 0
  else
    log_err "${name} unreachable (${url} -> HTTP ${code})"
    return 1
  fi
}

preflight_services() {
  log_step "Checking local Terrakube & AWS Emulator services"
  local ok=0
  check_service_health "Terrakube API" "${TERRAKUBE_API_URL%/}/actuator/health" || ok=1
  check_service_health "Terrakube Registry" "${TERRAKUBE_REGISTRY_URL%/}/actuator/health" || ok=1
  check_service_health "AWS Emulator" "${AWS_EMULATOR_URL%/}/__admin/health" || ok=1
  if [[ "${ok}" -ne 0 ]]; then
    log_err "One or more required services are down. Start the devcontainer stack and try again."
    if [[ "${TERRAKUBE_API_URL}" != "https://terrakube-api.localhost" ]]; then
      log_warn "TERRAKUBE_API_URL is currently '${TERRAKUBE_API_URL}'. For the local devcontainer, pass '--api-url https://terrakube-api.localhost' or unset TERRAKUBE_API_URL."
    fi
    exit 1
  fi
}

validate_token() {
  local candidate="$1"
  if [[ -z "${candidate}" ]]; then
    return 1
  fi
  local code
  code="$(curl "${CURL_FLAGS[@]}" -o /dev/null -w "%{http_code}" --max-time 10 \
    -H "Authorization: Bearer ${candidate}" \
    -H "Accept: application/vnd.api+json" \
    "${TERRAKUBE_API_URL%/}/api/v1/organization" 2>/dev/null || echo "000")"
  [[ "${code}" -ge 200 && "${code}" -lt 300 ]]
}

save_token_to_tfvars() {
  local new_token="$1"
  local tmp_file
  tmp_file="$(mktemp)"

  if [[ -f "${TFVARS_FILE}" ]]; then
    awk -v tok="${new_token}" '
      BEGIN { updated = 0 }
      /^[[:space:]]*terrakube_token[[:space:]]*=/ {
        print "terrakube_token = \"" tok "\""
        updated = 1
        next
      }
      { print }
      END {
        if (!updated) {
          print "terrakube_token = \"" tok "\""
        }
      }
    ' "${TFVARS_FILE}" > "${tmp_file}"
  else
    cat > "${tmp_file}" <<EOF
terrakube_endpoint = "${TERRAKUBE_API_URL}"
terrakube_token    = "${new_token}"
EOF
  fi

  mv "${tmp_file}" "${TFVARS_FILE}"
  chmod 600 "${TFVARS_FILE}" 2>/dev/null || true
  log_ok "Saved valid PAT to terrakube-bootstrap/terraform.tfvars"
}

resolve_and_verify_token() {
  local allow_prompt="${1:-true}"
  local source_label="environment"

  if [[ -n "${CLI_TOKEN}" ]]; then
    TERRAKUBE_TOKEN="${CLI_TOKEN}"
    source_label="--token"
  elif [[ -z "${TERRAKUBE_TOKEN:-}" && -f "${TFVARS_FILE}" ]]; then
    TERRAKUBE_TOKEN="$(read_tfvar_string "terrakube_token")"
    source_label="terraform.tfvars"
  fi

  if validate_token "${TERRAKUBE_TOKEN:-}"; then
    if [[ "${SAVE_TOKEN}" == "true" && "${source_label}" != "terraform.tfvars" ]]; then
      save_token_to_tfvars "${TERRAKUBE_TOKEN}"
    fi
    return 0
  fi

  if [[ -n "${TERRAKUBE_TOKEN:-}" ]]; then
    log_warn "Existing PAT (${source_label}) was rejected (HTTP 401 — likely H2 reset after devcontainer restart)."
  else
    log_warn "No Terrakube PAT found in TERRAKUBE_TOKEN or terrakube-bootstrap/terraform.tfvars."
  fi

  if [[ "${allow_prompt}" != "true" || "${NON_INTERACTIVE}" == "true" || ! -t 0 ]]; then
    log_err "Cannot prompt for PAT in non-interactive mode."
    log_err "Generate a PAT at ${TERRAKUBE_UI_URL} (User icon -> Tokens -> Create a Token) and pass --token <PAT> or set TERRAKUBE_TOKEN."
    exit 1
  fi

  printf '\nGenerate a Personal Access Token at %s%s%s (User icon -> Tokens -> Create a Token).\n' \
    "${C_BOLD}" "${TERRAKUBE_UI_URL%/}" "${C_RESET}"

  local input_token=""
  while true; do
    printf 'Paste Terrakube PAT (input hidden): '
    read -r -s input_token
    printf '\n'
    if [[ -z "${input_token}" ]]; then
      log_warn "Empty token entered. Try again or press Ctrl+C to abort."
      continue
    fi
    if validate_token "${input_token}"; then
      TERRAKUBE_TOKEN="${input_token}"
      save_token_to_tfvars "${TERRAKUBE_TOKEN}"
      return 0
    fi
    log_err "Token validation failed against ${TERRAKUBE_API_URL%/}/api/v1/organization. Please check the PAT and try again."
  done
}

# ---------------------------------------------------------------------------
# API Helpers
# ---------------------------------------------------------------------------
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
    log_err "HTTP ${http_code} ${method} ${url}"
    cat "${tmp_file}" >&2
    echo "" >&2
    rm -f "${tmp_file}"
    return 1
  fi

  cat "${tmp_file}"
  rm -f "${tmp_file}"
}

lookup_org_id() {
  local resp
  resp="$(api_request GET "/api/v1/organization")"
  printf '%s' "${resp}" | jq -r --arg name "${ORGANIZATION_NAME}" '.data[] | select(.attributes.name == $name) | .id' | head -n 1
}

resolve_org_id() {
  local org_id
  org_id="$(lookup_org_id)"
  if [[ -z "${org_id}" || "${org_id}" == "null" ]]; then
    log_err "Organization '${ORGANIZATION_NAME}' not found at ${TERRAKUBE_API_URL}. Run './demo.sh init' first."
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
    log_err "Workspace '${ws_name}' not found in organization '${ORGANIZATION_NAME}'."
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
    log_err "Template '${tpl_name}' not found in organization '${ORGANIZATION_NAME}'."
    exit 1
  fi
  printf '%s' "${tpl_id}"
}

poll_job() {
  local org_id="$1"
  local job_id="$2"
  local accept_waiting_approval="${3:-false}"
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
      waitingApproval)
        if [[ "${accept_waiting_approval}" == "true" ]]; then
          printf '%s' "${status}"
          return 0
        fi
        ;;
    esac
    sleep "${POLL_INTERVAL_SECONDS}"
  done

  log_err "Timed out waiting for job ${job_id} (last status: ${status:-unknown})."
  return 1
}

get_latest_workspace_job_id() {
  local org_id="$1"
  local ws_id="$2"
  local resp
  resp="$(api_request GET "/api/v1/organization/${org_id}/job?filter%5Bjob%5D=workspace.id==${ws_id}&sort=-id&page%5Blimit%5D=1")"
  printf '%s' "${resp}" | jq -r '.data[0].id // ""'
}

trigger_job() {
  local org_id="$1"
  local ws_id="$2"
  local tpl_id="$3"
  local comment="${4:-Triggered by demo.sh}"
  local payload resp
  payload="$(jq -nc --arg tpl "${tpl_id}" --arg ws "${ws_id}" --arg cmt "${comment}" '{
    data: {
      type: "job",
      attributes: {
        templateReference: $tpl,
        via: "API",
        comments: $cmt
      },
      relationships: {
        workspace: {
          data: { type: "workspace", id: $ws }
        }
      }
    }
  }')"
  resp="$(api_request POST "/api/v1/organization/${org_id}/job" "${payload}")"
  printf '%s' "${resp}" | jq -r '.data.id'
}

# ---------------------------------------------------------------------------
# Bootstrap & Self-Healing H2 State Reconciliation
# ---------------------------------------------------------------------------
read_state_org_id() {
  if [[ ! -f "${TFSTATE_FILE}" ]]; then
    return 0
  fi
  jq -r '
    .outputs.organization_id.value
    // ([.resources[]? | select(.type == "terrakube_organization" and .name == "demo") | .instances[0].attributes.id] | first)
    // ""
  ' "${TFSTATE_FILE}" 2>/dev/null || true
}

reconcile_bootstrap_state() {
  local live_org_id state_org_id
  live_org_id="$(lookup_org_id)"
  state_org_id="$(read_state_org_id)"

  if [[ -z "${live_org_id}" ]]; then
    if [[ -f "${TFSTATE_FILE}" || -f "${TFSTATE_FILE}.backup" ]]; then
      log_warn "Detected H2 reset: organization '${ORGANIZATION_NAME}' does not exist in Terrakube (stale state id: ${state_org_id:-unknown})."
      rm -f "${TFSTATE_FILE}" "${TFSTATE_FILE}.backup"
      log_ok "Removed stale local terraform.tfstate files."
    else
      log_info "Fresh bootstrap: organization '${ORGANIZATION_NAME}' will be created."
    fi
  elif [[ "${FORCE_RESET}" == "true" ]]; then
    local state_desc="${state_org_id:-missing/empty}"
    log_warn "Soft-deleting organization '${ORGANIZATION_NAME}' (${live_org_id}) and clearing local state '${state_desc}' (--force-reset)..."
    local suffix del_payload
    suffix="$(date +%s | tail -c 5)"
    del_payload="$(jq -nc --arg id "${live_org_id}" --arg name "${ORGANIZATION_NAME}_DEL_${suffix}" \
      '{data: {type: "organization", id: $id, attributes: {disabled: true, name: $name, description: "Deleted by demo.sh --force-reset"}}}')"
    api_request PATCH "/api/v1/organization/${live_org_id}" "${del_payload}" >/dev/null
    rm -f "${TFSTATE_FILE}" "${TFSTATE_FILE}.backup"
    log_ok "Soft-deleted organization '${ORGANIZATION_NAME}' and cleared local state."
  elif [[ "${state_org_id}" == "${live_org_id}" ]]; then
    log_ok "Local terraform.tfstate matches live organization '${ORGANIZATION_NAME}' (${live_org_id})."
  else
    local state_desc="${state_org_id:-missing/empty}"
    log_err "Organization '${ORGANIZATION_NAME}' (${live_org_id}) exists in Terrakube, but local terraform.tfstate is '${state_desc}'."
    log_err "Re-run with '--force-reset' (e.g. './demo.sh init --force-reset') to delete the orphaned org and re-provision cleanly."
    exit 1
  fi
}

run_terraform_bootstrap() {
  require_cmd terraform
  resolve_profile_settings

  local tf_ver
  tf_ver="$(terraform version 2>/dev/null | head -n 1 || true)"
  if [[ "${PARALLELISM_EXPLICIT}" != "true" && "${PARALLELISM}" -gt 1 && "${tf_ver}" =~ Terraform[[:space:]]v1\.16\. ]]; then
    log_warn "Detected ${tf_ver} (known ObjectStatus(0) panic with parallel local-state writes); capping -parallelism=1 (pass --parallelism N to override)."
    PARALLELISM=1
  fi

  log_step "Bootstrapping '${ORGANIZATION_NAME}' (profile=${PROFILE}, fleet/project=${FLEET_PER_PROJECT}, parallelism=${PARALLELISM})"
  reconcile_bootstrap_state

  local tf_args=(
    "-auto-approve"
    "-input=false"
    "-parallelism=${PARALLELISM}"
    "-var=organization_name=${ORGANIZATION_NAME}"
    "-var=terrakube_endpoint=${TERRAKUBE_API_URL}"
    "-var=aws_emulator_endpoint=${AWS_EMULATOR_URL}"
    "-var=insecure_http_client=${INSECURE_TLS}"
    "-var=fleet_workspaces_per_project=${FLEET_PER_PROJECT}"
  )
  if [[ -n "${DEMO_BRANCH}" ]]; then
    tf_args+=("-var=demo_repository_branch=${DEMO_BRANCH}")
  fi

  (
    cd "${BOOTSTRAP_DIR}"
    export TF_VAR_terrakube_token="${TERRAKUBE_TOKEN}"
    if [[ -n "${INFRACOST_KEY_OVERRIDE}" ]]; then
      export TF_VAR_infracost_api_key="${INFRACOST_KEY_OVERRIDE}"
    fi
    if [[ ! -d ".terraform" ]]; then
      log_info "Initializing Terraform providers in terrakube-bootstrap/..."
      terraform init -input=false
    fi
    terraform apply "${tf_args[@]}"
  )

  log_ok "Terraform bootstrap completed."
}

wait_for_registry_modules() {
  log_step "Verifying Terrakube Registry module indexing (6 modules)"
  local deadline=$(( $(date +%s) + 45 ))

  for mod in "${MODULES[@]}"; do
    local url="${TERRAKUBE_REGISTRY_URL%/}/terraform/modules/v1/${ORGANIZATION_NAME}/${mod}/aws/versions"
    local indexed="false"
    while (( $(date +%s) <= deadline )); do
      local resp versions
      resp="$(curl "${CURL_FLAGS[@]}" -H "Authorization: Bearer ${TERRAKUBE_TOKEN}" "${url}" 2>/dev/null || echo "{}")"
      versions="$(printf '%s' "${resp}" | jq -r '[.modules[]?.versions[]?.version] | join(",")' 2>/dev/null || true)"
      if [[ -n "${versions}" ]]; then
        log_ok "Registry module ${ORGANIZATION_NAME}/${mod}/aws -> [${versions}]"
        indexed="true"
        break
      fi
      sleep 2
    done
    if [[ "${indexed}" != "true" ]]; then
      log_warn "Registry module ${ORGANIZATION_NAME}/${mod}/aws did not report versions within timeout (poller may still be running)."
    fi
  done
}

# ---------------------------------------------------------------------------
# Drift Commands (integrated from scripts/drift-e2e.sh)
# ---------------------------------------------------------------------------
patch_workspace_drift() {
  local org_id="$1"
  local ws_name="$2"
  local attributes_json="$3"
  local ws_id payload

  ws_id="$(resolve_workspace_id "${org_id}" "${ws_name}")"
  payload="$(jq -nc --arg id "${ws_id}" --argjson attrs "${attributes_json}" \
    '{data: {type: "workspace", id: $id, attributes: $attrs}}')"

  api_request PATCH "/api/v1/organization/${org_id}/workspace/${ws_id}" "${payload}" >/dev/null
  log_ok "Drift configured on ${ws_name} (${ws_id})"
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

drift_configure() {
  local org_id="$1"
  local strict="${2:-true}"
  local probe_ws_id probe_resp

  probe_ws_id="$(resolve_workspace_id "${org_id}" "12-drift-manual-remediate")"
  probe_resp="$(api_request GET "/api/v1/organization/${org_id}/workspace/${probe_ws_id}")"
  if ! printf '%s' "${probe_resp}" | jq -e '.data.attributes | has("driftDetectionEnabled")' >/dev/null 2>&1; then
    if [[ "${strict}" == "false" ]]; then
      log_warn "Terrakube API does not expose driftDetectionEnabled on workspace; skipping drift detection configuration."
      return 0
    fi
    log_err "Terrakube API does not expose driftDetectionEnabled on workspace; drift commands require a Terrakube API build with drift detection enabled."
    return 1
  fi

  log_step "Configuring drift detection settings on 4 drift-detection workspaces"

  patch_workspace_drift "${org_id}" "12-drift-manual-remediate" \
    '{"driftDetectionEnabled":true,"driftScheduleMode":"NIGHTLY_BATCH","driftAutoRemediate":false}'

  patch_workspace_drift "${org_id}" "13-drift-auto-remediate" \
    '{"driftDetectionEnabled":true,"driftScheduleMode":"NIGHTLY_BATCH","driftAutoRemediate":true}'

  patch_workspace_drift "${org_id}" "14-drift-scheduled-custom" \
    '{"driftDetectionEnabled":true,"driftScheduleMode":"CUSTOM","driftCron":"0 */5 * * * ?","driftTimezone":"UTC","driftAutoRemediate":false}'

  patch_workspace_drift "${org_id}" "15-drift-auto-pause-error" \
    '{"driftDetectionEnabled":true,"driftScheduleMode":"NIGHTLY_BATCH","driftAutoRemediate":false}'
}

drift_baseline() {
  local org_id="$1"
  local tpl_id
  tpl_id="$(resolve_template_id "${org_id}" "Plan and Apply")"

  local baseline_workspaces=(
    "12-drift-manual-remediate"
    "13-drift-auto-remediate"
    "14-drift-scheduled-custom"
  )

  for ws_name in "${baseline_workspaces[@]}"; do
    local ws_id job_id final_status
    ws_id="$(resolve_workspace_id "${org_id}" "${ws_name}")"
    job_id="$(trigger_job "${org_id}" "${ws_id}" "${tpl_id}" "Baseline drift apply")"
    log_info "Triggered baseline Plan & Apply job #${job_id} on ${ws_name}..."
    final_status="$(poll_job "${org_id}" "${job_id}")"
    echo "Baseline job #${job_id} (${ws_name}) finished with status: ${final_status}"
    if [[ "${final_status}" != "completed" ]]; then
      log_err "Baseline job #${job_id} on ${ws_name} failed (${final_status})."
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
    log_err "HTTP ${http_code} ${method} ${url}"
    cat "${tmp_file}" >&2
    echo "" >&2
    rm -f "${tmp_file}"
    return 1
  fi

  rm -f "${tmp_file}"
}

drift_induce() {
  local bucket="${1:-}"
  if [[ -z "${bucket}" ]]; then
    log_err "Usage: $(basename "$0") drift induce-drift <bucket-name>"
    exit 1
  fi

  local base="${AWS_EMULATOR_URL%/}/${bucket}"
  log_info "Mutating bucket '${bucket}' out-of-band on ${AWS_EMULATOR_URL}..."

  s3_request PUT "${base}?versioning" \
    '<VersioningConfiguration xmlns="http://s3.amazonaws.com/doc/2006-03-01/"><Status>Suspended</Status></VersioningConfiguration>'

  s3_request PUT "${base}?tagging" \
    '<Tagging xmlns="http://s3.amazonaws.com/doc/2006-03-01/"><TagSet><Tag><Key>Environment</Key><Value>dev</Value></Tag><Tag><Key>Owner</Key><Value>out-of-band-user</Value></Tag><Tag><Key>DriftedBy</Key><Value>manual-console</Value></Tag></TagSet></Tagging>'

  s3_request DELETE "${base}?publicAccessBlock"

  log_ok "Out-of-band drift induced on bucket '${bucket}' (expected plan: +1 ~2 -0)."
}

drift_check_ws() {
  local org_id="$1"
  local ws_name="${2:-}"
  if [[ -z "${ws_name}" ]]; then
    log_err "Usage: $(basename "$0") drift check <workspace-name>"
    exit 1
  fi

  local ws_id resp job_id final_status
  ws_id="$(resolve_workspace_id "${org_id}" "${ws_name}")"

  resp="$(api_request POST "/drift/v1/organization/${org_id}/workspace/${ws_id}/check" "" "application/json")"
  job_id="$(printf '%s' "${resp}" | jq -r '.jobId')"
  log_info "Triggered drift check job #${job_id} on ${ws_name}..."
  final_status="$(poll_job "${org_id}" "${job_id}")"
  echo "Drift check job #${job_id} finished with status: ${final_status}"

  sleep 2
  local latest_job_id
  latest_job_id="$(get_latest_workspace_job_id "${org_id}" "${ws_id}")"
  if [[ -n "${latest_job_id}" && "${latest_job_id}" != "${job_id}" ]]; then
    log_info "Detected follow-up job #${latest_job_id} (auto-remediation) on ${ws_name}, waiting..."
    local rem_status
    rem_status="$(poll_job "${org_id}" "${latest_job_id}")"
    echo "Follow-up job #${latest_job_id} finished with status: ${rem_status}"
  fi

  print_workspace_drift_summary "${org_id}" "${ws_name}"
}

drift_status() {
  local org_id="$1"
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

drift_full() {
  local org_id="$1"
  log_step "Drift E2E 1/6: Configuring drift settings"
  drift_configure "${org_id}"

  log_step "Drift E2E 2/6: Running baseline applies"
  drift_baseline "${org_id}"

  log_step "Drift E2E 3/6: Inducing drift on manual workspace (12-drift-manual-remediate)"
  drift_induce "terrakube-drift-manual-demo"
  drift_check_ws "${org_id}" "12-drift-manual-remediate"

  log_step "Drift E2E 4/6: Inducing drift on auto-remediate workspace (13-drift-auto-remediate)"
  drift_induce "terrakube-drift-auto-demo"
  drift_check_ws "${org_id}" "13-drift-auto-remediate"

  log_step "Drift E2E 5/6: Triggering ${AUTO_PAUSE_CHECKS} failing checks on 15-drift-auto-pause-error"
  for i in $(seq 1 "${AUTO_PAUSE_CHECKS}"); do
    echo "-- Failure check ${i}/${AUTO_PAUSE_CHECKS} --"
    drift_check_ws "${org_id}" "15-drift-auto-pause-error"
  done

  log_step "Drift E2E 6/6: Final Drift Status"
  drift_status "${org_id}"
}

cmd_drift() {
  local subcmd="${1:-help}"
  shift || true

  case "${subcmd}" in
    configure)
      resolve_and_verify_token
      drift_configure "$(resolve_org_id)"
      ;;
    baseline)
      resolve_and_verify_token
      drift_baseline "$(resolve_org_id)"
      ;;
    induce-drift)
      drift_induce "$@"
      ;;
    check)
      resolve_and_verify_token
      drift_check_ws "$(resolve_org_id)" "$@"
      ;;
    status)
      resolve_and_verify_token
      drift_status "$(resolve_org_id)"
      ;;
    full)
      resolve_and_verify_token
      drift_full "$(resolve_org_id)"
      ;;
    help|-h|--help)
      cat <<EOF
Drift Detection Subcommands:
  $(basename "$0") drift configure                 Configure drift settings on the 4 drift-detection workspaces
  $(basename "$0") drift baseline                  Run initial Plan & Apply on the 3 S3 drift workspaces
  $(basename "$0") drift induce-drift <bucket>     Mutate an S3 bucket in AWS Emulator (+1 ~2 -0 drift)
  $(basename "$0") drift check <workspace>         Trigger an on-demand drift check and poll until finished
  $(basename "$0") drift status                    Print drift status, counts, and drift-detection project summary
  $(basename "$0") drift full                      Run complete drift E2E lifecycle (manual, auto-remediate, auto-pause)
EOF
      ;;
    *)
      log_err "Unknown drift subcommand: ${subcmd}"
      exit 1
      ;;
  esac
}

# ---------------------------------------------------------------------------
# Hero Demo Runner (Run Triggers, RDS, FinOps, Approval Gate, Chaos Failures)
# ---------------------------------------------------------------------------
run_hero_demo() {
  local org_id="$1"
  local tpl_id
  tpl_id="$(resolve_template_id "${org_id}" "Plan and Apply")"

  log_step "Running hero workspaces (leaving resources & EKS approval gate intact in UI)"

  # 1. Foundation network + Run Triggers -> 03-app-workload, 06-app-ec2-service, 05-eks-core-cluster
  local ws_net ws_03 ws_06 ws_05
  ws_net="$(resolve_workspace_id "${org_id}" "01-platform-network")"
  ws_03="$(resolve_workspace_id "${org_id}" "03-app-workload")"
  ws_06="$(resolve_workspace_id "${org_id}" "06-app-ec2-service")"
  ws_05="$(resolve_workspace_id "${org_id}" "05-eks-core-cluster")"

  local prev_03 prev_06 prev_05
  prev_03="$(get_latest_workspace_job_id "${org_id}" "${ws_03}")"
  prev_06="$(get_latest_workspace_job_id "${org_id}" "${ws_06}")"
  prev_05="$(get_latest_workspace_job_id "${org_id}" "${ws_05}")"

  local j_net st_net
  j_net="$(trigger_job "${org_id}" "${ws_net}" "${tpl_id}" "demo.sh: foundation network + Run Triggers")"
  log_info "Triggered 01-platform-network (job #${j_net})..."
  st_net="$(poll_job "${org_id}" "${j_net}")"
  log_ok "01-platform-network (job #${j_net}) -> ${st_net}"

  # Wait up to 30s for Run Triggers to enqueue downstream jobs
  local j_03="" j_06="" j_05=""
  for _ in $(seq 1 15); do
    [[ -z "${j_03}" ]] && { local c; c="$(get_latest_workspace_job_id "${org_id}" "${ws_03}")"; [[ "${c}" != "${prev_03}" ]] && j_03="${c}"; }
    [[ -z "${j_06}" ]] && { local c; c="$(get_latest_workspace_job_id "${org_id}" "${ws_06}")"; [[ "${c}" != "${prev_06}" ]] && j_06="${c}"; }
    [[ -z "${j_05}" ]] && { local c; c="$(get_latest_workspace_job_id "${org_id}" "${ws_05}")"; [[ "${c}" != "${prev_05}" ]] && j_05="${c}"; }
    if [[ -n "${j_03}" && -n "${j_06}" && -n "${j_05}" ]]; then
      break
    fi
    sleep 2
  done

  if [[ -n "${j_03}" ]]; then
    log_ok "Run Trigger -> 03-app-workload (job #${j_03}): $(poll_job "${org_id}" "${j_03}")"
  else
    log_warn "Run Trigger did not queue 03-app-workload within 30s."
  fi

  if [[ -n "${j_06}" ]]; then
    log_ok "Run Trigger -> 06-app-ec2-service (job #${j_06}): $(poll_job "${org_id}" "${j_06}")"
  else
    log_warn "Run Trigger did not queue 06-app-ec2-service within 30s."
  fi

  if [[ -n "${j_05}" ]]; then
    log_ok "Run Trigger -> 05-eks-core-cluster (job #${j_05}): $(poll_job "${org_id}" "${j_05}" "true") (awaiting SECOPS_APPROVERS)"
  else
    log_warn "Run Trigger did not queue 05-eks-core-cluster within 30s."
  fi

  # 2. Storage, RDS, FinOps, and Chaos workspaces
  local ws_list=(
    "02-platform-storage"
    "04-platform-rds"
    "07-finops-cost-demo"
    "08-chaos-plan-fail"
    "09-chaos-apply-fail"
    "10-chaos-opa-hard-fail"
  )
  for ws_name in "${ws_list[@]}"; do
    local ws_id jid st
    ws_id="$(resolve_workspace_id "${org_id}" "${ws_name}")"
    jid="$(trigger_job "${org_id}" "${ws_id}" "${tpl_id}" "demo.sh: ${ws_name}")"
    log_info "Triggered ${ws_name} (job #${jid})..."
    st="$(poll_job "${org_id}" "${jid}")"
    echo "  ${ws_name} (job #${jid}) -> ${st}"
  done
}

# ---------------------------------------------------------------------------
# Summary, Status & Reset Commands
# ---------------------------------------------------------------------------
print_summary_banner() {
  local org_id="$1"
  cat <<EOF

${C_BOLD}=== Terrakube Demo Ready ===${C_RESET}
  Organization : ${ORGANIZATION_NAME} (${org_id})
  Workspaces   : ${TERRAKUBE_UI_URL%/}/organizations/${org_id}/workspaces
  Registry     : ${TERRAKUBE_UI_URL%/}/organizations/${org_id}/registry
  AWS Emulator : ${AWS_EMULATOR_URL%/}/__admin/health

${C_BOLD}Demo LDAP Users (UI login at ${TERRAKUBE_UI_URL%/}):${C_RESET}
  admin@example.com    / admin     (TERRAKUBE_ADMIN — full org admin)
  platform@example.com / platform  (PLATFORM_ENGINEERS — foundation, data, eks, drift-detection)
  aws@example.com      / azure     (AWS_DEVELOPERS — app-services, sandbox-chaos, drift-detection)
  finops@example.com   / finops    (FINOPS_TEAM — finops-workloads write, app-services plan)
  secops@example.com   / secops    (SECOPS_APPROVERS — approval gates & soft_mandatory OPA overrides)
  viewer@example.com   / viewer    (AUDIT_VIEWERS — read-only foundation, data, drift-detection)

${C_BOLD}Next Steps:${C_RESET}
  ./demo.sh demo                 Run hero workspaces (Run Triggers, RDS, FinOps, Approval Gate, Chaos)
  ./demo.sh drift full           Run end-to-end drift detection scenarios
  ./demo.sh status               Inspect live health, modules, and drift status
EOF
}

cmd_init() {
  preflight_services
  resolve_and_verify_token "true"
  run_terraform_bootstrap
  wait_for_registry_modules

  local org_id
  org_id="$(resolve_org_id)"
  drift_configure "${org_id}" "false"

  if [[ "${WITH_DEMO}" == "true" ]]; then
    run_hero_demo "${org_id}"
  fi
  if [[ "${WITH_DRIFT}" == "true" ]]; then
    drift_full "${org_id}"
  fi

  print_summary_banner "${org_id}"
}

cmd_bootstrap() {
  preflight_services
  resolve_and_verify_token "true"
  run_terraform_bootstrap
  wait_for_registry_modules
  print_summary_banner "$(resolve_org_id)"
}

cmd_demo() {
  preflight_services
  resolve_and_verify_token "true"
  local org_id
  org_id="$(resolve_org_id)"
  run_hero_demo "${org_id}"
  print_summary_banner "${org_id}"
}

cmd_status() {
  preflight_services
  resolve_and_verify_token "false"

  local org_id
  org_id="$(lookup_org_id)"
  if [[ -z "${org_id}" || "${org_id}" == "null" ]]; then
    log_warn "Organization '${ORGANIZATION_NAME}' is not provisioned yet. Run './demo.sh init' to create it."
    exit 0
  fi

  local ws_resp ws_total proj_resp proj_total
  ws_resp="$(api_request GET "/api/v1/organization/${org_id}/workspace?page%5Blimit%5D=1")"
  ws_total="$(printf '%s' "${ws_resp}" | jq -r '.meta.page.totalRecords // (.data | length)')"
  proj_resp="$(api_request GET "/api/v1/organization/${org_id}/project?page%5Blimit%5D=100")"
  proj_total="$(printf '%s' "${proj_resp}" | jq -r '.data | length')"

  log_step "Organization Summary"
  echo "Organization: ${ORGANIZATION_NAME} (${org_id})"
  echo "Projects: ${proj_total} | Workspaces: ${ws_total}"

  log_step "Registry Modules"
  for mod in "${MODULES[@]}"; do
    local url="${TERRAKUBE_REGISTRY_URL%/}/terraform/modules/v1/${ORGANIZATION_NAME}/${mod}/aws/versions"
    local resp vers
    resp="$(curl "${CURL_FLAGS[@]}" -H "Authorization: Bearer ${TERRAKUBE_TOKEN}" "${url}" 2>/dev/null || echo "{}")"
    vers="$(printf '%s' "${resp}" | jq -r '[.modules[]?.versions[]?.version] | join(",")' 2>/dev/null || true)"
    echo "  ${ORGANIZATION_NAME}/${mod}/aws -> [${vers:-not indexed}]"
  done

  echo ""
  drift_status "${org_id}"
  print_summary_banner "${org_id}"
}

cmd_reset() {
  if [[ "${RESET_DESTROY}" == "true" ]]; then
    require_cmd terraform
    resolve_and_verify_token "true"
    if [[ -f "${TFSTATE_FILE}" ]]; then
      log_step "Destroying Terrakube bootstrap resources before clearing local state"
      (
        cd "${BOOTSTRAP_DIR}"
        export TF_VAR_terrakube_token="${TERRAKUBE_TOKEN}"
        terraform destroy -auto-approve -input=false || log_warn "terraform destroy failed; removing local state anyway."
      )
    fi
  fi

  rm -f "${TFSTATE_FILE}" "${TFSTATE_FILE}.backup"
  log_ok "Cleared terrakube-bootstrap/terraform.tfstate*."
}

cmd_help() {
  cat <<EOF
Terrakube + AWS Emulator Demo CLI

Usage:
  $(basename "$0") <command> [options]

Commands:
  init                      Self-healing setup (preflight -> PAT check/prompt -> auto-clean stale H2 state -> terraform apply -> wait for 6 Registry modules -> configure drift)
  bootstrap                 Self-healing terraform apply + Registry indexing wait (skips drift configuration)
  demo                      Run hero workspaces (Run Triggers, RDS, FinOps, SecOps approval gate, chaos failures)
  drift <subcommand>        Run drift E2E commands (configure | baseline | induce-drift | check | status | full | help)
  status                    Show service health, org/workspace counts, Registry modules, drift summary, and logins
  reset                     Remove local terrakube-bootstrap/terraform.tfstate* (add --destroy to run terraform destroy first)
  help                      Show this help message

Options:
  --profile <name>          Workspace scale preset: minimal (15), default (57), 1k (~1,005), 2k (~2,007) [default: default]
  --fleet <N>               Override fleet_workspaces_per_project directly
  --parallelism <N>         Override Terraform parallelism (default: 20, or 30 for 1k/2k)
  --branch <name>           Set demo_repository_branch (default: main or tfvars value)
  --api-url <url>           Override Terrakube API URL (e.g., https://terrakube-api.localhost)
  --infracost-key <key>     Set infracost_api_key for col-finops-workloads
  --token <pat>             Provide Terrakube PAT non-interactively
  --save-token              Save --token or TERRAKUBE_TOKEN into terrakube-bootstrap/terraform.tfvars
  --with-demo               After 'init', also execute hero workspace runs
  --with-drift              After 'init', also execute full drift E2E scenarios
  --force-reset             Drop mismatched local terraform.tfstate if org ID differs
  --non-interactive, --yes  Never prompt on stdin (fail fast if PAT is missing or 401)
  --destroy                 With 'reset', run 'terraform destroy' before deleting state

Examples:
  ./demo.sh init
  ./demo.sh init --profile minimal --with-demo --with-drift
  ./demo.sh init --profile 1k --infracost-key ico-...
  ./demo.sh drift full
  ./demo.sh status
EOF
}

# ---------------------------------------------------------------------------
# Entrypoint
# ---------------------------------------------------------------------------
main() {
  require_cmd curl
  require_cmd jq
  init_curl_flags

  parse_args "$@"
  if [[ ${#POSITIONAL_ARGS[@]} -gt 0 ]]; then
    set -- "${POSITIONAL_ARGS[@]}"
  else
    set --
  fi

  local cmd="${1:-help}"
  shift || true

  case "${cmd}" in
    init)           cmd_init "$@" ;;
    bootstrap)      cmd_bootstrap "$@" ;;
    demo)           cmd_demo "$@" ;;
    drift)          cmd_drift "$@" ;;
    status)         cmd_status "$@" ;;
    reset)          cmd_reset "$@" ;;
    help|-h|--help) cmd_help ;;
    *)
      log_err "Unknown command: ${cmd}"
      cmd_help >&2
      exit 1
      ;;
  esac
}

main "$@"
