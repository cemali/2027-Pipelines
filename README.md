# AWS blue/green demo

A small Next.js page that shows its version and color, and a pipeline that releases it to AWS without downtime.

![flow](docs/flow.svg)

| You asked for | How it works here | Where |
|---|---|---|
| Linting | ESLint, Prettier, TypeScript, Ruff, Hadolint, actionlint, TFLint, ansible-lint | `make lint` |
| Security scan on by default | Gitleaks for secrets, Trivy for packages, Terraform and the image. High and critical findings stop the pipeline | `make scan` |
| Policy as code | Conftest (OPA) checks every Terraform plan before it can be applied | `policy/` |
| Artifact versioning | `VERSION` plus the commit, such as `1.0.0-abc1234`. ECR refuses to overwrite a tag | `build` job |
| Build once, promote forward | One image is built. Dev, staging and prod all run it by digest | `_release.yml` |
| Infrastructure as code | One Terraform stack, one small settings file per environment | `infra/app` |
| Blue/green and rollback | ECS moves the traffic. Ansible decides whether it should | `ansible/` |
| AWS sign-in without keys | GitHub OIDC, with a separate role for building, planning and each environment | `infra/bootstrap` |

## What happens in a release

1. **Check.** Lint, tests, scans and policies run side by side. Any failure stops here.
2. **Build once.** The image is built, scanned, then pushed to ECR. From now on it is known by its digest.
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

**1. Push this folder to a repository.** Environments in a *private* repository need GitHub Pro, Team or Enterprise. Required reviewers in a private repository need Enterprise. Public repositories have both for free.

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

**3. Tell GitHub about them:**

```bash
terraform output -json github_repository_variables | jq -r 'to_entries[] | "\(.key) \(.value)"' |
  while read -r name value; do gh variable set "$name" --repo "$REPO" --body "$value"; done

terraform output -json github_environment_variables | jq -r 'to_entries[] | "\(.key) \(.value)"' |
  while read -r env role; do
    gh api --method PUT "repos/$REPO/environments/$env" --silent
    gh variable set AWS_DEPLOY_ROLE_ARN --repo "$REPO" --env "$env" --body "$role"
  done
```

**4. Lock the doors**, in the repository settings:

- **Environments → dev, staging, prod → Deployment branches:** allow only `main`. Without this, anyone who can push a branch can deploy.
- **Environments → prod → Required reviewers:** add yourself, if your plan has it.
- **Rules → main:** require a pull request, and require `lint`, `test`, `scan`, `policy`, `Build once` and `Comment plan`. The last one fails if any plan or policy check fails.

**5. Release.** Merge something to `main` and watch the run. The address is in the `Steer the blue/green release` step. Open it: the page reloads every 2 seconds, so you can see the color change on the next release.

**6. Promote to prod.** Run **Deploy a version** with `prod` and the version. Prod accepts only versions that finished a release in staging.

## Try a rollback

Run **Deploy a version** with `dev`, any version you have built, and *simulate failure* ticked. Green starts and passes its health check, but its home page returns an error. Ansible sees that through the test header and rolls back. Reload the page while it runs: users never leave the old version.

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

To remove an environment:

```bash
export AWS_REGION=us-east-1 TF_STATE_BUCKET=the-bucket-from-step-2
./scripts/plan.sh dev            # connects to the right state
cd infra/app
terraform destroy -var-file=environments/dev.tfvars -var=app_version=none \
  -var="image=none@sha256:$(printf '0%.0s' {1..64})"
```

## Change it

- **Size, bake time, network:** `infra/app/environments/*.tfvars`. To keep two containers running in dev, set `task_count = 2`.
- **HTTPS:** set `certificate_arn` to an ACM certificate, point your domain at the load balancer, and delete the `AWS-0054` entry in `.trivyignore.yaml`. Ansible calls the load balancer by its AWS name, so also change `release_url` in `infra/app/outputs.tf` to your domain.
- **Rules:** `policy/terraform/plan.rego`. Each rule has a test next to it.
- **Name:** `bluegreen-demo` is `app_name` in both Terraform stacks, and also appears in `scripts/plan.sh` and `rollback.yml`.

## Run the checks yourself

On Linux with Python 3.13 and Node 24 or later:

```bash
make setup
make check        # lint, test, scan, policy
make scan-image
cd web && npm run dev    # http://localhost:8080
```

## Good to know

- **Everything shares one AWS account.** Each environment has its own role and state, and roles are denied access to resources tagged for another environment. Real production deserves its own account.
- **Deploy roles can do anything with EC2 networking and load balancers in the region**, outside other tagged environments. They can't create or change IAM roles.
- **Each summary on a pull request compares the code with what is running now.** The release makes a fresh plan after the merge, because another merge may have landed first. Conftest checks both.
- **The drift check** runs on Mondays at 06:00 UTC and opens an issue per environment that differs. A release that ECS rolled back also shows up as drift, until the next good one.
- **Everything is pinned:** actions by commit, images by digest, tools and packages by checksum. In March 2026 attackers moved the tags of the popular Trivy action to malicious code. Dependabot proposes updates each week, except for the tools in `scripts/install-tools.sh`, which you update by hand.
