# Lab 1C Bonus F - Logs Insights Query Pack (Arcanum)

## Scope
- CloudWatch Logs Insights queries work only for logs in CloudWatch Logs.
- This runbook covers:
  - WAF logs when `waf_log_destination = "cloudwatch"`.
  - App logs in `/aws/ec2/arcanum-rds-app`.
- ALB access logs are in S3, not CloudWatch Logs.

## Runbook Variables
- WAF log group: `aws-waf-logs-arcanum-webacl01`
- App log group: `/aws/ec2/arcanum-rds-app`
- Incident URLs:
  - `https://arcanum-base.click`
  - `https://app.arcanum-base.click`

## Time Window
- Set query window to `Last 15 minutes` (or exact incident window).

## A) WAF Queries
### A1) Top Actions (ALLOW/BLOCK)
```sql
fields @timestamp, action
| stats count() as hits by action
| sort hits desc
```

### A2) Top Client IPs
```sql
fields @timestamp, httpRequest.clientIp as clientIp
| stats count() as hits by clientIp
| sort hits desc
| limit 25
```

### A3) Top Requested URIs
```sql
fields @timestamp, httpRequest.uri as uri
| stats count() as hits by uri
| sort hits desc
| limit 25
```

### A4) Blocked Requests by Client + URI
```sql
fields @timestamp, action, httpRequest.clientIp as clientIp, httpRequest.uri as uri
| filter action = "BLOCK"
| stats count() as blocks by clientIp, uri
| sort blocks desc
| limit 25
```

### A5) Blocking Rule Breakdown
```sql
fields @timestamp, action, terminatingRuleId, terminatingRuleType
| filter action = "BLOCK"
| stats count() as blocks by terminatingRuleId, terminatingRuleType
| sort blocks desc
| limit 25
```

### A6) Blocks Over Time (Spike Detection)
```sql
fields @timestamp, action
| filter action = "BLOCK"
| stats count() as blocks by bin(1m)
| sort bin(1m) asc
```

### A7) Suspicious Scanner Paths
```sql
fields @timestamp, httpRequest.clientIp as clientIp, httpRequest.uri as uri
| filter uri =~ /wp-login|xmlrpc|\.env|admin|phpmyadmin|\.git|login/
| stats count() as hits by clientIp, uri
| sort hits desc
| limit 50
```

### A8) Country Distribution (If Present in Log Schema)
```sql
fields @timestamp, httpRequest.country as country
| stats count() as hits by country
| sort hits desc
| limit 25
```

## B) App Queries (`/aws/ec2/arcanum-rds-app`)
### B1) Error Count Over Time
```sql
fields @timestamp, @message
| filter @message like /ERROR|Exception|Traceback|DB|timeout|refused/i
| stats count() as errors by bin(1m)
| sort bin(1m) asc
```

### B2) Most Recent DB Failures
```sql
fields @timestamp, @message
| filter @message like /DB|mysql|timeout|refused|Access denied|could not connect/i
| sort @timestamp desc
| limit 50
```

### B3) Creds vs Network Classifier Hints
```sql
fields @timestamp, @message
| filter @message like /Access denied|authentication failed|timeout|refused|no route|could not connect/i
| stats count() as hits by
  case(
    @message like /Access denied|authentication failed/i, "Creds/Auth",
    @message like /timeout|no route/i, "Network/Route",
    @message like /refused/i, "Port/SG/ServiceRefused",
    "Other"
  )
| sort hits desc
```

### B4) Structured JSON Logs (Optional)
```sql
fields @timestamp, level, event, reason
| filter level="ERROR"
| stats count() as n by event, reason
| sort n desc
```

## C) Correlation Workflow
1. Confirm incident window with alarm timing and run `B1`.
2. Run `A1` and `A6`:
   - Block spike aligns with incident: likely attack pressure.
   - WAF quiet but app errors spike: likely backend issue.
3. If backend suspected, run `B2` and classify:
   - `Access denied`: credential/secret drift.
   - `timeout`/`no route`: network path / route / SG / DB availability.
   - `refused`: service port/SG/service state.
4. Verify recovery:
   - `B1` returns toward baseline.
   - `A6` block rate stabilizes.
   - Alarm returns `OK`.
   - `curl -I https://app.arcanum-base.click` succeeds.

## ALB Note
- For ALB request-level forensics, query S3 access logs with Athena later.
