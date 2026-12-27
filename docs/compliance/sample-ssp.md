# Sample system security plan (SSP)

> **Learning example, not a compliance record.** The people, agency and ID are made up, nobody has assessed or approved this, and no federal data is involved.

An SSP describes a system and how it meets its controls. This short version follows the parts that NIST asks for in control PL-2. [NIST SP 800-18 Rev. 2](https://csrc.nist.gov/news/2026/nist-releases-sp-800-18r2) (June 2026) is the guide for real ones, which are far longer.

## 1. The system

| | |
|---|---|
| Name and ID | Blue/Green Demo, `EXAMPLE-001` |
| Status | Demo. Not in operation for any agency |
| Purpose | A public web page that shows its version and color, used to practice safe releases |
| System owner | *Example person* |
| Security officer (ISSO) | *Example person* |
| Authorizing official | *None. A real system needs a senior agency official here* |

## 2. How much harm could a failure do?

FIPS 199 rates three things. The highest rating sets the baseline.

| | Rating | Why |
|---|---|---|
| Confidentiality | Low | Everything it shows is public. There are no accounts and no personal data |
| Integrity | Low | A wrong color or version misleads nobody |
| Availability | Low | Nothing depends on it |

**Result: Low.** The example uses the Low baseline, and adds some Moderate controls that the pipeline supports anyway: AC-6, CM-3, SA-11, SC-8, SC-28 and SI-7.

## 3. What is inside the boundary

![flow](../flow.svg)

| Inside | Outside, but depended on |
|---|---|
| Load balancer, containers and network in AWS `us-east-1`, one set per environment | GitHub: code, pipeline, approvals |
| Image registry, state bucket, optional audit bucket | AWS: buildings, hardware and the managed services themselves |
| IAM roles for the pipeline | npm, Docker Hub and PyPI: packages and base images |

**Data flow:** visitors reach the load balancer on port 80, or 443 with HTTPS on. It passes requests to the containers on port 8080. GitHub reaches AWS through OIDC with short-lived roles.

**Users:** visitors without accounts, and the developers who can merge to the repository.

## 4. How the controls are met

A real plan covers every control in the baseline. These five show the style: who does what, where, and how it can be checked. The [matrix](control-matrix.md) has the rest.

**CM-3 Change control. Partly in place.**
Every change to the app or its infrastructure starts as a pull request. The pipeline tests it, plans it for each environment and writes the summary on the pull request. After the merge, Terraform applies only the plan that was saved and checked. *Gap: one person can write and approve a change (POA&M 6).*

**RA-5 Vulnerability scanning. Partly in place.**
npm audit, Semgrep, ZAP, Trivy and Gitleaks run on every push. Their findings block the release: high and critical ones from npm audit and Trivy, any from the others. Accepted findings are written down with a reason in `.trivyignore.yaml` or `security/zap/rules.tsv`. *Gap: running images are not scanned again between pushes (POA&M 4).*

**IA-5 Credentials. Partly in place.**
The pipeline stores no AWS keys. Each job proves its identity to AWS through OIDC, and the role accepts only this repository, and only the right branch or environment. *Gap: MFA for people is not enforced here.*

**AU-12 Audit records. Planned.**
CloudTrail is written and tested in Terraform, but off by default (POA&M 2).

**SC-8 Data in transit. Planned.**
HTTPS is written and tested in Terraform, but needs a certificate and a domain (POA&M 1).

**Inherited from AWS:** physical access, power, cooling and hardware disposal. A real plan cites AWS's own FedRAMP package for these.

## 5. Approval

| Step | Status |
|---|---|
| Plan reviewed | Not done. Example only |
| Independent assessment | Not done. Example only |
| Risk accepted, ATO signed | Not done. Example only |
