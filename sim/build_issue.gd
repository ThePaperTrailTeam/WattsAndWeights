class_name BuildIssue
extends RefCounted
## One problem in a build. A problem that blocks stops the PC from starting.

var code: String
var slot: String
var blocks: bool
var message: String


static func make(new_code: String, new_slot: String, new_blocks: bool,
		new_message: String) -> BuildIssue:
	var issue: BuildIssue = BuildIssue.new()
	issue.code = new_code
	issue.slot = new_slot
	issue.blocks = new_blocks
	issue.message = new_message
	return issue
