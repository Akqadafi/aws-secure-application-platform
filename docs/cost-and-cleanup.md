# Cost and Cleanup

## Overview

This project is relatively small, but it still contains AWS services that incur real cost. The main cost drivers are the running compute instance, the managed database, attached storage, and any supporting network resources.

## Main Cost Drivers

### Amazon EC2
Charges accrue while the instance is running. Additional costs may come from attached EBS volumes and data transfer.

### Amazon RDS
RDS is usually the largest cost in this project because it is a managed database service billed by instance size, storage, backup retention, and sometimes I/O characteristics.

### EBS Storage
Root and data volumes continue to cost money while allocated, even if the instance is stopped.

### Secrets Manager
Secrets Manager is not usually the largest cost, but each stored secret has an ongoing monthly charge.

### Networking and Elastic IPs
If an Elastic IP or other public network resource is allocated and left unused, it can create avoidable charges.

## Cost-Control Practices

To keep the project portfolio-friendly without overspending:

- destroy the environment after capturing verification evidence
- avoid running the RDS instance longer than needed
- remove unused snapshots if they are not part of your retention plan
- use the smallest practical instance classes for demos
- document estimated cost drivers in the repo so reviewers see operational awareness

## Recommended Cleanup Order

1. Save final evidence and Terraform outputs.
2. Confirm no secrets or account-specific values need to be preserved locally.
3. Run Terraform destroy from the correct environment directory.
4. Verify the EC2 instance is terminated.
5. Verify the RDS instance is deleted.
6. Check for leftover security groups, snapshots, Elastic IPs, and Secrets Manager entries.
7. Confirm there are no orphaned log groups or volumes.

## Example Cleanup Workflow

```bash
terraform plan -destroy
terraform destroy
```

If you use multiple modules or environment folders, destroy from the same path that created the resources.

## Manual Cleanup Checklist

After destroy, verify in the console that these are gone or intentionally retained:

- EC2 instance
- IAM instance profile created solely for the project
- RDS instance
- DB subnet group if project-specific
- security groups
- Secrets Manager secret if it is not reused
- EBS volumes and snapshots
- CloudWatch log groups if created for the project

## Safety Notes

Before deleting:

- confirm no other project depends on the same secret
- export or document any final endpoint values you want to keep in the repo
- never delete shared IAM roles or shared networking by mistake
- review state carefully if you manually imported resources

## Portfolio Note

Including a cleanup guide signals that you understand cloud work is not only about provisioning, but also about lifecycle control and cost discipline. That matters in real engineering environments.
