# terraform.tfvars.example

```hcl
my\\\\\\\_ip\\\\\\\_cidr                  = "YOUR\\\\\\\_PUBLIC\\\\\\\_IP/32"
db\\\\\\\_password                 = "REPLACE\\\\\\\_WITH\\\\\\\_SECRET\\\\\\\_MANAGER\\\\\\\_OR\\\\\\\_ENV\\\\\\\_VAR"
sns\\\\\\\_email\\\\\\\_endpoint          = "you@example.com"
project\\\\\\\_name                = "secure-app"
manage\\\\\\\_route53\\\\\\\_in\\\\\\\_terraform = false
route53\\\\\\\_hosted\\\\\\\_zone\\\\\\\_id      = "ZXXXXXXXXXXXXXXX"
route53\\\\\\\_zone\\\\\\\_name           = "example.com"
domain\\\\\\\_name                 = "example.com"
```

## Notes

* Do **not** commit real passwords.
* Prefer storing database credentials in **AWS Secrets Manager** instead of in `terraform.tfvars`.
* Keep a separate `terraform.tfvars.example` in the repo and ignore the real `terraform.tfvars`.
* Replace domain and Route 53 values with your own environment-specific settings.

