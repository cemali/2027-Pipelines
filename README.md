# AWS blue/green demo

A small Next.js page that shows its version and color, and a pipeline that releases it to AWS without downtime.

![flow](docs/flow.svg)

## See it run on AWS

On 27 December 2026 the pipeline released version `1.0.0-b329f05` to three environments on a real AWS account.

| Before the release | After the release |
|---|---|
| ![Blue page in dev, version 1.0.0-b329f05](docs/images/dev-blue.png) | ![Green page in dev, version 1.0.0-b329f05](docs/images/dev-green.png) |

Both pages show the same version, because this release put the same image out again to practice the switch. The color shows which side is live.

| What was tried | Result |
|---|---|
| Push to `main` | All checks passed. One image was built and released to dev, then staging |
| A release broken on purpose, in dev | The test of green failed, and the release was rolled back |
| A normal release, in dev | Users moved from blue to green |
| The same version to prod | Waited for approval, then released |

**The rollback.** The broken release failed its test, went back to blue by itself and marked the run as failed:

![Release log: 1.0.0-b329f05 was not released, rollback successful](docs/images/dev-rollback.png)

"The home page works" is the name of the test that failed.

**The approval before prod.** Nothing reaches prod until someone presses the button:

![GitHub asks for approval before the prod release](docs/images/prod-approval.png)

All three environments were removed the same day to stop the cost, so the address in the pictures no longer works.

## What is in it

| Feature | How it works here | Where |
|---|---|---|
| Linting | ESLint, Prettier, TypeScript, Ruff, Hadolint, actionlint, TFLint, ansible-lint | `make lint` |
| Security checks on every push | Six checks, listed [below](#security-checks-on-every-push). Any finding stops the pipeline | `ci-cd.yml` |
| Policy as code | Conftest (OPA) checks every Terraform plan before it can be applied | `policy/` |
| Artifact versioning | `VERSION` plus the commit, such as `1.0.0-abc1234`. ECR refuses to overwrite a tag | `build` job |
| Build once, promote forward | One image is built. Dev, staging and prod all run it by digest | `_release.yml` |
| Infrastructure as code | One Terraform stack, one small settings file per environment | `infra/app` |
| Blue/green and rollback | ECS moves the traffic. Ansible decides whether it should | `ansible/` |
| AWS sign-in without keys | GitHub OIDC, with a separate role for building, planning and each environment | `infra/bootstrap` |

## Security checks on every push

They run on every push to any branch, and on every pull request.

| Check | Tool | What stops the pipeline | Run it yourself |
|---|---|---|---|
| Dependencies | `npm audit` | A high or critical vulnerability in an npm package | `make audit` |
| Your code (SAST) | Semgrep 1.190.0 | Any finding from its security rules | `make sast` |
| The running app (DAST) | OWASP ZAP 2.17.1 | Any warning or failure while it attacks the container | `make dast` |
| The container image | Trivy 0.77.0 | A high or critical vulnerability that has a fix | `make scan-image` |
| Secrets, other packages, Terraform | Gitleaks and Trivy | A secret, or a high or critical finding | `make scan` |
| Supply chain | Conftest and Dependabot | An action that is not pinned to a full commit SHA | `make policy` |

**ZAP needs no AWS.** It attacks the image that was just built, on a closed network inside the CI machine. That takes about 2 minutes, and the report is attached to the run.

**Why Trivy 0.77.0 and not 0.70.0.** 0.70.0 is a genuine release, and not one of the hijacked ones from March 2026 (0.69.4 to 0.69.6). But it has flaws of its own that were fixed later, among them [CVE-2026-55092](https://osv.dev/vulnerability/CVE-2026-55092) (fixed in 0.71.1) and [CVE-2026-104994](https://security-tracker.debian.org/tracker/CVE-2026-104994) (fixed in 0.71.0). To use it anyway, change the version and checksum in `scripts/install-tools.sh`.

**How the supply chain is locked.** Actions are pinned by commit SHA, images by digest, tools and packages by checksum. Dependabot opens a pull request each week to move the pins, SHA included, and that pull request has to pass every check. It waits 7 days before it proposes a brand-new release, because hijacked ones are usually caught within days. Security fixes don't wait.

Three things you update by hand: the tools in `scripts/install-tools.sh`, the Semgrep rules commit in `scripts/sast.sh`, and `security/overrides.txt`. That last file replaces a vulnerable package that Semgrep still asks for. If a Dependabot update brings the old one back, the scan stops it: run `make lock` on that branch.

**When a finding is not a real problem,** accept it in writing: `security/zap/rules.tsv` for ZAP, `.trivyignore.yaml` for Trivy, or a `nosemgrep` comment with the rule name for Semgrep.

## What happens in a release

1. **Check.** Lint, tests, security checks and policies run side by side. Any failure stops here.
2. **Build once.** The image is built, scanned by Trivy, attacked by ZAP, then pushed to ECR. From now on it is known by its digest.
3. **Plan.** Terraform saves a plan, Conftest checks it, and a summary appears on the run page.
4. **Apply that exact plan.** Terraform registers the new version, and ECS starts it as green next to blue. Users still get blue.
5. **Test green.** ECS pauses. Ansible calls green through the load balancer with the header `X-Release-Track: candidate`, and checks the version and the home page.
6. **Switch.** Ansible tells ECS to go on. All users move to green.
7. **Bake.** Blue stays up for 2 minutes in dev, 5 in staging and 15 in prod. Then it is removed.

Dev and staging run on every merge to `main`. Prod is a button.

## Ways back

| When | What happens | What you do |
|---|---|---|
| Green never starts, or fails its tests | Ansible rolls back. Users never saw it | Nothing |
| 10 or more server errors in a minute while baking | The CloudWatch alarm makes ECS switch back to blue | Nothing |
| You see a problem while baking | ECS switches back to blue | Run **Roll back the release in progress** |
| You see a problem after baking | The old image goes through the same blue/green release | Run **Deploy a version** with the old version |
| The pipeline dies while ECS is paused | ECS rolls back after 30 minutes | Nothing |

An alarm that is already ringing when a release starts is ignored for that release. ECS does this so that you can ship a fix.

## Set it up

You need an AWS account, a GitHub repository, and the `aws`, `gh` and `terraform` (1.11 or later) commands, signed in as an administrator.

**1. Push this folder to a repository.** Environments in a *private* repository need GitHub Pro, Team or Enterprise. Required reviewers in a private repository need Enterprise. Public repositories have both for free. Until step 3 is done, the checks run and everything that needs AWS is skipped.

**2. Create the shared parts in AWS**, once, from your computer:

```bash
REPO=your-name/your-repository
cd infra/bootstrap
cat > bootstrap.tfvars <<EOF
github_owner         = "${REPO%/*}"
github_repository    = "${REPO#*/}"
github_owner_id      = $(gh api repos/$REPO --jq .owner.id)
github_repository_id = $(gh api repos/$REPO --jq .id)
EOF
terraform init
terraform apply -var-file=bootstrap.tfvars
```

This makes the image registry, the state bucket and the IAM roles. Keep the `terraform.tfstate` file it writes: git ignores it. If the account already has a GitHub OIDC provider, also set `existing_oidc_provider_arn`.

The two IDs are for repositories created after 15 July 2026, whose OIDC subject contains them. For an older repository that hasn't opted in, leave both lines out.

**3. Tell GitHub about them.** The `tr` removes line endings that `jq` adds on Windows:

```bash
terraform output -json github_repository_variables | jq -r 'to_entries[] | "\(.key) \(.value)"' | tr -d '\r' |
  while read -r name value; do gh variable set "$name" --repo "$REPO" --body "$value"; done

terraform output -json github_environment_variables | jq -r 'to_entries[] | "\(.key) \(.value)"' | tr -d '\r' |
  while read -r env role; do
    gh api --method PUT "repos/$REPO/environments/$env" --silent
    gh variable set AWS_DEPLOY_ROLE_ARN --repo "$REPO" --env "$env" --body "$role"
  done
```

**4. Lock the doors**, in the repository settings:

- **Environments → dev, staging, prod → Deployment branches:** allow only `main`. Without this, anyone who can push a branch can deploy.
- **Environments → prod → Required reviewers:** add yourself, if your plan has it.
- **Rules → main:** require a pull request, and require `lint`, `test`, `audit`, `sast`, `scan`, `policy`, `Build once` and `Comment plan`. The last one fails if any plan or policy check fails.

**5. Release.** Merge something to `main` and watch the run. The address is in the `Steer the blue/green release` step. Open it: the page reloads every 2 seconds, so you can see the color change on the next release.

**6. Promote to prod.** Run **Deploy a version** with `prod` and the version. Prod accepts only versions that finished a release in staging.

## Try a rollback

Run **Deploy a version** with `dev`, any version you have built, and *simulate failure* ticked. Green starts and passes its health check, but its home page returns an error. Ansible sees that through the test header and rolls back. Reload the page while it runs: users never leave the old version.

## Compliance, as a learning example

The checks here support parts of NIST SP 800-53, the control catalog behind FISMA and FedRAMP. **This is a demo. It is not certified, assessed or authorized.**

- [Control matrix](docs/compliance/control-matrix.md): what each control means, what the pipeline does, where the evidence is and what is missing. Start here.
- [Sample security plan (SSP)](docs/compliance/sample-ssp.md)
- [Sample list of open fixes (POA&M)](docs/compliance/sample-poam.md)

## What it costs

Rough monthly cost in us-east-1 at 730 hours, from AWS list prices checked in December 2026. Traffic, logs and tax are extra.

| | dev | staging | prod |
|---|---|---|---|
| Load balancer | $16.43 | $16.43 | $16.43 |
| Its two public addresses | $7.30 | $7.30 | $7.30 |
| Containers (0.25 vCPU, 0.5 GB each) | 1: $9.01 | 1: $9.01 | 2: $18.02 |
| Public address for the container | $3.65 | $3.65 | |
| NAT gateway and its address | | | $36.50 |
| **Total** | **about $36** | **about $36** | **about $78** |

All three come to about **$151 a month**. A release doubles the containers until the bake time ends, which costs cents. Start with dev alone to stay near $36.

To remove an environment, first delete the repository variables `AWS_BUILD_ROLE_ARN` and `AWS_PLAN_ROLE_ARN` in GitHub. Otherwise the next push to `main` builds dev and staging again, and the weekly drift check reports everything as missing. Then:

```bash
cd infra/app
terraform init -reconfigure -backend-config="bucket=the-state-bucket" \
  -backend-config="key=app/dev.tfstate" -backend-config="region=us-east-1"
terraform destroy -var-file=environments/dev.tfvars -var=app_version=none \
  -var="image=none@sha256:$(printf '0%.0s' {1..64})"
```

## Change it

- **Size, bake time, network:** `infra/app/environments/*.tfvars`. To keep two containers running in dev, set `task_count = 2`.
- **HTTPS:** set `certificate_arn` to an ACM certificate and `domain_name` to the name it covers, and point that name at the load balancer.
- **Audit log and longer evidence:** set `audit_log = true` in `bootstrap.tfvars` and repeat steps 2 and 3. Costs are in the [control matrix](docs/compliance/control-matrix.md#turn-on-the-optional-parts).
- **Rules:** `policy/terraform/plan.rego`. Each rule has a test next to it.
- **Name:** `bluegreen-demo` is `app_name` in both Terraform stacks, and also appears in `scripts/plan.sh` and `rollback.yml`.

## Run the checks yourself

On Linux with Python 3.13 and Node 24 or later:

```bash
make setup
make check        # everything except the two that need Docker
make scan-image   # Trivy on the image
make dast         # ZAP on the running container, about 2 minutes
cd web && npm run dev    # http://localhost:8080
```

## Good to know

- **Everything shares one AWS account.** Each environment has its own role and state, and roles are denied access to resources tagged for another environment. Real production deserves its own account.
- **Deploy roles can do anything with EC2 networking and load balancers in the region**, outside other tagged environments. They can't create or change IAM roles.
- **Each summary on a pull request compares the code with what is running now.** The release makes a fresh plan after the merge, because another merge may have landed first. Conftest checks both.
- **The drift check** runs on Mondays at 06:00 UTC and opens an issue per environment that differs. A release that ECS rolled back also shows up as drift, until the next good one.
- **A branch with an open pull request runs the checks twice**, once for the push and once for the pull request. That uses more GitHub Actions minutes, which matters in a private repository.
