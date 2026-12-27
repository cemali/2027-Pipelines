# Control matrix

> **Demo for learning.** It maps this pipeline to NIST SP 800-53 controls. It is not certified, assessed or authorized, and holds no federal data.

A control matrix answers three questions for each security control: what does it ask for, what do we do about it, and how can we prove it?

## The words, in one line each

| Word | Meaning |
|---|---|
| **FISMA** | The US law that makes federal agencies, and contractors running systems for them, protect those systems |
| **NIST SP 800-53** | The catalog of security controls that they choose from |
| **Baseline** | The starting set of controls for a system: Low (149), Moderate (287) or High (370), by how much harm a failure would do |
| **FedRAMP** | The program that certifies cloud services for use by agencies |
| **ATO** | Authority to operate: an agency official accepts the remaining risk in writing and lets the system run |
| **SSP** | System security plan: what the system is, and how it meets each control. [Sample](sample-ssp.md) |
| **POA&M** | Plan of action and milestones: the known weaknesses, and when each will be fixed. [Sample](sample-poam.md) |

A pipeline can't "be FISMA compliant". Only a whole system, with its people and procedures, can be authorized. A pipeline can enforce some controls and produce evidence for them. That is what this one does.

## The matrix

L, M and H are the baselines that include the control. Every row is partial: each control also needs written policy, named people or review that a pipeline can't supply.

### Build and test

| Control | In plain words | What the pipeline does | Evidence | Still missing |
|---|---|---|---|---|
| **SA-11** Developer testing (M, H) | Test for security while you build, keep the results, fix what you find | Semgrep reads the code, which is SA-11(1). ZAP attacks the running app, which is SA-11(8). Findings block | `check-sast` and `zap-report` files of the run | A written test plan |
| **RA-5** Vulnerability scanning (L, M, H) | Look for known weaknesses, regularly | npm audit and Trivy on every push | `check-audit`, `check-scan` and `check-image` | A scan of what is *already running*. A new flaw is found only at the next push |
| **SI-2** Flaw remediation (L, M, H) | Fix flaws within a set time | Dependabot proposes fixes, and each one has to pass every check | Dependabot pull requests | A deadline, such as "high within 30 days" |
| **SR-3** Supply chain (L, M, H) | Protect yourself from tampered parts | Actions pinned by SHA, images by digest, tools by checksum. New releases wait 7 days | `check-policy`, `policy/workflows` | A written supply chain plan |
| **SI-7** Integrity (M, H) | Notice if software was changed | Every environment runs the image by digest, and tags can't be overwritten | Digest in the plan, ECR settings | Signed images |
| **CM-8** Inventory (L, M, H) | Know what the system is made of | A component list (SBOM) for each image | `sbom-<version>` | An inventory of the AWS resources |

### Change

| Control | In plain words | What the pipeline does | Evidence | Still missing |
|---|---|---|---|---|
| **CM-2** Baseline (L, M, H) | Have one approved description of the system | Everything is Terraform code in git. A weekly check reports drift | Git history, "Drift in" issues | A scheduled review of the baseline |
| **CM-3** Change control (M, H) | Review, approve and record every change | Pull request with a plan summary. Only the saved plan is applied | Pull requests, run pages | Someone other than the author approving, if you work alone |
| **CM-5** Who may change it (L, M, H) | Limit who can change the system | Only jobs in a GitHub environment can use its deploy role. Prod can require an approval | GitHub environment settings, `infra/bootstrap` | The branch and environment rules are set by hand (README, step 4) |
| **CM-6** Settings (L, M, H) | Choose safe settings and enforce them | Conftest refuses plans that break the rules, such as extra public ports | `policy/terraform`, plan job log | A recognized benchmark, such as CIS |
| **CP-10** Recovery (L, M, H) | Get back to a known good state | Blue/green rollback, by itself or by button | Release job log | Recovery from losing a region or the account, and a target time |

### Access and protection

| Control | In plain words | What the pipeline does | Evidence | Still missing |
|---|---|---|---|---|
| **IA-5** Credentials (L, M, H) | Protect and renew keys and passwords | OIDC gives each job a short-lived AWS sign-in. No AWS keys are stored. Gitleaks looks for leaked ones | `infra/bootstrap/main.tf`, `check-scan` | Rules for the people who sign in to GitHub and AWS, such as MFA |
| **AC-6** Least privilege (M, H) | Give only the access that is needed | Separate roles for build, plan and each environment. The app itself has no AWS permissions | `infra/bootstrap` | Deploy roles are broad on networking |
| **SC-7** Boundary (L, M, H) | Control what gets in and out | Only the load balancer accepts traffic from the internet. Prod containers have no public address | `infra/app`, Conftest rules | A web firewall. Outbound HTTPS is open |
| **SC-8** Data in transit (M, H) | Encrypt traffic | HTTPS, **if you turn it on** | Listener settings | On by default, and encryption between load balancer and container |
| **SC-28** Data at rest (M, H) | Encrypt stored data | State and audit files are encrypted in S3 | `infra/bootstrap` | Keys that you manage yourself |

### Watching

| Control | In plain words | What the pipeline does | Evidence | Still missing |
|---|---|---|---|---|
| **AU-2, AU-12** Logging (L, M, H) | Decide what to log, then log it | CloudTrail records AWS activity, **if you turn it on** | Audit bucket, `AWSLogs/` | On by default. Logs of web visits and network traffic |
| **AU-9** Protect the logs (L, M, H) | Nobody may quietly change them | Private bucket that keeps overwritten files. CloudTrail can show tampering | Bucket settings | A separate AWS account for logs, and an alert |
| **AU-11** Keep the logs (L, M, H) | Keep them as long as your rules say | One year in the audit bucket, **if you turn it on** | Bucket lifecycle rule | App logs are kept 14 days, 90 in prod |
| **AU-6, SI-4** Review and monitor (L, M, H) | Somebody has to look | One alarm on server errors | CloudWatch alarm | Security alerts and a person who reads them |
| **CA-7** Continuous monitoring (L, M, H) | Keep checking, not once a year | Checks on every push, drift weekly | Run history | A written strategy and regular reports |

**Not covered at all:** training (AT), staff screening (PS), incident response (IR), risk assessment (RA-3) and everything else that lives in people and documents. Physical security of the data centers (PE) comes from AWS.

## Turn on the optional parts

| Setting | Where | Cost |
|---|---|---|
| `audit_log = true` | `infra/bootstrap/bootstrap.tfvars`, then repeat steps 2 and 3 of the README | Free if this is the account's first trail, plus S3 storage at about $0.023 per GB a month. Another trail costs $2 per 100,000 events |
| `audit_retention_days` | Same file. 365 by default | Only storage |
| `certificate_arn` and `domain_name` | `infra/app/environments/*.tfvars` | The certificate is free. You pay for a domain, and $0.50 a month if Route 53 hosts it |
| `log_retention_days = 365` | Same file | Only storage |

**Why the audit bucket matters.** GitHub deletes runs, logs and files after 90 days by default. A public repository can't go higher, and a private one stops at 400 days. With the bucket on, each build of `main` stores its results in S3 first. If that fails, the image is not released.

**Why a year.** OMB memo M-26-14 (May 2026) tells agencies to keep logs at least 6 months searchable and 12 months retrievable. It replaced M-21-31, which many articles still quote.

**To turn the audit log off again,** set it back to `false` and apply. Logging stops, but AWS refuses to delete a bucket that still holds logs. Empty it yourself, old versions included, if you really want them gone.

## Sources

- Control text and baselines: NIST's [SP 800-53 catalog 5.2.0](https://github.com/usnistgov/oscal-content/tree/main/nist.gov/SP800-53/rev5/json)
- FISMA: [NIST](https://csrc.nist.gov/projects/risk-management/fisma-background). ATO: [Digital.gov](https://digital.gov/resources/an-introduction-to-ato)
- FedRAMP 2026 rules: [FedRAMP](https://www.fedramp.gov/2026/providers/updating/changes/), [Crowell](https://www.crowell.com/en/insights/client-alerts/time-for-a-change-fedramp-fundamentally-revamps-program-with-consolidated-rules-for-2026)
- Log retention: [Wiley](https://www.wiley.law/alert-OMB-Overhauls-Federal-Cyber-Logging-Requirements-Providing-Clarity-for-Private-Sector), [Pyramid Systems](https://pyramidsystems.com/insights/blog/omb-m-26-14-agency-logging-plan)
- GitHub retention: [GitHub Docs](https://docs.github.com/en/organizations/managing-organization-settings/configuring-the-retention-period-for-github-actions-artifacts-and-logs-in-your-organization), [GitHub changelog](https://github.blog/changelog/2026-07-17-actions-retention-will-cover-checks-workflow-runs-and-statuses/)
- Prices: [CloudTrail](https://aws.amazon.com/cloudtrail/pricing/), [certificates](https://aws.amazon.com/certificate-manager/pricing/), [Route 53](https://aws.amazon.com/route53/pricing/)
- Which control each check supports is my own mapping. A real assessor may see it differently.
