# Verification Guide

## Goal

This guide explains how to verify that the secure application platform is configured correctly. The key controls being tested are:

- the EC2 instance has the expected IAM role
- the application can access the required secret through AWS Secrets Manager
- the RDS instance is not publicly accessible
- the database accepts traffic only from the approved security group path

## Evidence Categories

A strong submission or portfolio repo should include:

- command output from verification scripts
- JSON output artifacts
- selected screenshots from the AWS Console
- a short screenshot index explaining what each image proves

## Core Checks

## 1. Workstation-Side IAM and Secret Validation

Run the secret and role gate from your workstation to verify the deployment metadata.

Example:

```bash
chmod +x gate_secrets_and_role.sh
REGION=us-east-1 INSTANCE_ID=i-xxxxxxxxxxxxxxxxx SECRET_ID=my-db-secret ./gate_secrets_and_role.sh
```

This should verify:

- the EC2 instance exists
- the instance profile is attached
- the profile resolves to an IAM role
- the secret exists
- the role has the expected secret access path

## 2. Inside-EC2 Secret Read Validation

From inside the EC2 instance, verify that the runtime role can actually describe and read the secret.

Example:

```bash
CHECK_SECRET_VALUE_READ=true REGION=us-east-1 INSTANCE_ID=i-xxxxxxxxxxxxxxxxx SECRET_ID=my-db-secret ./gate_secrets_and_role.sh
```

You may also validate directly with AWS CLI commands such as:

```bash
aws sts get-caller-identity
aws secretsmanager describe-secret --secret-id my-db-secret
aws secretsmanager get-secret-value --secret-id my-db-secret
```

This step is important because it proves the application host can use the secret at runtime.

## 3. RDS Network and Exposure Validation

Run the network and database gate from the workstation.

```bash
chmod +x gate_network_db.sh
REGION=us-east-1 INSTANCE_ID=i-xxxxxxxxxxxxxxxxx DB_ID=mydb01 ./gate_network_db.sh
```

This should verify:

- the RDS instance exists
- the database is not public
- the EC2 and RDS resources are in the correct network relationship
- the RDS security group allows inbound access from the EC2 security group on the required port

If port discovery fails, override it explicitly:

```bash
DB_PORT=3306 REGION=us-east-1 INSTANCE_ID=i-xxxxxxxxxxxxxxxxx DB_ID=mydb01 ./gate_network_db.sh
```

## 4. Combined Verification

You can also run the all-in-one wrapper.

```bash
chmod +x run_all_gates.sh
REGION=us-east-1 INSTANCE_ID=i-xxxxxxxxxxxxxxxxx SECRET_ID=my-db-secret DB_ID=mydb01 ./run_all_gates.sh
```

A successful run should produce output artifacts such as:

- `gate_secrets_and_role.json`
- `gate_network_db.json`
- `gate_result.json`

## 5. Application-Level Sanity Checks

In addition to the infrastructure gates, verify that the application can perform a real database-backed operation.

Examples:

- initialize schema
- add a record
- list records

This is useful because it proves the secret retrieval and database connectivity path works end to end.

## Suggested Evidence Set

For a strong portfolio repo, keep:

1. workstation-side IAM and secret verification
2. inside-EC2 secret-read proof
3. database/network gate success
4. combined output showing all gates passed
5. selected console screenshots for IAM role attachment and RDS security-group ingress

## Common Success Criteria

A build can be considered validated when:

- the role exists and is attached
- the secret exists
- the EC2 instance can read the secret
- the database is not publicly accessible
- SG-to-SG access is configured correctly
- end-to-end app behavior succeeds

## Notes for Portfolio Use

If you used a wrapper script or equivalent verifier, document that clearly in the repo. Hiring managers care more about what was proven than whether the file names match a classroom handout exactly.
