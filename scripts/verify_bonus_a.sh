#!/usr/bin/env bash
# verify_bonus_a.sh
# Aggregates AWS verification checks into ONE JSON file (with redactions) + writes raw command outputs.
# Works in Git Bash on Windows. Requires: aws CLI v2, jq.
# Usage:
#   chmod +x scripts/verify_bonus_a.sh
#   AWS_REGION=ap-northeast-1 INSTANCE_ID=i-... VPC_ID=vpc-... SECRET_ID=lab1a/rds/mysql LOG_GROUP=/aws/ec2/arcanum-rds-app ./scripts/verify_bonus_a.sh
#
# Optional:
#   OUTDIR=artifacts/verify_bonus_a
#   REDACT=1   (default) - strips SecretString if it appears (we avoid retrieving it anyway)

set -euo pipefail

# ---------- Config ----------
AWS_REGION="${AWS_REGION:-ap-northeast-1}"
INSTANCE_ID="${INSTANCE_ID:-}"
VPC_ID="${VPC_ID:-}"
SECRET_ID="${SECRET_ID:-}"
LOG_GROUP="${LOG_GROUP:-/aws/ec2/arcanum-rds-app}"
PARAM_ENDPOINT="${PARAM_ENDPOINT:-/lab/db/endpoint}"
OUTDIR="${OUTDIR:-artifacts/verify_bonus_a}"
REDACT="${REDACT:-1}"

# Git Bash path conversion can rewrite /aws/... into C:\Program Files\Git\aws\...
export MSYS_NO_PATHCONV=1

# ---------- Helpers ----------
need() { command -v "$1" >/dev/null 2>&1 || { echo "ERROR: missing dependency: $1" >&2; exit 2; }; }
need aws
need jq

mkdir -p "$OUTDIR/raw"

timestamp_utc() { date -u +"%Y-%m-%dT%H:%M:%SZ"; }

# Run a command, capture stdout+stderr, record exit code.
# Writes:
#   raw/<name>.stdout.json or .stdout.txt
#   raw/<name>.stderr.txt
#   raw/<name>.meta.json (exit + command)
run_cmd() {
  local name="$1"; shift
  local cmd_display="$*"
  local stdout_file="$OUTDIR/raw/${name}.stdout"
  local stderr_file="$OUTDIR/raw/${name}.stderr.txt"
  local meta_file="$OUTDIR/raw/${name}.meta.json"

  # Execute, capturing output
  set +e
  local out
  out="$("$@" 2> "$stderr_file")"
  local rc=$?
  set -e

  # Try to detect if output is JSON
  if echo "$out" | jq -e . >/dev/null 2>&1; then
    echo "$out" | jq . > "${stdout_file}.json"
  else
    printf "%s\n" "$out" > "${stdout_file}.txt"
  fi

  jq -n \
    --arg name "$name" \
    --arg cmd "$cmd_display" \
    --arg region "$AWS_REGION" \
    --arg ts "$(timestamp_utc)" \
    --argjson exit_code "$rc" \
    '{name:$name, command:$cmd, region:$region, timestamp_utc:$ts, exit_code:$exit_code}' > "$meta_file"

  return "$rc"
}

# Read the best representation of stdout for a command (JSON preferred).
read_stdout_as_json_or_string() {
  local name="$1"
  local jf="$OUTDIR/raw/${name}.stdout.json"
  local tf="$OUTDIR/raw/${name}.stdout.txt"
  if [[ -f "$jf" ]]; then
    cat "$jf"
  elif [[ -f "$tf" ]]; then
    jq -Rn --slurpfile t "$tf" '{text: (input | tostring)}' < /dev/null
  else
    jq -n '{missing:true}'
  fi
}

read_stderr_text() {
  local name="$1"
  local ef="$OUTDIR/raw/${name}.stderr.txt"
  if [[ -s "$ef" ]]; then
    jq -Rs --argfile f "$ef" '.' < "$ef" 2>/dev/null || jq -Rn --slurpfile t "$ef" '{stderr: (input|tostring)}' < /dev/null
  else
    jq -n '""'
  fi
}

read_meta() {
  local name="$1"
  cat "$OUTDIR/raw/${name}.meta.json"
}

bool_from_exit() { [[ "$1" -eq 0 ]] && echo "true" || echo "false"; }

require_env_or_fail() {
  local var="$1"
  if [[ -z "${!var:-}" ]]; then
    echo "ERROR: $var is required. Set it like: $var=..." >&2
    exit 3
  fi
}

# ---------- Required inputs ----------
require_env_or_fail INSTANCE_ID
require_env_or_fail VPC_ID
require_env_or_fail SECRET_ID
# LOG_GROUP and PARAM_ENDPOINT have defaults.

# ---------- Run checks ----------
# 1) EC2 is private: PublicIpAddress == null, Association.PublicIp == null
run_cmd "ec2_public_ip" \
  aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --query "Reservations[0].Instances[0].PublicIpAddress" \
    --output json || true

run_cmd "ec2_eni_public_ip" \
  aws ec2 describe-instances \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --query "Reservations[0].Instances[0].NetworkInterfaces[0].Association.PublicIp" \
    --output json || true

# 2) VPC endpoints exist (sorted service names)
run_cmd "vpce_services" \
  aws ec2 describe-vpc-endpoints \
    --region "$AWS_REGION" \
    --filters "Name=vpc-id,Values=$VPC_ID" \
    --query "sort(VpcEndpoints[].ServiceName)" \
    --output json || true

# 3) SSM: instance appears in describe-instance-information
run_cmd "ssm_instances" \
  aws ssm describe-instance-information \
    --region "$AWS_REGION" \
    --query "InstanceInformationList[].InstanceId" \
    --output json || true

# 4) Parameter Store read (client-side). This may fail if IAM denies, but we still record it.
run_cmd "ssm_get_param_endpoint" \
  aws ssm get-parameter \
    --region "$AWS_REGION" \
    --name "$PARAM_ENDPOINT" \
    --output json || true

# 4b) Secrets metadata (DO NOT pull SecretString)
run_cmd "secrets_metadata" \
  aws secretsmanager describe-secret \
    --region "$AWS_REGION" \
    --secret-id "$SECRET_ID" \
    --query "{ARN:ARN,Name:Name,LastChangedDate:LastChangedDate,LastAccessedDate:LastAccessedDate,RotationEnabled:RotationEnabled}" \
    --output json || true

# 5) CloudWatch Logs: log group exists + streams
run_cmd "logs_groups" \
  aws logs describe-log-groups \
    --region "$AWS_REGION" \
    --log-group-name-prefix "/aws/ec2" \
    --query "logGroups[?logGroupName=='$LOG_GROUP'].logGroupName" \
    --output json || true

run_cmd "logs_streams" \
  aws logs describe-log-streams \
    --region "$AWS_REGION" \
    --log-group-name "$LOG_GROUP" \
    --order-by LastEventTime \
    --descending \
    --max-items 5 \
    --output json || true

# ---------- Evaluate results ----------
ec2_public_ip_val="$(jq -r '.[0] // empty' "$OUTDIR/raw/ec2_public_ip.stdout.json" 2>/dev/null || true)"
ec2_eni_public_ip_val="$(jq -r '.[0] // empty' "$OUTDIR/raw/ec2_eni_public_ip.stdout.json" 2>/dev/null || true)"

# Since those queries return JSON "null", jq -r prints "null"
ec2_private_ok=false
if [[ "${ec2_public_ip_val:-null}" == "null" && "${ec2_eni_public_ip_val:-null}" == "null" ]]; then
  ec2_private_ok=true
fi

# Endpoints: check for required services (prefix match)
required_services=(
  "com.amazonaws.${AWS_REGION}.ssm"
  "com.amazonaws.${AWS_REGION}.ssmmessages"
  "com.amazonaws.${AWS_REGION}.ec2messages"
  "com.amazonaws.${AWS_REGION}.logs"
  "com.amazonaws.${AWS_REGION}.secretsmanager"
  "com.amazonaws.${AWS_REGION}.s3"
)

services_present_json="$OUTDIR/raw/vpce_services.stdout.json"
vpce_ok=false
missing_services=()
if [[ -f "$services_present_json" ]]; then
  for svc in "${required_services[@]}"; do
    if jq -e --arg s "$svc" 'index($s) != null' "$services_present_json" >/dev/null 2>&1; then
      :
    else
      missing_services+=("$svc")
    fi
  done
  [[ "${#missing_services[@]}" -eq 0 ]] && vpce_ok=true
fi

# SSM registration: instance ID appears
ssm_ok=false
if [[ -f "$OUTDIR/raw/ssm_instances.stdout.json" ]]; then
  if jq -e --arg id "$INSTANCE_ID" 'index($id) != null' "$OUTDIR/raw/ssm_instances.stdout.json" >/dev/null 2>&1; then
    ssm_ok=true
  fi
fi

# Parameter read OK (exit code 0)
param_meta_exit="$(jq -r '.exit_code' "$OUTDIR/raw/ssm_get_param_endpoint.meta.json")"
param_ok=false
[[ "$param_meta_exit" -eq 0 ]] && param_ok=true

# Secrets describe OK
secret_meta_exit="$(jq -r '.exit_code' "$OUTDIR/raw/secrets_metadata.meta.json")"
secret_ok=false
[[ "$secret_meta_exit" -eq 0 ]] && secret_ok=true

# Log group exists
logs_group_ok=false
if [[ -f "$OUTDIR/raw/logs_groups.stdout.json" ]]; then
  if jq -e --arg lg "$LOG_GROUP" 'index($lg) != null' "$OUTDIR/raw/logs_groups.stdout.json" >/dev/null 2>&1; then
    logs_group_ok=true
  fi
fi

# Log streams exist (>=1)
logs_streams_ok=false
if [[ -f "$OUTDIR/raw/logs_streams.stdout.json" ]]; then
  if jq -e '.logStreams | length > 0' "$OUTDIR/raw/logs_streams.stdout.json" >/dev/null 2>&1; then
    logs_streams_ok=true
  fi
fi

# ---------- Build consolidated JSON ----------
report_file="$OUTDIR/bonus_a_verification.json"

jq -n \
  --arg timestamp_utc "$(timestamp_utc)" \
  --arg region "$AWS_REGION" \
  --arg instance_id "$INSTANCE_ID" \
  --arg vpc_id "$VPC_ID" \
  --arg log_group "$LOG_GROUP" \
  --arg param_endpoint "$PARAM_ENDPOINT" \
  --arg secret_id "$SECRET_ID" \
  --argjson ec2_private_ok "$ec2_private_ok" \
  --argjson vpce_ok "$vpce_ok" \
  --argjson ssm_ok "$ssm_ok" \
  --argjson param_ok "$param_ok" \
  --argjson secret_ok "$secret_ok" \
  --argjson logs_group_ok "$logs_group_ok" \
  --argjson logs_streams_ok "$logs_streams_ok" \
  --argjson missing_services "$(printf '%s\n' "${missing_services[@]:-}" | jq -R . | jq -s .)" \
  '{
    meta: {
      timestamp_utc: $timestamp_utc,
      region: $region,
      tool: "verify_bonus_a.sh",
      notes: [
        "Runs AWS CLI checks and aggregates evidence into a single JSON file.",
        "Avoids retrieving SecretsManager SecretString to prevent credential leakage.",
        "Git Bash path conversion is disabled via MSYS_NO_PATHCONV=1."
      ]
    },
    targets: {
      instance_id: $instance_id,
      vpc_id: $vpc_id,
      log_group: $log_group,
      ssm_param_endpoint: $param_endpoint,
      secret_id: $secret_id
    },
    checks: {
      ec2_private_no_public_ip: {
        ok: $ec2_private_ok,
        evidence: {
          public_ip_query: (input_filename | .) # placeholder
        }
      },
      vpc_endpoints_present: {
        ok: $vpce_ok,
        missing: $missing_services
      },
      ssm_registered: {
        ok: $ssm_ok
      },
      parameter_store_readable_from_client: {
        ok: $param_ok,
        note: "This check is from the client machine. In strict private-only designs, ParameterStore access is typically proven from inside the SSM session."
      },
      secretsmanager_describe_secret_allowed: {
        ok: $secret_ok,
        note: "Metadata-only; does not retrieve SecretString."
      },
      cloudwatch_log_group_exists: {
        ok: $logs_group_ok
      },
      cloudwatch_log_streams_present: {
        ok: $logs_streams_ok
      }
    },
    raw: {
      ec2_public_ip: ( '"$(read_stdout_as_json_or_string "ec2_public_ip")"' ),
      ec2_eni_public_ip: ( '"$(read_stdout_as_json_or_string "ec2_eni_public_ip")"' ),
      vpce_services: ( '"$(read_stdout_as_json_or_string "vpce_services")"' ),
      ssm_instances: ( '"$(read_stdout_as_json_or_string "ssm_instances")"' ),
      ssm_get_param_endpoint: ( '"$(read_stdout_as_json_or_string "ssm_get_param_endpoint")"' ),
      secrets_metadata: ( '"$(read_stdout_as_json_or_string "secrets_metadata")"' ),
      logs_groups: ( '"$(read_stdout_as_json_or_string "logs_groups")"' ),
      logs_streams: ( '"$(read_stdout_as_json_or_string "logs_streams")"' )
    },
    command_meta: {
      ec2_public_ip: '"$(read_meta "ec2_public_ip")"',
      ec2_eni_public_ip: '"$(read_meta "ec2_eni_public_ip")"',
      vpce_services: '"$(read_meta "vpce_services")"',
      ssm_instances: '"$(read_meta "ssm_instances")"',
      ssm_get_param_endpoint: '"$(read_meta "ssm_get_param_endpoint")"',
      secrets_metadata: '"$(read_meta "secrets_metadata")"',
      logs_groups: '"$(read_meta "logs_groups")"',
      logs_streams: '"$(read_meta "logs_streams")"'
    }
  }' > "$report_file"

# The jq trick above can't directly call bash functions inside jq safely for "evidence" placeholders,
# so we patch the file using jq to keep it valid JSON and clean.

tmp="$OUTDIR/.tmp_report.json"
jq \
  --slurpfile ec2pub "$OUTDIR/raw/ec2_public_ip.stdout.json" \
  --slurpfile ec2eni "$OUTDIR/raw/ec2_eni_public_ip.stdout.json" \
  '
  .checks.ec2_private_no_public_ip.evidence = {
    public_ip_address: ($ec2pub[0] // null),
    network_interface_association_public_ip: ($ec2eni[0] // null)
  }
  ' "$report_file" > "$tmp" && mv "$tmp" "$report_file"

# Optional redaction safety net: remove SecretString anywhere in raw outputs (shouldn't appear).
if [[ "$REDACT" == "1" ]]; then
  tmp="$OUTDIR/.tmp_redacted.json"
  jq 'del(..|.SecretString?)' "$report_file" > "$tmp" && mv "$tmp" "$report_file"
fi

echo "✅ Wrote consolidated JSON report:"
echo "   $report_file"
echo
echo "📁 Raw command outputs saved under:"
echo "   $OUTDIR/raw/"
echo
echo "Tip: commit the JSON report + raw outputs, but NEVER commit any SecretString."