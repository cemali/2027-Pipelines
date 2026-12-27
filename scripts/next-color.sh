#!/usr/bin/env bash
# Prints the color the next release will run as: the one users are not on now.
#
#   next-color.sh LOAD_BALANCER_NAME
set -euo pipefail

if ! balancer=$(aws elbv2 describe-load-balancers --names "$1" \
  --query 'LoadBalancers[0].LoadBalancerArn' --output text 2>&1); then
  # No load balancer yet means this is the first release, which starts on blue.
  [[ $balancer == *LoadBalancerNotFound* ]] && echo blue && exit 0
  echo "$balancer" >&2
  exit 1
fi

for listener in $(aws elbv2 describe-listeners --load-balancer-arn "$balancer" \
  --query 'Listeners[].ListenerArn' --output text); do
  live=$(aws elbv2 describe-rules --listener-arn "$listener" --output json | jq -r '
    .Rules[] | select(.Priority == "100") | .Actions[].ForwardConfig.TargetGroups[]
    | select(.Weight > 0) | .TargetGroupArn')
  case $live in
    *-blue/*) echo green && exit 0 ;;
    *-green/*) echo blue && exit 0 ;;
  esac
done
echo blue
