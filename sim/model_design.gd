class_name ModelDesign
extends RefCounted
## The build of a model. The plain one is always there, and the research opens the others. A build changes the memory
## of the run, the work for each user, and the scores of a model from zero. All functions are static.

const PLAIN: String = "plain"
const EXPERTS: String = "experts"
const THINKING: String = "thinking"
const ALL: Array[String] = [PLAIN, EXPERTS, THINKING]
const NAMES: Dictionary[String, String] = {PLAIN: "Plain", EXPERTS: "Experts", THINKING: "Reasoning"}
const ABOUT: Dictionary[String, String] = {
	PLAIN: "One model that answers everything itself.",
	EXPERTS: "Many small experts. A run needs 1.4 times the memory, and a PC serves almost twice as many users.",
	THINKING: "It thinks before it answers. Its reasoning and its code are better, but each user is 1.7 times the work.",
}
## The memory of a run, and the work for each user, as a part of the ones of the plain build.
const MEMORY: Dictionary[String, float] = {PLAIN: 1.0, EXPERTS: 1.4, THINKING: 1.0}
const WORK: Dictionary[String, float] = {PLAIN: 1.0, EXPERTS: 0.55, THINKING: 1.7}
## The points of the scores of a new model.
const POINTS: Dictionary[String, Dictionary] = {
	PLAIN: {}, EXPERTS: {"knowledge": 1.0}, THINKING: {"reasoning": 11.0, "code": 5.0},
}


## Why a run cannot use this build, or an empty text.
static func problem(state: GameState, id: String) -> String:
	if id == PLAIN or state.lab() != null and state.lab().has(id):
		return ""
	for step: ResearchBook.Step in ResearchBook.standard().all():
		if step.opens == id:
			return "This build needs the research '%s'." % step.name
	return "There is no build with the name %s." % id


static func points(id: String, score: String) -> float:
	return (POINTS[id] as Dictionary).get(score, 0.0)
