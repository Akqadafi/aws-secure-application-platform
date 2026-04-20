# verify_bonus_g.sample.json

This is a sanitized sample derived from the original `verify_bonus_g.json`.

```json
{
  "meta": {
    "timestamp_utc": "YYYY-MM-DDTHH:MM:SSZ",
    "region": "example-region-1",
    "tool": "verify_bonus_g.sh"
  },
  "targets": {
    "report_bucket": "secure-app-ir-reports",
    "report_prefix": "reports",
    "lambda_function_name": "secure-app-ir-reporter",
    "lambda_log_group": "/aws/lambda/secure-app-ir-reporter",
    "report_ready_topic_arn": "arn:aws:sns:example-region-1:ACCOUNT_ID:secure-app-ir-report-ready",
    "alarm_name": "secure-app-alb-5xx"
  },
  "checks": {
    "prerequisites_resolved": { "ok": true },
    "alarm_was_triggered": { "ok": true },
    "new_report_objects_detected": {
      "ok": true,
      "before_count": 8,
      "after_count": 10,
      "new_object_count": 2
    },
    "report_pairs_present": {
      "ok": true,
      "paired_incident_count": 5
    },
    "report_ready_topic_email_subscription": {
      "ok": true,
      "confirmed": true,
      "total_email_subscriptions": 1,
      "confirmed_email_subscriptions": 1
    },
    "lambda_logs_show_recent_invocation": {
      "ok": true,
      "recent_event_count": 4
    }
  },
  "overall_passed": true
}
```

## What this proves

- the incident-reporting prerequisites resolved correctly
- the alarm condition was triggered
- new report objects were written
- report pairs were generated
- the report-ready topic had a confirmed email subscription
- the Lambda function showed recent invocation activity
