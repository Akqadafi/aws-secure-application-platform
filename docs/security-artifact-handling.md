# sensitive-artifacts-do-not-commit.md

These original files should **not** be committed to a public repository in raw form:

- `terraform.tfvars`
- `tfplan`
- `plan.json`
- `plan.txt`
- `terraform.tfstate`
- raw `session.log`

## Why

These files can expose:

- real passwords
- secret names
- account IDs
- ARNs
- hosted zone IDs
- instance IDs
- subnet IDs
- endpoint URLs
- email addresses
- internal troubleshooting details

## Public-repo replacement pattern

Use these sanitized replacements instead:

- `terraform.tfvars.example`
- `verify_secrets_and_iam.sample.json`
- `verify_output.sample.md`
- `verify_lab1b_operations.sample.json`
- `verify_bonus_g.sample.json`
- `session-log-summary.md`
