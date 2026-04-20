#!/usr/bin/env bash
# Lab 1b verification script
# Writes a machine-readable report to artifacts/verify_lab1b/verify_lab1b_operations.json

set -euo pipefail

need() { command -v "$1" >/dev/null 2>&1 || { echo "ERROR: missing dependency: $1" >&2; exit 2; }; }
need aws
need jq
need curl

export MSYS_NO_PATHCONV=1

AWS_REGION="${AWS_REGION:-ap-northeast-1}"
OUTDIR="${OUTDIR:-artifacts/verify_lab1b}"
REPORT_FILE="${OUTDIR}/verify_lab1b_operations.json"
RAW_DIR="${OUTDIR}/raw"
REQUIRE_INCIDENT_EVIDENCE="${REQUIRE_INCIDENT_EVIDENCE:-false}"

mkdir -p "$RAW_DIR"

timestamp_utc() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }

run_cmd() {
  local name="$1"; shift
  local stdout_file="${RAW_DIR}/${name}.stdout.txt"
  local stderr_file="${RAW_DIR}/${name}.stderr.txt"
  local meta_file="${RAW_DIR}/${name}.meta.json"

  set +e
  "$@" >"$stdout_file" 2>"$stderr_file"
  local rc=$?
  set -e

  jq -n \
    --arg name "$name" \
    --arg ts "$(timestamp_utc)" \
    --arg region "$AWS_REGION" \
    --arg cmd "$*" \
    --argjson exit_code "$rc" \
    '{name:$name,timestamp_utc:$ts,region:$region,command:$cmd,exit_code:$exit_code}' > "$meta_file"

  return "$rc"
}

get_tf_output() {
  local key="$1"
  terraform output -json 2>/dev/null | jq -r --arg k "$key" '.[$k].value // empty' || true
}

INSTANCE_ID="${INSTANCE_ID:-$(get_tf_output ec2_instance_id)}"
SECRET_ID="${SECRET_ID:-$(get_tf_output db_secret_name)}"
PARAM_DB_ENDPOINT="${PARAM_DB_ENDPOINT:-/lab/db/endpoint}"
PARAM_DB_PORT="${PARAM_DB_PORT:-/lab/db/port}"
PARAM_DB_NAME="${PARAM_DB_NAME:-/lab/db/name}"
APP_LOG_GROUP="${APP_LOG_GROUP:-/aws/ec2/arcanum-rds-app}"
ALARM_PREFIX="${ALARM_PREFIX:-arcanum-db-connection}"
APP_URL="${APP_URL:-$(get_tf_output arcanum_app_url_https)}"
APEX_URL="${APEX_URL:-$(get_tf_output arcanum_apex_url_https)}"

if [[ -z "$APP_URL" ]]; then
  APP_URL="https://app.arcanum-base.click"
fi
if [[ -z "$APEX_URL" ]]; then
  APEX_URL="https://arcanum-base.click"
fi
if [[ -z "$SECRET_ID" ]]; then
  SECRET_ID="lab/rds/mysql"
fi

# 1) Parameter Store values
run_cmd "ssm_get_parameters" \
  aws ssm get-parameters \
    --names "$PARAM_DB_ENDPOINT" "$PARAM_DB_PORT" "$PARAM_DB_NAME" \
    --with-decryption \
    --region "$AWS_REGION" \
    --output json || true

# 2) Secrets Manager value
run_cmd "secrets_get_secret_value" \
  aws secretsmanager get-secret-value \
    --secret-id "$SECRET_ID" \
    --region "$AWS_REGION" \
    --output json || true

# 3) EC2 reads both systems using SSM Run Command (if instance id is known)
ssm_read_check_status="SKIPPED"
ssm_run_command_id=""
if [[ -n "${INSTANCE_ID:-}" ]]; then
  c1="aws ssm get-parameter --name $PARAM_DB_ENDPOINT --region $AWS_REGION --query Parameter.Value --output text >/dev/null"
  c2="aws secretsmanager get-secret-value --secret-id $SECRET_ID --region $AWS_REGION --query SecretString --output text >/dev/null"
  params_json="$(jq -nc --arg c1 "$c1" --arg c2 "$c2" '{commands:[$c1,$c2]}')"

  set +e
  ssm_run_command_id="$(aws ssm send-command \
    --document-name "AWS-RunShellScript" \
    --instance-ids "$INSTANCE_ID" \
    --parameters "$params_json" \
    --region "$AWS_REGION" \
    --query 'Command.CommandId' \
    --output text 2>"${RAW_DIR}/ssm_send_command.stderr.txt")"
  send_rc=$?
  set -e

  printf "%s\n" "$ssm_run_command_id" > "${RAW_DIR}/ssm_send_command.stdout.txt"
  jq -n --arg command_id "$ssm_run_command_id" --argjson exit_code "$send_rc" '{command_id:$command_id,exit_code:$exit_code}' > "${RAW_DIR}/ssm_send_command.meta.json"

  if [[ $send_rc -eq 0 && -n "$ssm_run_command_id" && "$ssm_run_command_id" != "None" ]]; then
    set +e
    aws ssm wait command-executed --command-id "$ssm_run_command_id" --instance-id "$INSTANCE_ID" --region "$AWS_REGION" \
      >"${RAW_DIR}/ssm_wait.stdout.txt" 2>"${RAW_DIR}/ssm_wait.stderr.txt"
    wait_rc=$?
    set -e
    jq -n --argjson exit_code "$wait_rc" '{exit_code:$exit_code}' > "${RAW_DIR}/ssm_wait.meta.json"

    run_cmd "ssm_get_command_invocation" \
      aws ssm get-command-invocation \
        --command-id "$ssm_run_command_id" \
        --instance-id "$INSTANCE_ID" \
        --region "$AWS_REGION" \
        --output json || true

    inv_status="$(jq -r '.Status // empty' "${RAW_DIR}/ssm_get_command_invocation.stdout.txt" 2>/dev/null || true)"
    if [[ "$inv_status" == "Success" ]]; then
      ssm_read_check_status="PASS"
    else
      ssm_read_check_status="FAIL"
    fi
  else
    ssm_read_check_status="FAIL"
  fi
fi

# 4) CloudWatch log group exists
run_cmd "logs_describe_groups" \
  aws logs describe-log-groups \
    --log-group-name-prefix "$APP_LOG_GROUP" \
    --region "$AWS_REGION" \
    --output json || true

# 5) DB failure logs appear
run_cmd "logs_filter_error" \
  aws logs filter-log-events \
    --log-group-name "$APP_LOG_GROUP" \
    --filter-pattern "ERROR" \
    --max-items 50 \
    --region "$AWS_REGION" \
    --output json || true

# 6) CloudWatch alarm exists
run_cmd "cw_describe_alarms" \
  aws cloudwatch describe-alarms \
    --alarm-name-prefix "$ALARM_PREFIX" \
    --region "$AWS_REGION" \
    --output json || true

# 7) Recovery endpoint checks
run_cmd "curl_app_list" curl -sS -I "${APP_URL}/list" || true
run_cmd "curl_apex" curl -sS -I "${APEX_URL}/" || true

# Parse checks
ssm_params_ok=false
if [[ -f "${RAW_DIR}/ssm_get_parameters.stdout.txt" ]]; then
  if jq -e '.Parameters | length == 3' "${RAW_DIR}/ssm_get_parameters.stdout.txt" >/dev/null 2>&1; then
    ssm_params_ok=true
  fi
fi

secret_shape_ok=false
secret_keys_json='[]'
if [[ -f "${RAW_DIR}/secrets_get_secret_value.stdout.txt" ]]; then
  secret_string="$(jq -r '.SecretString // empty' "${RAW_DIR}/secrets_get_secret_value.stdout.txt" 2>/dev/null || true)"
  if [[ -n "$secret_string" ]]; then
    secret_keys_json="$(printf "%s" "$secret_string" | jq -c 'keys' 2>/dev/null || echo '[]')"
    if printf "%s" "$secret_string" | jq -e '.username and .password and .host and .port' >/dev/null 2>&1; then
      secret_shape_ok=true
    fi
  fi
fi

log_group_exists=false
if jq -e --arg lg "$APP_LOG_GROUP" '.logGroups[].logGroupName | select(.==$lg)' "${RAW_DIR}/logs_describe_groups.stdout.txt" >/dev/null 2>&1; then
  log_group_exists=true
fi

error_event_count=0
if [[ -f "${RAW_DIR}/logs_filter_error.stdout.txt" ]]; then
  error_event_count="$(jq -r '.events | length // 0' "${RAW_DIR}/logs_filter_error.stdout.txt" 2>/dev/null || echo 0)"
fi

error_evidence_ok=false
if [[ "$error_event_count" -gt 0 ]]; then
  error_evidence_ok=true
fi

alarm_count=0
alarm_names_json='[]'
alarm_exists=false
if [[ -f "${RAW_DIR}/cw_describe_alarms.stdout.txt" ]]; then
  alarm_count="$(jq -r '.MetricAlarms | length // 0' "${RAW_DIR}/cw_describe_alarms.stdout.txt" 2>/dev/null || echo 0)"
  alarm_names_json="$(jq -c '.MetricAlarms | map(.AlarmName)' "${RAW_DIR}/cw_describe_alarms.stdout.txt" 2>/dev/null || echo '[]')"
  if [[ "$alarm_count" -gt 0 ]]; then
    alarm_exists=true
  fi
fi

app_list_status_line="$(grep -m1 '^HTTP/' "${RAW_DIR}/curl_app_list.stdout.txt" 2>/dev/null || true)"
apex_status_line="$(grep -m1 '^HTTP/' "${RAW_DIR}/curl_apex.stdout.txt" 2>/dev/null || true)"

app_recovery_ok=false
if echo "$app_list_status_line" | grep -Eq 'HTTP/[0-9.]+ (200|301|302)'; then
  app_recovery_ok=true
fi

# Overall pass logic
overall=true
for b in "$ssm_params_ok" "$secret_shape_ok" "$log_group_exists" "$alarm_exists" "$app_recovery_ok"; do
  if [[ "$b" != "true" ]]; then overall=false; fi
done
if [[ "$ssm_read_check_status" == "FAIL" ]]; then
  overall=false
fi
if [[ "$REQUIRE_INCIDENT_EVIDENCE" == "true" && "$error_evidence_ok" != "true" ]]; then
  overall=false
fi

jq -n \
  --arg timestamp_utc "$(timestamp_utc)" \
  --arg region "$AWS_REGION" \
  --arg instance_id "$INSTANCE_ID" \
  --arg secret_id "$SECRET_ID" \
  --arg app_log_group "$APP_LOG_GROUP" \
  --arg alarm_prefix "$ALARM_PREFIX" \
  --arg app_url "$APP_URL" \
  --arg apex_url "$APEX_URL" \
  --argjson ssm_params_ok "$ssm_params_ok" \
  --argjson secret_shape_ok "$secret_shape_ok" \
  --argjson log_group_exists "$log_group_exists" \
  --argjson error_evidence_ok "$error_evidence_ok" \
  --argjson error_event_count "$error_event_count" \
  --argjson alarm_exists "$alarm_exists" \
  --argjson alarm_count "$alarm_count" \
  --argjson alarm_names "$alarm_names_json" \
  --arg ssm_read_check_status "$ssm_read_check_status" \
  --arg app_list_status_line "$app_list_status_line" \
  --arg apex_status_line "$apex_status_line" \
  --argjson app_recovery_ok "$app_recovery_ok" \
  --arg secret_keys "$secret_keys_json" \
  --argjson require_incident_evidence "$( [[ "$REQUIRE_INCIDENT_EVIDENCE" == "true" ]] && echo true || echo false )" \
  --argjson overall "$overall" \
  '{
    meta: {
      timestamp_utc: $timestamp_utc,
      region: $region,
      tool: "verify_lab1b_operations.sh",
      require_incident_evidence: $require_incident_evidence
    },
    targets: {
      instance_id: $instance_id,
      secret_id: $secret_id,
      app_log_group: $app_log_group,
      alarm_prefix: $alarm_prefix,
      app_url: $app_url,
      apex_url: $apex_url
    },
    checks: {
      parameter_store_values_present: { ok: $ssm_params_ok },
      secret_value_shape_valid: { ok: $secret_shape_ok, secret_keys: ($secret_keys | fromjson) },
      ec2_reads_ssm_and_secrets_via_ssm: { status: $ssm_read_check_status },
      cloudwatch_log_group_exists: { ok: $log_group_exists },
      db_error_logs_present: { ok: $error_evidence_ok, event_count: $error_event_count },
      cloudwatch_alarm_exists: { ok: $alarm_exists, count: $alarm_count, names: $alarm_names },
      recovery_endpoint_reachable: {
        ok: $app_recovery_ok,
        app_list_status: $app_list_status_line,
        apex_status: $apex_status_line
      }
    },
    overall_passed: $overall
  }' > "$REPORT_FILE"

echo "Wrote: $REPORT_FILE"
if [[ "$overall" == "true" ]]; then
  exit 0
fi
exit 2
