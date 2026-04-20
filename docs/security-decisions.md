# Security Decisions

## Overview

This project was designed to demonstrate a more secure application pattern than the common beginner approach of hardcoding database credentials or exposing the database directly. The following decisions were made intentionally to reduce risk and improve operational discipline.

## 1. IAM Role Instead of Static AWS Credentials

**Decision:** Use an IAM instance profile attached to the EC2 instance rather than storing AWS access keys on the server.

**Why:** Static credentials create unnecessary risk. They can be leaked through source control, shell history, copied files, or screenshots.

**Benefit:**
- no hardcoded AWS keys
- temporary credentials issued automatically by AWS
- easier rotation and cleaner operational model

## 2. Secrets Manager Instead of Local Credential Files

**Decision:** Store database credentials in AWS Secrets Manager.

**Why:** Application credentials should not live in the repository, userdata in plain text, or ad hoc files on the instance.

**Benefit:**
- central storage for sensitive values
- cleaner separation between infrastructure and secret material
- easier future rotation strategy
- more realistic enterprise pattern

## 3. Private RDS Instead of Public Database Exposure

**Decision:** Keep the database non-public.

**Why:** Databases should rarely be internet-facing. Public exposure increases attack surface and is unnecessary when the application already runs inside AWS.

**Benefit:**
- smaller blast radius
- reduced internet exposure
- aligns with common production network design

## 4. Security-Group-to-Security-Group Access

**Decision:** Allow database access from the application security group rather than from broad IP ranges.

**Why:** Referencing the application security group is tighter and more maintainable than allowing large CIDR ranges or public addresses.

**Benefit:**
- more precise inbound control
- easier to reason about allowed traffic
- better least-privilege networking

## 5. Verification as a Security Control

**Decision:** Treat validation scripts as part of the security design.

**Why:** A secure architecture should be verifiable. It is not enough to define intent in Terraform if there is no proof that the final deployed state matches the design.

**Benefit:**
- faster grading and auditing
- easier troubleshooting
- stronger portfolio evidence
- less guesswork when debugging permissions and networking

## 6. Secret Read Proven from Inside EC2

**Decision:** Prove secret access from the instance itself, not just from the workstation.

**Why:** Role attachment and IAM policy existence do not prove that the application host can actually assume the role and read the secret at runtime.

**Benefit:**
- confirms the runtime path works
- distinguishes design intent from actual function
- better demonstration of cloud troubleshooting maturity

## 7. Prefer Least Privilege for Secret Access

**Decision:** Scope secret access as narrowly as practical.

**Why:** A broad wildcard policy is easy for a lab, but a more professional build should target only the required secret or a tightly controlled naming pattern.

**Benefit:**
- reduces unintended access
- aligns with enterprise IAM practice
- improves the credibility of the repo

## 8. Rotation Awareness

**Decision:** Treat secret rotation as an enhancement path even if it is not enabled in the base build.

**Why:** Rotation is valuable, but it often depends on the project scope and secret type. Even when strict rotation is not enabled, documenting the gap shows architectural awareness.

**Benefit:**
- shows security maturity
- creates a clear roadmap for improvement
- makes the repository more honest and more credible

## Residual Risks and Future Improvements

Areas to improve in a more advanced version:

- automatic secret rotation where applicable
- private application tier behind a load balancer instead of direct EC2 exposure
- SSM Session Manager as the default admin path instead of SSH
- CloudWatch logging and alarms for application and secret access failures
- KMS customer-managed keys for more explicit encryption control
- tighter IAM resource scoping and condition keys

## Final Position

The project’s core security posture is built around three ideas:

1. **Do not store secrets in code.**
2. **Do not expose the database publicly.**
3. **Do not assume security controls work without proving them.**

That combination is what makes this project stronger than a typical classroom deployment.
