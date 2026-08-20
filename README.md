# AWS Secure Application Platform

A Terraform-based AWS application platform that combines private application/data access, secure ingress, operational visibility, and incident automation in a single regional deployment.

## Overview

`aws-secure-application-platform` is a portfolio project built around a secure, VPC-backed web application stack in **Tokyo (`ap-northeast-1`)**. It demonstrates how to deploy a private application tier and private database tier while still exposing a controlled public entry point through DNS, HTTPS, an Application Load Balancer, and a regional WAF.

This project goes beyond simple provisioning. In addition to networking, compute, and database infrastructure, it includes:

- IAM-based secret access
- VPC endpoints for private operations
- CloudWatch logs, alarms, and dashboards
- ALB access logging
- WAF logging
- incident reporting automation using Lambda, S3, SNS, and Bedrock-assisted report generation

The result is a more realistic cloud engineering project: not just infrastructure deployment, but also verification, observability, and operational response.

## Core Platform Capabilities

This repository is organized around four platform capabilities:

### 1. Identity and Data Access

Focuses on secure runtime access between the application and the database.

Includes:
- IAM instance profile for EC2
- least-privilege IAM policies
- AWS Secrets Manager for database credentials
- SSM Parameter Store for database metadata
- private RDS MySQL
- security-group-to-security-group database access
- VPC endpoints for SSM, Secrets Manager, CloudWatch Logs, and S3

### 2. Ingress and Edge Security

Focuses on controlled public access to the application.

Includes:
- Route 53 DNS records
- ACM-backed HTTPS
- Application Load Balancer
- regional AWS WAF
- ALB access logging
- WAF logging

### 3. Observability and Operations

Focuses on validating, monitoring, and operating the platform.

Includes:
- CloudWatch log groups
- CloudWatch alarms
- CloudWatch dashboard
- verification scripts
- operational checks for connectivity, secrets, alarms, and runtime readiness

### 4. Incident Automation

Focuses on turning monitoring signals into structured operational artifacts.

Includes:
- SNS notifications
- incident-reporter Lambda
- S3 report bucket
- Bedrock-assisted incident reporting templates and workflows
- logs-insights runbooks and troubleshooting documentation

## What This Project Builds

At a high level, this project provisions:

- a custom VPC with public and private subnets
- an Application Load Balancer
- a private EC2 application instance
- a private RDS MySQL database
- AWS Secrets Manager for DB credentials
- SSM Parameter Store for endpoint and DB metadata
- IAM least-privilege policies for the EC2 role
- VPC endpoints for SSM, Secrets Manager, CloudWatch Logs, and S3
- CloudWatch alarms, dashboard, and log group
- a regional AWS WAF
- Route 53 records for:
  - `arcanum-base.click`
  - `app.arcanum-base.click`
- an incident-reporter Lambda
- an encrypted S3 reports bucket
- SNS-based incident notifications

## Architecture Summary

This project uses a **public-entry / private-workload** architecture.

- **Route 53** resolves the public domains.
- **ACM** provides HTTPS certificates.
- **The ALB** acts as the application ingress point.
- **AWS WAF** adds request filtering and logging.
- **The EC2 application instance** runs privately and does not rely on broad public access.
- **The RDS database** is private and is not intended to be publicly reachable.
- **Secrets Manager** stores DB credentials, which are retrieved at runtime using the EC2 instance role.
- **VPC endpoints** support operating the instance from private subnets without depending on open internet paths for core AWS services.

This design demonstrates a layered approach:

- public traffic is controlled at the ingress layer
- workloads stay private
- secrets are not hard-coded
- operations are observable
- incidents can be investigated and documented systematically

## Architecture Diagram

[![Secure Application Platform Architecture](./diagrams/secure-application-platform-architecture.png)](./diagrams/secure-application-platform-architecture.png)

## Terraform Design

The infrastructure is organized into focused modules:

- `network`
- `security`
- `iam`
- `database`
- `app_ec2`
- `endpoints`
- `monitoring`
- `incident_reporter`

This modular design makes the platform easier to reason about, verify, and extend.

## Validation and Evidence

This repository includes evidence that the platform was not just defined in Terraform, but actually validated.

### Identity and Data Access Validation

Verification artifacts demonstrate that:

- the application secret exists
- the EC2 instance has an IAM instance profile attached
- the instance profile resolves to the intended IAM role
- the role has Secrets Manager-related access
- the RDS instance exists
- the database is not publicly accessible
- the EC2 and RDS resources are in the same VPC
- the database is reachable through security-group-to-security-group rules

### Ingress and Edge Security Validation

Evidence shows that:

- DNS records resolve correctly
- HTTPS is working for the public domains
- the ALB is active and serving traffic
- WAF is attached
- WAF logging is enabled
- ALB access logging is enabled
- ALB log files are actually arriving in S3

### Operations Validation

Operational artifacts show:

- CloudWatch log groups exist
- alarms are configured
- dashboards are present
- runtime verification scripts pass
- application and database dependencies can be checked systematically

### Incident Automation Validation

Incident-response artifacts show:

- structured incident IDs
- report generation results
- Lambda-based report generation
- S3-stored incident artifacts
- runbooks and templates for investigation and postmortem workflows

## Repository Structure

```text
.
├── README.md
├── CHANGELOG.md
├── main.tf
├── providers.tf
├── variables.tf
├── outputs.tf
├── versions.tf
├── artifacts/
├── diagrams/
├── docs/
│   ├── architecture.md
│   ├── security-decisions.md
│   ├── verification-guide.md
│   ├── troubleshooting.md
│   ├── cost-and-cleanup.md
│   ├── security-artifact-handling.md
│   ├── incidents/
│   ├── runbooks/
│   └── templates/
├── evidence/
│   ├── identity-and-data-access/
│   ├── ingress-and-edge-security/
│   ├── observability-and-operations/
│   ├── incident-automation/
│   └── screenshots/
├── examples/
├── modules/
└── scripts/
```

## Why This Project Matters

This project demonstrates several cloud and DevOps skills in one coherent platform:

- translating architecture into reusable Terraform modules
- deploying a private application and database pattern
- using IAM roles instead of static credentials
- operating workloads in private subnets with VPC endpoints
- exposing the application through DNS, HTTPS, ALB, and WAF
- building visibility through logs, alarms, dashboards, and access logging
- documenting and automating incident response

More importantly, it shows a progression from infrastructure creation to platform operation. That makes it stronger as a portfolio project than a simple app deployment.

## Documentation

Supporting documentation lives under `docs/`.

Recommended reading order:

1. `docs/architecture.md`
2. `docs/security-decisions.md`
3. `docs/verification-guide.md`
4. `docs/troubleshooting.md`
5. `docs/cost-and-cleanup.md`

## Notes

This repository is intended as a portfolio-grade engineering project, not a classroom submission archive. Public-facing naming, documentation, evidence, and structure have been organized around platform capabilities rather than assignment sections.

## Author

**Ahmad Qadafi**

Cloud / DevOps portfolio project focused on secure application delivery, private infrastructure patterns, and operational readiness.
