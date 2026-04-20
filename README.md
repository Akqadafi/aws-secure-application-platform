# Lab 1 README — arcanum Private App Foundation

## Overview

Lab 1 is the foundational **single-region private application stack** for the broader `arcanum` project. It deploys a VPC-backed web application in **Tokyo (`ap-northeast-1`)** with a private EC2 application tier, a private RDS MySQL database, IAM-based secret access, ALB + Route 53 ingress, monitoring, a regional WAF, and an incident-reporting workflow. The lab is important because it establishes the baseline security and operations model that later labs harden and extend. fileciteturn10file1 fileciteturn10file3

## What this lab builds

At a high level, Lab 1 provisions:

* a custom VPC with **public and private subnets**
* an **Application Load Balancer**
* one **EC2 application instance**
* one **RDS MySQL instance**
* **Secrets Manager** for database credentials
* **SSM Parameter Store** for endpoint / DB metadata
* **IAM least-privilege policies** for the EC2 role
* **VPC endpoints** for SSM, Secrets Manager, CloudWatch Logs, and S3 access from private subnets
* **CloudWatch alarms, dashboard, and log group**
* a **regional WAF**
* **Route 53** records for `arcanum-base.click` and `app.arcanum-base.click`
* an **incident-reporter Lambda** with an encrypted S3 reports bucket and SNS notifications. fileciteturn10file3

The Terraform state shows the lab is organized into focused modules: `network`, `security`, `iam`, `database`, `app\_ec2`, `endpoints`, `monitoring`, and an optional `incident\_reporter` module. The state also shows concrete resources such as `aws\_instance`, `aws\_db\_instance`, `aws\_lb`, `aws\_wafv2\_web\_acl`, six `aws\_vpc\_endpoint` resources, CloudWatch alarms, and the Lambda incident pipeline. fileciteturn10file3

## Architecture summary

This lab uses a **public-entry / private-workload** pattern. Route 53 points the public names to the ALB, while the application instance itself has no public IP in the captured outputs. The database is private, and secrets are not baked into the instance. Instead, the app tier is expected to retrieve DB credentials from Secrets Manager via its IAM role. The stack also includes interface endpoints for `ssm`, `ssmmessages`, `ec2messages`, `logs`, and `secretsmanager`, plus an S3 gateway endpoint, which supports operating the instance from private subnets without relying on broad public access. fileciteturn10file1 fileciteturn10file3

The DNS and ingress side are also clear from the supplied evidence. Terraform outputs expose:

* `https://arcanum-base.click`
* `https://app.arcanum-base.click`
* ALB ARN / DNS
* Route 53 hosted zone ID
* the private route table and subnet IDs. fileciteturn10file1 fileciteturn10file3

## Why this lab matters

This lab demonstrates the baseline skills expected of a cloud / DevOps engineer:

* translating architecture into Terraform modules
* deploying a **private application + database** pattern
* using IAM roles instead of hard-coded credentials
* wiring operational visibility with logs, alarms, and dashboards
* exposing the application cleanly with ALB + Route 53
* adding layered controls such as WAF, incident reporting, and access logging. fileciteturn10file3

It is also the launch point for later hardening and audit work. Lab 2 builds on this foundation to explore caching and CloudFront behavior, while Lab 3 extends the design into cross-region runtime and audit-ready controls. That means Lab 1 is the “core platform” layer of the portfolio rather than a throwaway exercise.

## Key validation evidence

### Secrets and IAM path

The verification output for Lab 1A shows that:

* the secret `lab1a/rds/mysql` exists
* the EC2 instance has an IAM instance profile
* the instance profile resolves to role `arcanum-ec2-role01`
* the role has Secrets Manager-related policy attached
* no wildcard principal was detected in the secret resource policy. fileciteturn10file6

That is strong proof for the intended security model: the app is supposed to authenticate to AWS as an EC2 role and fetch its DB secret at runtime, rather than embedding credentials in Terraform or AMI data. fileciteturn10file6

One important nuance: the JSON gate result shows `overall\_passed: false` with `exit\_code: 2`, while the human-readable verifier explains that the automated checks passed and the remaining EC2-side checks still needed to be run from inside the instance. In other words, the verification was **partially automated and partially interactive**, and the remaining steps were explicitly documented rather than silently skipped. fileciteturn10file5 fileciteturn10file6

### Network / app outputs

The captured Terraform outputs show:

* ALB, listener, target group, and Route 53 data
* EC2 instance metadata
* RDS endpoint and identifier
* secret name / ARN
* VPC endpoint IDs
* CloudWatch log group and SNS topic
* VPC, subnets, route table, and security-group IDs. fileciteturn10file1 fileciteturn10file3

That makes the lab easy to audit because the core infrastructure identifiers are emitted cleanly from Terraform rather than hidden inside state only.

### ALB access logging

The `Bonus B D output` shows that Terraform created an S3 bucket for ALB access logs, attached a bucket policy and public-access block, and modified the ALB in place. The ALB attributes output then shows:

* `access\_logs.s3.enabled = true`
* bucket = `arcanum-alb-logs-20260307194018133000000001`
* prefix = `alb-access-logs`. fileciteturn10file1

A follow-up S3 listing shows real `.log.gz` objects landing under the expected `alb-access-logs/AWSLogs/.../elasticloadbalancing/` path, which is strong operational proof that logging was not just configured but actually working. fileciteturn10file1

### Apex Route 53 alias

The same apply output shows Terraform creating `aws\_route53\_record.arcanum\_apex\_alias01`. A later Route 53 query confirms that `arcanum-base.click` has an **A alias** pointing to the ALB DNS name. That is a clean proof of custom-domain ingress for the base domain, not only the app subdomain. fileciteturn10file1 fileciteturn10file9

## Monitoring and incident response

This lab goes beyond simple provisioning by including a real monitoring layer:

* CloudWatch dashboard
* CloudWatch log group `/aws/ec2/arcanum-rds-app`
* CloudWatch alarms for ALB 5xx and DB issues
* SNS topic / subscription for incident notifications
* an incident-reporter Lambda, report bucket, and “report ready” topic. fileciteturn10file3

The uploaded incident JSON also shows a more mature workflow than a basic class lab. It includes:

* a structured incident ID
* SSM parameter lookups for DB endpoint / name / port
* secret metadata references
* log queries for app errors
* WAF action summaries and WAF block queries. fileciteturn10file12

That makes this lab especially good for a portfolio because it shows not just provisioning, but also **how you planned to investigate and respond to failures**.

## 

