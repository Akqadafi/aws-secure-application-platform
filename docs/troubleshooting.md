# Troubleshooting

## Overview

This document captures common problems encountered in the secure application platform and how to diagnose them quickly.

| Issue | Likely Cause | Resolution |
|---|---|---|
| `AccessDenied` when reading the secret | IAM role missing or policy too narrow | Confirm the instance profile is attached and the role allows Secrets Manager access to the required secret |
| Secret exists but app still fails | Secret keys or JSON structure do not match app expectations | Compare the secret content with the application config logic |
| DB connection timeout | Security group rule missing, wrong subnet path, or wrong port | Verify SG-to-SG ingress, DB port, route tables, and endpoint |
| RDS marked public | Database option configured incorrectly | Update Terraform or console settings so `PubliclyAccessible` is false |
| Verification script cannot find resources | Wrong region, bad IDs, or stale state | Re-check `REGION`, `INSTANCE_ID`, `SECRET_ID`, and `DB_ID` |
| `UnauthorizedOperation` from EC2-side checks | Role lacks permission for describe calls | Narrowly add the missing read-only permission or split the verification steps |
| App endpoint works but data does not persist | DB schema not initialized or credentials incorrect | Re-run init flow and verify the secret values being used |
| Script not executable | Missing file permission | Run `chmod +x <script>` before execution |

## 1. Secret Read Fails from Inside EC2

### Symptoms
- `aws secretsmanager get-secret-value` fails
- application cannot start or cannot connect to the database

### Checks
- confirm the instance is assuming the expected role:
  ```bash
  aws sts get-caller-identity
  ```
- confirm the secret exists:
  ```bash
  aws secretsmanager describe-secret --secret-id <secret-id>
  ```
- confirm the secret value can be retrieved:
  ```bash
  aws secretsmanager get-secret-value --secret-id <secret-id>
  ```

### Fixes
- attach or correct the instance profile
- update IAM policy resource scoping
- verify the secret name / ARN is correct
- check the region

## 2. Database Not Reachable

### Symptoms
- connection timeout
- application health check fails
- add/list flows break even though the app is running

### Checks
- confirm the DB endpoint and port
- inspect RDS security group ingress rules
- verify the source security group is the application SG
- confirm the DB is in the expected subnets
- validate route tables if the design spans multiple tiers

### Fixes
- add the SG-to-SG rule
- correct the DB port
- replace overly broad or incorrect ingress entries
- ensure the instance and DB are in the intended VPC path

## 3. Verification Gates Give Mixed Results

### Symptoms
- metadata checks pass but inside-EC2 checks fail
- network checks pass but app behavior still fails

### Interpretation
This usually means part of the design is correct, but one runtime dependency is still broken. Treat the gates as layered checks:

- metadata proves intent
- inside-EC2 proves role/runtime access
- app behavior proves the end-to-end path

### Fixes
- isolate which layer is failing
- validate secret contents, not just secret existence
- validate application-level database operations

## 4. Region Mismatch

### Symptoms
- resource lookup fails unexpectedly
- script says resource does not exist even though it does in the console

### Fixes
- confirm the region in both Terraform and the CLI
- export the correct `AWS_REGION` / `AWS_DEFAULT_REGION`
- re-run the gate with the correct `REGION` variable

## 5. Portfolio Cleanup Advice

When preserving troubleshooting artifacts for a repo:

- keep one clean success screenshot for each major verification
- avoid uploading noisy or redundant screenshots
- sanitize account IDs, public IPs, and secret names where needed
- document what failed and how you fixed it in a short, honest way

Good troubleshooting notes often make a portfolio repo stronger, not weaker.
