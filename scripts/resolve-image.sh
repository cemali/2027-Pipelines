#!/usr/bin/env bash
# Prints "image=REPOSITORY@DIGEST" for a version that has already been built.
#
#   resolve-image.sh ENVIRONMENT VERSION
#
# Prod only accepts versions that finished a release in staging.
set -euo pipefail

environment=$1 version=$2
tag=$version
[ "$environment" = prod ] && tag="staging-verified-$version"

if ! digest=$(aws ecr describe-images --repository-name "${ECR_REPOSITORY_URL#*/}" \
  --image-ids "imageTag=$tag" --query 'imageDetails[0].imageDigest' --output text); then
  echo "No image is tagged $tag. Prod needs a version that has passed staging." >&2
  exit 1
fi
echo "image=$ECR_REPOSITORY_URL@$digest"
