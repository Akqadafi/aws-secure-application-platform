# verify_lab1b_operations.sample.json

This is a sanitized sample derived from the original `verify_lab1b_operations.json`.

```json
{
  "meta": {
    "timestamp_utc": "YYYY-MM-DDTHH:MM:SSZ",
    "region": "example-region-1",
    "tool": "verify_lab1b_operations.sh",
    "require_incident_evidence": false
  },
  "targets": {
    "instance_id": "i-xxxxxxxxxxxxxxxxx",
    "secret_id": "project/env/db-secret",
    "app_log_group": "/aws/ec2/secure-app",
    "alarm_prefix": "secure-app-db-connection",
    "app_url": "https://app.example.com",
    "apex_url": "https://example.com"
  },
  "checks": {
    "parameter_store_values_present": { "ok": true },
    "secret_value_shape_valid": {
      "ok": true,
      "secret_keys": ["dbname", "host", "password", "port", "username"]
    },
    "ec2_reads_ssm_and_secrets_via_ssm": { "status": "PASS" },
    "cloudwatch_log_group_exists": { "ok": true },
    "db_error_logs_present": { "ok": false, "event_count": 0 },
    "cloudwatch_alarm_exists": {
      "ok": true,
      "count": 1,
      "names": ["secure-app-db-connection-failure"]
    },
    "recovery_endpoint_reachable": {
      "ok": true,
      "app_list_status": "HTTP/1.1 200 OK",
      "apex_status": "HTTP/1.1 200 OK"
    }
  },
  "overall_passed": true
}
```

## What this proves

- SSM Parameter Store values were present
- the secret value shape was valid
- EC2 could read SSM and Secrets Manager data via SSM-based verification
- the CloudWatch log group existed
- the CloudWatch alarm existed
- the recovery endpoints were reachable
