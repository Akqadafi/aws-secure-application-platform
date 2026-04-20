# Architecture

## Purpose

This project demonstrates a secure AWS application pattern in which an EC2-hosted application retrieves database credentials from AWS Secrets Manager through an IAM instance role and connects to a private RDS database. The design emphasizes least privilege, private data services, and evidence-driven verification.

## Business Problem

Many entry-level cloud builds hardcode database credentials into application code, expose databases publicly, or rely on broad IAM permissions. This project addresses those risks by showing a safer pattern for hosting an application that needs database access without embedding secrets in source control or opening the database to the internet.

## High-Level Design

The architecture consists of:

- **Amazon EC2** running the application
- **IAM instance profile / role** attached to the EC2 instance
- **AWS Secrets Manager** storing database connection material
- **Amazon RDS** deployed as a private database service
- **Security groups** restricting traffic so the application tier can reach the database tier without exposing the database publicly
- **Validation scripts** that prove the role, secret, and network controls are configured correctly

## Request and Credential Flow

1. A user reaches the application endpoint hosted on the EC2 instance.
2. The application needs database connectivity.
3. Instead of reading static credentials from code or a local file, the EC2 instance uses its attached IAM role.
4. The role calls AWS Secrets Manager to retrieve the current database secret.
5. The application uses the secret to connect to the RDS endpoint on the database port.
6. The RDS security group only allows traffic from the EC2 security group, limiting database access to the application tier.

## Trust Boundaries

### Public Application Boundary
The application host may expose a public endpoint for demonstration or testing, but that exposure is limited to the application tier only.

### Credential Boundary
Credentials are stored in AWS Secrets Manager and accessed through temporary role-based permissions rather than embedded into code or long-lived local configuration.

### Database Boundary
The database is kept private. It is not intended to be internet-facing, and traffic is restricted to approved sources through security groups.

## Core Components

### Compute Layer
The EC2 instance provides the runtime environment for the application and is the principal that reads the secret.

### Identity Layer
The IAM role attached to the instance allows access to the secret without storing AWS keys on disk.

### Secret Management Layer
Secrets Manager acts as the system of record for database credentials and related connection values.

### Data Layer
RDS hosts the application data and accepts traffic only from the application tier.

### Verification Layer
Gate or verification scripts validate that the role, secret, and private-database assumptions are actually true, not just intended in code.

## Terraform Structure

A production-style layout for this project should look like this:

```text
.
├── modules/
│   ├── app_ec2/
│   ├── iam/
│   ├── secrets/
│   ├── database/
│   └── networking/
├── environments/
│   ├── dev/
│   └── prod/
├── scripts/
├── docs/
├── diagrams/
├── evidence/
└── README.md
```

## Enterprise Characteristics

This project becomes portfolio-ready when it clearly demonstrates:

- role-based secret retrieval instead of static credentials
- private RDS deployment
- security-group-to-security-group database access
- validation artifacts that prove the controls work
- repeatable Terraform deployment and teardown

## Suggested Diagram Notes

The architecture diagram should show:

- user to application flow
- EC2 to Secrets Manager access
- EC2 to RDS private connectivity
- IAM role attached to EC2
- RDS marked private / non-public
- trust boundary between public app access and private data services

## Outcome

The result is a practical, security-first AWS application pattern that is much closer to real cloud engineering work than a basic demo stack. It demonstrates not only deployment, but also safe credential handling and verification discipline.
