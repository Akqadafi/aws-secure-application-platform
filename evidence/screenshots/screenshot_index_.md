# Lab 1 Screenshot Index

This index maps each screenshot to the correct lab section and explains what it verifies.

\---

## Lab 1-C / Bonus A

Official checks:

* EC2 is private, no public IP
* VPC endpoints exist
* Session Manager path works
* Instance can read Parameter Store and Secrets Manager
* CloudWatch log stream path is available

### 

|Original file|Section|What it verifies|
|-|-|-|
|`lab1C\_A-no-public-ip-endpoints-and-ssm-instance-info.png`|Lab 1C-A|Consolidated proof: `PublicIpAddress = null`, VPC endpoints list includes `ssm`, `ec2messages`, `ssmmessages`, `logs`, `secretsmanager`, and `s3`, and `aws ssm describe-instance-information` returns the instance ID. Covers official checks **#1**, **#2**, and **#3**.|
|`lab1C\_A-get-parameter-and-get-secret-value-REDACTED.png`|Lab 1C-A|From inside the SSM session, `aws ssm get-parameter --name /lab/db/endpoint` and `aws secretsmanager get-secret-value --secret-id <secret>` both succeed. Covers official check **#4**.|
|`lab1C\_A-cloudwatch-log-stream-exists.png`|Lab 1C-A|`aws logs describe-log-streams` returns a real EC2 app log stream in `/aws/ec2/arcanum-rds-app`. Covers official check **#5**.|

### 

## Lab 1-B / ALB + HTTPS + target health

Official checks:

* ALB exists and is active
* HTTPS listener exists on 443
* Target is healthy
* WAF attached
* ALB 5xx alarm exists
* Dashboard exists

|Original file|Section|What it verifies|
|-|-|-|
|`lab1b-alb-active-and-internet-facing.png`|Lab 1C-B|ALB is active, internet-facing, application type, and ARN/DNS are shown.|
|`lab1b-alb-active-listeners-and-target-healthy.png`|Lab 1C-B|ALB active, listeners on 80 and 443, ACM cert on HTTPS, and healthy target.|
|`lab1b-target-group-healthy-target.png`|Lab 1C-B|Target group shows instance healthy on port 80.|
|`lab1b-alb-5xx-alarm-exists.png`|Lab 1C-B|Contains CloudWatch alarm and dashboard proof.|
|`lab1b-cloudwatch-dashboard-exists.png`|Lab 1C-B|Contains CloudWatch alarm and dashboard proof.|
|`lab1b-waf-attached-to-alb.png`|Lab 1C-B|`aws wafv2 get-web-acl-for-resource` returns real `WebACLName` and `WebACLArn`, proving WAF is attached to the ALB.|

\---

## Lab 1-C / Route 53 + ACM + HTTPS app domain

Official checks:

* Hosted zone exists
* App record exists
* Certificate is `ISSUED`
* HTTPS works for the app hostname

|Original file|Section|What it verifies|
|-|-|-|
|`lab1c-zone-record-cert-and-https-success.png`|Lab 1C-C|Hosted zone, app alias record, ACM `ISSUED`, and `curl -I https://app.arcanum-base.click` returns `200 OK`.|
|`lab1c-app-domain-cert-and-https-200.png`|Lab 1C-C|ACM status `ISSUED`, HTTPS `200 OK`, and app alias points to ALB DNS name.|

\---

## Lab 1-D / Apex DNS + ALB access logging

Official checks:

* Apex record exists
* ALB access logging is enabled
* Traffic is generated
* ALB access logs arrive in S3

|Original file|Section|What it verifies|
|-|-|-|
|`lab1d-apex-alias-record-to-alb.png`|Lab 1C-D|Apex `arcanum-base.click.` alias A record points to the ALB.|
|`lab1d-alb-access-logging-enabled.png`|Lab 1C-D|`access\_logs.s3.enabled = true`, bucket name, and prefix are shown.|
|`lab1d-traffic-generated-and-alb-logs-arrived.png`|Lab 1C-D|Traffic generated to apex and app domains; Terraform output gives logs bucket; `aws s3 ls ... --recursive` shows ALB access log objects in S3.|

\---

## Lab 1-E / WAF logging

Official checks:

* WAF logging is enabled
* Traffic is generated
* WAF logs appear in CloudWatch / S3 / Firehose

|Original file|Section|What it verifies|
|-|-|-|
|`lab1e-waf-logging-configuration-enabled.png`|Lab 1C-E|`aws wafv2 get-logging-configuration` returns the Web ACL ARN and log destination CloudWatch log group.|
|`lab1e-waf-log-stream-exists.png`|Lab 1C-E|WAF CloudWatch log stream exists.|
|`lab1e-waf-log-events-present.png`|Lab 1C-E|`aws logs filter-log-events` returns real WAF events.|

\---

## Supplemental / Advanced operations: incident automation

|Original file|Section|What it verifies|
|-|-|-|
|`lab1-supp-incident-report-from-s3-part1.png`|Supplemental|Generated incident report pulled from S3; shows executive summary, timeline, blast radius, and collected evidence.|
|`lab1-supp-incident-report-from-s3-part2.png`|Supplemental|Middle section of the incident report: app logs, WAF logs, config sources, root cause, resolution, and preventive actions.|
|`lab1-supp-lambda-invoke-generated-report.png`|Supplemental|`aws lambda invoke` succeeds and report objects appear in S3.|
|`lab1-supp-alarm-triggered-lambda-log-tail.png`|Supplemental|Manual alarm trigger, report objects in S3, and Lambda log tail show the end-to-end incident pipeline ran.|

\---

