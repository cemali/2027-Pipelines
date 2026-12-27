# Sample plan of action and milestones (POA&M)

> **Learning example, not a compliance record.** The weaknesses are real gaps in this demo. The owners, risk ratings and dates are made up to show the format.

A POA&M lists every known weakness, who fixes it and by when. Having entries is normal. What counts is that each one has an owner, a plan and a date.

| # | Weakness | Control | Found by | Risk | Fix, and what it needs | Due | Status |
|---|---|---|---|---|---|---|---|
| 1 | The site uses plain HTTP | SC-8 | Trivy `AWS-0054` | High | Set `certificate_arn` and `domain_name`. Needs a domain | 2027-01-29 | Ready to turn on |
| 2 | AWS activity is not recorded in a trail | AU-2, AU-12 | Design review | High | Set `audit_log = true`. Cents a month | 2027-01-29 | Ready to turn on |
| 3 | Scan results disappear after 90 days | AU-11 | Design review | Moderate | Same setting as 2 | 2027-01-29 | Ready to turn on |
| 4 | Running images are not scanned for new flaws | RA-5 | Design review | Moderate | Scan the released image on a schedule | 2027-02-26 | Open |
| 5 | Dev, staging and prod share one AWS account | AC-6, SC-7 | Design review | Moderate | Move prod to its own account | 2027-03-31 | Open |
| 6 | One person can write and approve a change | AC-5, CM-3 | Design review | Moderate | Require a second reviewer. Needs a second person | 2027-03-31 | Open |
| 7 | Images are not signed | SI-7 | Design review | Low | Sign in the build, verify before release | 2027-04-30 | Open |
| 8 | Stored data uses keys managed by AWS | SC-28 | Trivy `AWS-0132` | Low | Customer managed key, about $1 a month | None | Risk accepted: no sensitive data |

## One entry in full

A real entry also names an owner, the money it needs and its steps:

| Weakness 4 | Running images are not scanned for new flaws |
|---|---|
| Owner | *Example person*, system owner |
| Root cause | Trivy runs only when code is pushed, so a quiet month means no scan |
| Resources | About half a day of work, no AWS cost |
| Milestone 1 | 2027-02-12: a weekly job scans the image that prod runs |
| Milestone 2 | 2027-02-26: a finding opens an issue |
| Proof that it's closed | A link to the first weekly run, and to a test issue |

**Rules worth knowing:** never delete an entry, close it with proof. Never move a due date quietly, record the change and the reason.

FedRAMP's 2026 rules replaced the POA&M with a list of accepted weaknesses for cloud providers ([FedRAMP](https://www.fedramp.gov/2026/providers/updating/changes/)). In NIST SP 800-53 it is still control CA-5, in every baseline.
