#!/usr/bin/env bash
# Adds the tag that lets a version into prod. It is a second name for the same
# image: nothing is rebuilt or copied.
#
#   mark-verified.sh IMAGE VERSION
set -euo pipefail

digest=${1#*@} tag="staging-verified-$2"
repository=${ECR_REPOSITORY_URL#*/}

if aws ecr describe-images --repository-name "$repository" --image-ids "imageTag=$tag" >/dev/null 2>&1; then
  echo "$tag already exists"
  exit 0
fi
manifest=$(aws ecr batch-get-image --repository-name "$repository" --image-ids "imageDigest=$digest" \
  --query 'images[0].imageManifest' --output text)
# ECR refuses the call if the manifest doesn't match the digest.
aws ecr put-image --repository-name "$repository" --image-tag "$tag" \
  --image-manifest "$manifest" --image-digest "$digest" >/dev/null
echo "Added $tag"
