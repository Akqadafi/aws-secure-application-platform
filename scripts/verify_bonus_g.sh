#!/usr/bin/env bash
# Lab 1C Bonus G verification script
# Verifies SNS -> Lambda -> S3 auto-IR flow and writes:
#   artifacts/verify_bonus_g/verify_bonus_g.json

set -euo pipefail

need() { command -v "$1" >/dev/null 2>&1 || { echo "ERROR: missing dependency: $1" >&2; exit 2; }; }
need aws
need jq
need terraform

export MSYS_NO_PATHCONV=1

AWS_REGION="${AWS_REGION:-ap-northeast-1}"
OUTDIR="${OUTDIR:-artifacts/verify_bonus_g}"
RAW_DIR="${OUTDIR}/raw"
REPORT_FILE="${OUTDIR}/verify_bonus_g.json"

TRIGGER_ALARM="${TRIGGER_ALARM:-true}"
RESET_ALARM_TO_OK="${RESET_ALARM_TO_OK:-true}"
ALARM_NAME="${ALARM_NAME:-arcanum-alb-5xx}"
ALARM_REASON="${ALARM_REASON:-Manual test for IncidentReporter}"
WAIT_TIMEOUT_SECONDS="${WAIT_TIMEOUT_SECONDS:-120}"
POLL_INTERVAL_SECONDS="${POLL_INTERVAL_SECONDS:-10}"
LOOKBACK_MINUTES="${LOOKBACK_MINUTES:-20}"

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

as_bool() {
  local v="${1,,}"
  [[ "$v" == "true" || "$v" == "1" || "$v" == "yes" ]] && echo true || echo false
}

to_int() {
  local v="$1"
  [[ "$v" =~ ^[0-9]+$ ]] && echo "$v" || echo 0
}

REPORT_BUCKET="${REPORT_BUCKET:-$(get_tf_output arcanum_ir_reports_bucket)}"
LAMBDA_FUNCTION_NAME="${LAMBDA_FUNCTION_NAME:-$(get_tf_output arcanum_ir_lambda_function_name)}"
REPORT_READY_TOPIC_ARN="${REPORT_READY_TOPIC_ARN:-$(get_tf_output arcanum_ir_report_ready_topic_arn)}"
REPORT_PREFIX="${REPORT_PREFIX:-reports}"
LAMBDA_LOG_GROUP="${LAMBDA_LOG_GROUP:-/aws/lambda/${LAMBDA_FUNCTION_NAME}}"

prereq_ok=true
[[ -z "$REPORT_BUCKET" ]] && prereq_ok=false
[[ -z "$LAMBDA_FUNCTION_NAME" ]] && prereq_ok=false
[[ -z "$REPORT_READY_TOPIC_ARN" ]] && prereq_ok=false

if [[ "$prereq_ok" != "true" ]]; then
  jq -n \
    --arg timestamp_utc "$(timestamp_utc)" \
    --arg region "$AWS_REGION" \
    --arg report_bucket "$REPORT_BUCKET" \
    --arg lambda_function_name "$LAMBDA_FUNCTION_NAME" \
    --arg report_ready_topic_arn "$REPORT_READY_TOPIC_ARN" \
    '{
      meta: {
        timestamp_utc: $timestamp_utc,
        region: $region,
        tool: "verify_bonus_g.sh"
      },
      error: "Missing required terraform outputs. Ensure Bonus G is applied.",
      targets: {
        report_bucket: $report_bucket,
        lambda_function_name: $lambda_function_name,
        report_ready_topic_arn: $report_ready_topic_arn
      },
      overall_passed: false
    }' > "$REPORT_FILE"
  echo "Wrote: $REPORT_FILE"
  exit 2
fi

run_cmd "s3_list_before" \
  aws s3api list-objects-v2 \
    --bucket "$REPORT_BUCKET" \
    --prefix "${REPORT_PREFIX}/" \
    --region "$AWS_REGION" \
    --output json || true

before_count="$(jq -r '[.Contents[]?.Key] | length' "${RAW_DIR}/s3_list_before.stdout.txt" 2>/dev/null || echo 0)"
before_count="$(to_int "$before_count")"

run_cmd "sns_subscriptions_report_ready" \
  aws sns list-subscriptions-by-topic \
    --topic-arn "$REPORT_READY_TOPIC_ARN" \
    --region "$AWS_REGION" \
    --output json || true

email_sub_count="$(jq -r '[.Subscriptions[]? | select(.Protocol=="email")] | length' "${RAW_DIR}/sns_subscriptions_report_ready.stdout.txt" 2>/dev/null || echo 0)"
email_sub_count="$(to_int "$email_sub_count")"

email_confirmed_count="$(jq -r '[.Subscriptions[]? | select(.Protocol=="email" and .PendingConfirmation != "true")] | length' "${RAW_DIR}/sns_subscriptions_report_ready.stdout.txt" 2>/dev/null || echo 0)"
email_confirmed_count="$(to_int "$email_confirmed_count")"

if [[ "$(as_bool "$TRIGGER_ALARM")" == "true" ]]; then
  run_cmd "alarm_set_alarm" \
    aws cloudwatch set-alarm-state \
      --alarm-name "$ALARM_NAME" \
      --state-value ALARM \
      --state-reason "$ALARM_REASON" \
      --region "$AWS_REGION" || true

  if [[ "$(as_bool "$RESET_ALARM_TO_OK")" == "true" ]]; then
    run_cmd "alarm_set_ok" \
      aws cloudwatch set-alarm-state \
        --alarm-name "$ALARM_NAME" \
        --state-value OK \
        --state-reason "Manual test complete" \
        --region "$AWS_REGION" || true
  fi
fi

found_new=false
after_count="$before_count"
if [[ "$(as_bool "$TRIGGER_ALARM")" == "true" ]]; then
  deadline=$(( $(date -u +%s) + WAIT_TIMEOUT_SECONDS ))
  while [[ $(date -u +%s) -lt $deadline ]]; do
    set +e
    poll_json="$(aws s3api list-objects-v2 --bucket "$REPORT_BUCKET" --prefix "${REPORT_PREFIX}/" --region "$AWS_REGION" --output json 2>"${RAW_DIR}/s3_poll.stderr.txt")"
    poll_rc=$?
    set -e

    if [[ $poll_rc -eq 0 ]]; then
      after_count="$(printf "%s" "$poll_json" | jq -r '[.Contents[]?.Key] | length' 2>/dev/null || echo "$before_count")"
      after_count="$(to_int "$after_count")"
      if [[ "$after_count" -gt "$before_count" ]]; then
        found_new=true
        break
      fi
    fi
    sleep "$POLL_INTERVAL_SECONDS"
  done
fi

run_cmd "s3_list_after" \
  aws s3api list-objects-v2 \
    --bucket "$REPORT_BUCKET" \
    --prefix "${REPORT_PREFIX}/" \
    --region "$AWS_REGION" \
    --output json || true

after_count="$(jq -r '[.Contents[]?.Key] | length' "${RAW_DIR}/s3_list_after.stdout.txt" 2>/dev/null || echo "$after_count")"
after_count="$(to_int "$after_count")"
new_object_count=$(( after_count - before_count ))
if [[ "$new_object_count" -lt 0 ]]; then
  new_object_count=0
fi

declare -A seen_json
declare -A seen_md
while IFS= read -r key; do
  key="${key%$'\r'}"
  [[ -z "$key" ]] && continue
  fname="${key##*/}"
  ext="${fname##*.}"
  base="${fname%.*}"
  ext="${ext,,}"
  ext="${ext%$'\r'}"
  if [[ "$ext" == "json" ]]; then
    seen_json["$base"]=1
  elif [[ "$ext" == "md" ]]; then
    seen_md["$base"]=1
  fi
done < <(jq -r '.Contents[]?.Key' "${RAW_DIR}/s3_list_after.stdout.txt" 2>/dev/null || true)

paired_incident_count=0
for k in "${!seen_json[@]}"; do
  if [[ -n "${seen_md[$k]:-}" ]]; then
    paired_incident_count=$((paired_incident_count + 1))
  fi
done

paired_artifacts_ok=false
if [[ "$paired_incident_count" -gt 0 ]]; then
  paired_artifacts_ok=true
fi

start_time_ms=$(( ($(date -u +%s) - (LOOKBACK_MINUTES * 60)) * 1000 ))
run_cmd "lambda_logs_recent" \
  aws logs filter-log-events \
    --log-group-name "$LAMBDA_LOG_GROUP" \
    --start-time "$start_time_ms" \
    --region "$AWS_REGION" \
    --max-items 100 \
    --output json || true

lambda_log_event_count="$(jq -r '.events | length // 0' "${RAW_DIR}/lambda_logs_recent.stdout.txt" 2>/dev/null || echo 0)"
lambda_log_event_count="$(to_int "$lambda_log_event_count")"

lambda_invocation_seen=false
if jq -e '.events[]?.message | test("START RequestId|REPORT RequestId")' "${RAW_DIR}/lambda_logs_recent.stdout.txt" >/dev/null 2>&1; then
  lambda_invocation_seen=true
fi

triggered="$(as_bool "$TRIGGER_ALARM")"
found_new_bool="$(as_bool "$found_new")"
email_sub_exists=false
email_sub_confirmed=false
[[ "$email_sub_count" -gt 0 ]] && email_sub_exists=true
[[ "$email_confirmed_count" -gt 0 ]] && email_sub_confirmed=true

overall=true
for b in "$prereq_ok" "$paired_artifacts_ok" "$lambda_invocation_seen" "$email_sub_exists"; do
  if [[ "$b" != "true" ]]; then overall=false; fi
done
if [[ "$triggered" == "true" && "$found_new_bool" != "true" ]]; then
  overall=false
fi

jq -n \
  --arg timestamp_utc "$(timestamp_utc)" \
  --arg region "$AWS_REGION" \
  --arg report_bucket "$REPORT_BUCKET" \
  --arg report_prefix "$REPORT_PREFIX" \
  --arg lambda_function_name "$LAMBDA_FUNCTION_NAME" \
  --arg lambda_log_group "$LAMBDA_LOG_GROUP" \
  --arg report_ready_topic_arn "$REPORT_READY_TOPIC_ARN" \
  --arg alarm_name "$ALARM_NAME" \
  --argjson before_count "$before_count" \
  --argjson after_count "$after_count" \
  --argjson new_object_count "$new_object_count" \
  --argjson paired_incident_count "$paired_incident_count" \
  --argjson email_sub_count "$email_sub_count" \
  --argjson email_confirmed_count "$email_confirmed_count" \
  --argjson lambda_log_event_count "$lambda_log_event_count" \
  --argjson prereq_ok "$prereq_ok" \
  --argjson triggered "$triggered" \
  --argjson found_new_artifacts "$found_new_bool" \
  --argjson paired_artifacts_ok "$paired_artifacts_ok" \
  --argjson email_sub_exists "$email_sub_exists" \
  --argjson email_sub_confirmed "$email_sub_confirmed" \
  --argjson lambda_invocation_seen "$lambda_invocation_seen" \
  --argjson overall "$overall" \
  '{
    meta: {
      timestamp_utc: $timestamp_utc,
      region: $region,
      tool: "verify_bonus_g.sh"
    },
    targets: {
      report_bucket: $report_bucket,
      report_prefix: $report_prefix,
      lambda_function_name: $lambda_function_name,
      lambda_log_group: $lambda_log_group,
      report_ready_topic_arn: $report_ready_topic_arn,
      alarm_name: $alarm_name
    },
    checks: {
      prerequisites_resolved: { ok: $prereq_ok },
      alarm_was_triggered: { ok: $triggered },
      new_report_objects_detected: {
        ok: (if $triggered then $found_new_artifacts else true end),
        before_count: $before_count,
        after_count: $after_count,
        new_object_count: $new_object_count
      },
      report_pairs_present: {
        ok: $paired_artifacts_ok,
        paired_incident_count: $paired_incident_count
      },
      report_ready_topic_email_subscription: {
        ok: $email_sub_exists,
        confirmed: $email_sub_confirmed,
        total_email_subscriptions: $email_sub_count,
        confirmed_email_subscriptions: $email_confirmed_count
      },
      lambda_logs_show_recent_invocation: {
        ok: $lambda_invocation_seen,
        recent_event_count: $lambda_log_event_count
      }
    },
    overall_passed: $overall
  }' > "$REPORT_FILE"

echo "Wrote: $REPORT_FILE"
if [[ "$overall" == "true" ]]; then
  exit 0
fi
exit 2
