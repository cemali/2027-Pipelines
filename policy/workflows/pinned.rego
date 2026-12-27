# A tag such as @v4 can be moved to malicious code, as happened to trivy-action in
# March 2026. A commit SHA can't.
package main

import rego.v1

deny contains msg if {
	some name, job in input.jobs
	some step in job.steps
	action := step.uses
	not startswith(action, "./")
	not regex.match(`@[0-9a-f]{40}$`, action)
	msg := sprintf("Job %s: pin %s to a full commit SHA.", [name, action])
}
