# incident-report-summary.sample.md

This is a repo-safe markdown summary derived from the original `Bedrock_IR.JSON`.

## Sample Incident Summary

### Executive Summary
- Impact: users experienced elevated errors and degraded application behavior
- Detection: monitoring and log analysis identified the issue
- Scope: application tier and database dependency
- Duration: short-lived incident window

### Root Cause
Credential drift between the application runtime and the database secret caused database access failures.

### Resolution
- rotated or corrected the secret material
- validated application recovery
- confirmed monitoring returned to a healthy state

### Evidence Collected
- Parameter Store values for DB endpoint / name / port
- Secrets Manager metadata for application database access
- CloudWatch Logs Insights queries for application errors
- WAF action summaries and blocked request samples

## Why this belongs in the repo

This artifact shows that the project went beyond provisioning and included **operational incident analysis and recovery workflow documentation**.
