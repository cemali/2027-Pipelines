"""Turn `terraform show -json` into a short Markdown summary for reviewers.

Usage: plan_summary.py PLAN_JSON TITLE

It prints resource addresses only, never attribute values, so nothing sensitive in
the plan ends up in a pull request comment.
"""

import json
import sys
from collections import defaultdict

# Terraform reports a replacement as delete plus create, in either order.
KINDS = {
    ("create",): "Added",
    ("update",): "Changed",
    ("delete",): "Removed",
    ("delete", "create"): "Replaced",
    ("create", "delete"): "Replaced",
    ("forget",): "Dropped from state",
}
# Destructive kinds first, so they are the first thing a reviewer reads.
ORDER = ["Removed", "Replaced", "Changed", "Added", "Dropped from state"]


def summarize(plan: dict, title: str) -> str:
    groups = defaultdict(list)
    for resource in plan.get("resource_changes", []):
        kind = KINDS.get(tuple(resource["change"]["actions"]))
        # Every release makes a new task definition and keeps the old ones, so calling
        # it a replacement would teach reviewers to ignore the warning.
        if kind == "Replaced" and resource.get("type") == "aws_ecs_task_definition":
            kind = "Changed"
        if kind:
            groups[kind].append(resource["address"])

    if not groups:
        return f"### {title}: no changes\n"

    counts = ", ".join(f"{len(groups[k])} {k.lower()}" for k in ORDER if k in groups)
    lines = [f"### {title}: {counts}", ""]
    for kind in ORDER:
        if kind in groups:
            warning = "⚠️ " if kind in ("Removed", "Replaced") else ""
            lines += [f"**{warning}{kind}**", ""]
            lines += [f"- `{address}`" for address in sorted(groups[kind])]
            lines.append("")
    return "\n".join(lines)


if __name__ == "__main__":
    with open(sys.argv[1], encoding="utf-8") as plan_file:
        print(summarize(json.load(plan_file), sys.argv[2]))
