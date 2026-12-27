#!/usr/bin/env bash
# Installs the exact tools the pipeline uses into .tools/bin (Linux x86-64).
# Every download is checked against a checksum kept in this file, so a tampered
# release stops the build instead of running in it.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
bin="$root/.tools/bin"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$bin"

install_tool() {
  local name=$1 url=$2 sha256=$3
  local file="$work/${url##*/}"
  # The checksum doubles as the version, so an updated pin reinstalls the tool.
  [ "$(cat "$bin/.$name" 2>/dev/null)" = "$sha256" ] && return
  curl --fail --silent --show-error --location --retry 3 --output "$file" "$url"
  echo "$sha256  $file" | sha256sum --check --quiet
  case $file in
    *.zip) unzip -q -o "$file" "$name" -d "$bin" ;;
    *.tar.gz) tar -xzf "$file" -C "$bin" "$name" ;;
    *) install "$file" "$bin/$name" ;;
  esac
  chmod +x "$bin/$name"
  echo "$sha256" >"$bin/.$name"
  echo "Installed $name"
}

github=https://github.com

install_tool terraform \
  https://releases.hashicorp.com/terraform/1.17.3/terraform_1.17.3_linux_amd64.zip \
  c020da3e2b9e6ab1484119034bfe4233aa2b1669fc10e2455edded020ccd0510
install_tool tflint \
  $github/terraform-linters/tflint/releases/download/v0.66.0/tflint_linux_amd64.zip \
  22be11cadc25cd02401e94c0ccc91aa63467debb8485c2a755d98f4c0a9d1e2e
install_tool trivy \
  $github/aquasecurity/trivy/releases/download/v0.77.0/trivy_0.77.0_Linux-64bit.tar.gz \
  c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6
install_tool gitleaks \
  $github/gitleaks/gitleaks/releases/download/v8.30.1/gitleaks_8.30.1_linux_x64.tar.gz \
  551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb
install_tool conftest \
  $github/open-policy-agent/conftest/releases/download/v0.71.1/conftest_0.71.1_Linux_x86_64.tar.gz \
  c3f6b2a753bd56e377a1e51a95ae3e057f926f2e9139f7d5b5dfbbaf810f7985
install_tool actionlint \
  $github/rhysd/actionlint/releases/download/v1.7.12/actionlint_1.7.12_linux_amd64.tar.gz \
  8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8
install_tool hadolint \
  $github/hadolint/hadolint/releases/download/v2.17.0/hadolint-linux-x86_64 \
  f6b18723466c74b16396a3d9a7018a7822592978a7246ddb6f4e2de1357706b3
