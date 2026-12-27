#!/usr/bin/env bash
# Plans one environment and checks the plan against the policies.
#
#   plan.sh ENVIRONMENT                           infrastructure only, keeps the running image
#   plan.sh ENVIRONMENT IMAGE VERSION [SIMULATE]  a release
#
# Needs TF_STATE_BUCKET and AWS_REGION. Writes tfplan, tfplan.json and tfplan.md to infra/app.
set -euo pipefail

environment=$1 image=${2:-} version=${3:-} simulate=${4:-false}
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root/infra/app"

terraform init -input=false -reconfigure \
  -backend-config="bucket=$TF_STATE_BUCKET" \
  -backend-config="key=app/$environment.tfstate" \
  -backend-config="region=$AWS_REGION" >/dev/null

if [ -z "$image" ]; then
  release=$(terraform output -json 2>/dev/null | jq -c '.release.value // {}')
  # An environment that doesn't exist yet gets a stand-in digest. This plan is never applied.
  image=$(jq -r --arg none "none@sha256:$(printf '0%.0s' {1..64})" '.image // $none' <<<"$release")
  version=$(jq -r '.release_version // "none"' <<<"$release")
  color=$(jq -r '.color // "blue"' <<<"$release")
  simulate=$(jq -r '.simulate_failure // false' <<<"$release")
else
  color=$("$root/scripts/next-color.sh" "bluegreen-demo-$environment")
fi

# The plan role is read-only and can't write a lock.
terraform plan -input=false -lock=false -out=tfplan \
  -var-file="environments/$environment.tfvars" \
  -var="region=$AWS_REGION" \
  -var="image=$image" \
  -var="app_version=$version" \
  -var="color=$color" \
  -var="simulate_failure=$simulate"

terraform show -json tfplan >tfplan.json
python3 "$root/scripts/plan_summary.py" tfplan.json "$environment" >tfplan.md
conftest test --policy "$root/policy/terraform" --namespace terraform tfplan.json
