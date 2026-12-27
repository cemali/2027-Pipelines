package main

import rego.v1

deny contains msg if {
	some instruction in input
	instruction.Cmd == "from"
	not contains(instruction.Value[0], "@sha256:")
	msg := sprintf("Pin the base image %s by digest.", [instruction.Value[0]])
}
