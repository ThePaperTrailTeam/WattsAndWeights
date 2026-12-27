class_name InterfaceSize
extends RefCounted
## The setting for the size of the interface. The 3D room keeps its size, and the texts, the
## papers, and the programs get larger or smaller.
##
## A place has a largest size, because its texts stand on things of the room: the screen of the
## monitor, or the papers in the workshop. A larger setting uses this size there. The ink on the
## door has the size of its paper, so nothing at the door follows the setting.

const LARGEST: Dictionary[String, int] = {
	"computer": 100, "workshop": 100, "rack": 125, "garage": 200, "office": 125, "hall": 125, "door": 100,
	"clipboard": 110,
}


## The factor for the window at a place. `clipboard` is the menu of the game.
static func factor(percent: int, place: String) -> float:
	return minf(percent, LARGEST.get(place, 100)) / 100.0
