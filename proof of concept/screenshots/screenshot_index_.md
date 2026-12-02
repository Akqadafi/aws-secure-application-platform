# Screenshot Index

This index maps each screenshot to its project area and explains what it verifies.

\---

## Platform access and secrets

Official checks:

* EC2 is private, no public IP
* VPC endpoints exist
* Session Manager path works
* Instance can read Parameter Store and Secrets Manager
* CloudWatch log stream path is available

### 

|Screenshot file|Section|What it verifies|
|-|-|-|
|`no-public-ip-endpoints-and-ssm-instance-info.png`|Platform access and secrets|Consolidated proof: `PublicIpAddress = null`, VPC endpoints list includes `ssm`, `ec2messages`, `ssmmessages`, `logs`, `secretsmanager`, and `s3`, and `aws ssm describe-instance-information` returns the instance ID. Covers official checks **#1**, **#2**, and **#3**.|
|`parameter-and-get-secret-value-REDACTED.png`|Platform access and secrets|From inside the SSM session, `aws ssm get-parameter --name /lab/db/endpoint` and `aws secretsmanager get-secret-value --secret-id <secret>` both succeed. Covers official check **#4**.|
|`cloudwatch-log-stream-exists.png`|Platform access and secrets|`aws logs describe-log-streams` returns a real EC2 app log stream in `/aws/ec2/arcanum-rds-app`. Covers official check **#5**.|

### 

## Runtime monitoring and edge

Official checks:

* ALB exists and is active
* HTTPS listener exists on 443
* Target is healthy
* WAF attached
* ALB 5xx alarm exists
* Dashboard exists

|Screenshot file|Section|What it verifies|
|-|-|-|
|`alb-active-and-internet-facing.png`|Runtime monitoring and edge|ALB is active, internet-facing, application type, and ARN/DNS are shown.|
|`alb-active-listeners-and-target-healthy.png`|Runtime monitoring and edge|ALB active, listeners on 80 and 443, ACM cert on HTTPS, and healthy target.|
|`target-group-healthy-target.png`|Runtime monitoring and edge|Target group shows instance healthy on port 80.|
|`alb-5xx-alarm-exists.png`|Runtime monitoring and edge|Contains CloudWatch alarm and dashboard proof.|
|`cloudwatch-dashboard-exists.png`|Runtime monitoring and edge|Contains CloudWatch alarm and dashboard proof.|
|`waf-attached-to-alb.png`|Runtime monitoring and edge|`aws wafv2 get-web-acl-for-resource` returns real `WebACLName` and `WebACLArn`, proving WAF is attached to the ALB.|

\---

## DNS and HTTPS

Official checks:

* Hosted zone exists
* App record exists
* Certificate is `ISSUED`
* HTTPS works for the app hostname

|Screenshot file|Section|What it verifies|
|-|-|-|
|`zone-record-cert-and-https-success.png`|DNS and HTTPS|Hosted zone, app alias record, ACM `ISSUED`, and `curl -I https://app.arcanum-base.click` returns `200 OK`.|
|`app-domain-cert-and-https-200.png`|DNS and HTTPS|ACM status `ISSUED`, HTTPS `200 OK`, and app alias points to ALB DNS name.|

\---

## Access logging

Official checks:

* Apex record exists
* ALB access logging is enabled
* Traffic is generated
* ALB access logs arrive in S3

|Screenshot file|Section|What it verifies|
|-|-|-|
|`apex-alias-record-to-alb.png`|Access logging|Apex `arcanum-base.click.` alias A record points to the ALB.|
|`alb-access-logging-enabled.png`|Access logging|`access\_logs.s3.enabled = true`, bucket name, and prefix are shown.|
|`traffic-generated-and-alb-logs-arrived.png`|Access logging|Traffic generated to apex and app domains; Terraform output gives logs bucket; `aws s3 ls ... --recursive` shows ALB access log objects in S3.|

\---

## WAF logging

Official checks:

* WAF logging is enabled
* Traffic is generated
* WAF logs appear in CloudWatch / S3 / Firehose

|Screenshot file|Section|What it verifies|
|-|-|-|
|`waf-logging-configuration-enabled.png`|WAF logging|`aws wafv2 get-logging-configuration` returns the Web ACL ARN and log destination CloudWatch log group.|
|`waf-log-stream-exists.png`|WAF logging|WAF CloudWatch log stream exists.|
|`waf-log-events-present.png`|WAF logging|`aws logs filter-log-events` returns real WAF events.|

\---

## Supplemental incident automation

|Screenshot file|Section|What it verifies|
|-|-|-|
|`supp-incident-report-from-s3-part1.png`|Supplemental incident automation|Generated incident report pulled from S3; shows executive summary, timeline, blast radius, and collected evidence.|
|`supp-incident-report-from-s3-part2.png`|Supplemental incident automation|Middle section of the incident report: app logs, WAF logs, config sources, root cause, resolution, and preventive actions.|
|`supp-lambda-invoke-generated-report.png`|Supplemental incident automation|`aws lambda invoke` succeeds and report objects appear in S3.|
|`supp-alarm-triggered-lambda-log-tail.png`|Supplemental incident automation|Manual alarm trigger, report objects in S3, and Lambda log tail show the end-to-end incident pipeline ran.|

\---

