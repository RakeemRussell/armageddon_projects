# AWS Three-Tier App Labs (Terraform)

A Flask notes app on EC2 with a private RDS MySQL database, built in Terraform and hardened one lab at a time: secrets, monitoring, incident response, private networking, then a public load balancer with TLS and WAF.

**What this shows:** I build AWS infrastructure as code, lock it down with IAM roles, private subnets, VPC endpoints and WAF, and troubleshoot it when it breaks. Every lab has a troubleshooting log written while I worked.

## Labs

| Folder | What it adds |
|---|---|
| `1-lab/1a-lab` | Custom VPC, public EC2 running Flask, private RDS MySQL, credentials pulled from Secrets Manager through an EC2 IAM role |
| `1-lab/1b-lab` | Parameter Store values, CloudWatch Logs, a log metric filter and alarm for database connection failures |
| `1-lab/1b-ir` | Incident response: three failure alarms, SNS email alerts, a runbook, and a write-up of an injected outage |
| `1-lab/1c_bonus_a` | Private app server with no public IP: VPC interface endpoints (SSM, Secrets Manager, CloudWatch Logs, KMS, CodeArtifact), an S3 gateway endpoint, and access through SSM Session Manager instead of SSH |
| `1-lab/1c_bonus_b` | Public ALB with an ACM certificate on 443, HTTP to HTTPS redirect, AWS WAF managed rules, a CloudWatch dashboard and an SNS alarm on ALB 5xx errors |
| `2-lab/2a-lab` | CloudFront as the only public entry (origin cloaking with a secret header and the CloudFront prefix list), WAF moved to CloudFront |
| `2-lab/2b-lab` | CloudFront cache, origin-request and response-headers policies, with separate `/static/*` and `/api/*` behaviors |

Lab 2a and 2b Terraform is complete but not deployed: AWS blocks new CloudFront distributions on new accounts, and AWS Support declined my request for now. The error and timeline are in `2-lab/2a-lab/docs/cloudfront-deployment-blocker.md`.

## Architecture (Lab 1c Bonus-B)

```text
Internet -> ALB (HTTPS 443, ACM certificate, WAF) -> private EC2 (Flask) -> RDS MySQL (private subnet)
Private EC2 -> VPC endpoints -> SSM, Secrets Manager, CloudWatch Logs, KMS, CodeArtifact, S3
ALB 5xx alarm -> SNS -> email
```

**Services:** VPC, EC2, RDS MySQL, IAM roles and instance profiles, Secrets Manager, Parameter Store, CloudWatch Logs, metrics, alarms and dashboards, SNS, VPC endpoints, SSM Session Manager, CodeArtifact, ALB, ACM, Route 53, AWS WAF, CloudFront.

**App:** Python, Flask, boto3, PyMySQL on Amazon Linux, installed by EC2 user data (Terraform `templatefile()`) and run as a systemd service.

## Deploy

```bash
cd 1-lab/1c_bonus_b/terraform
terraform init
terraform validate
terraform plan
terraform apply
```

Bonus-B and Lab 2 need a domain you control in Route 53 for the ACM certificates. Settings are in `18-variables.tf`. Remove everything with `terraform destroy`.

## Validate

```bash
aws elbv2 describe-load-balancers --names <alb-name> --query "LoadBalancers[0].State.Code"
aws elbv2 describe-target-health --target-group-arn <target-group-arn>
curl -I https://<your-domain>/list
```

App endpoints: `/init` creates the table, `/add?note=hello` inserts a note, `/list` shows notes. Each lab's `docs/` folder has the full verification steps with expected and actual results.

## Security

- No AWS access keys on any instance. EC2 uses an IAM role, and its policy reaches only the one secret it needs.
- RDS sits in a private subnet. Only the app's security group can reach port 3306.
- From Bonus-A on, the app server has no public IP. Admin access goes through SSM Session Manager, and AWS API calls stay inside the VPC through endpoints.
- `.gitignore` keeps state files, `.tfvars`, keys and credentials out of the repo.

## Troubleshooting and lessons learned

Each lab's `docs/` folder holds a troubleshooting log. A few examples:

- **Lab 1b-ir:** traced a two-hour outage to credential drift between Secrets Manager and RDS, after ruling out each network cause. Pairing `tail` with `date -u` showed whether a log line was current.
- **Bonus-A:** fixed an `AccessDeniedException` on first boot (an IAM race) with an explicit `depends_on`, and learned that interface endpoint private DNS applies to the whole VPC.
- **Lab 1a:** debugged HTTP 500 errors with `systemctl` and `journalctl` before changing any infrastructure.
- **Lab 2a:** ACM certificates stuck in `PENDING_VALIDATION` because the registrar had suspended the domain.
