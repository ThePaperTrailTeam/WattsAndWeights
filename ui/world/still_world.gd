@abstract
class_name StillWorld
extends Node3D
## A 3D room of the game, as `StillView` needs it: `GarageWorld` and `OfficeWorld`. The room draws
## one light at a time, and the still view keeps the pictures. The names of the views are the
## places where the player can be.

## True for the low light quality: no fog, no soft contact shadow, simple shadows.
var is_low: bool = false
## The width of the view divided by its height. The camera of the workshop needs it.
var view_aspect: float = 16.0 / 9.0
## The number of the thing that the view `near` shows, or -1.
var near_index: int = -1


## Gives the lamps their colors again, after a change of the settings. A room with no such lamps has nothing to do.
func use_lamps() -> void:
	pass


## The names of the views that have their own still pictures. The first one is the full room.
@abstract func views() -> Array[String]


## The names of the light layers. Each room has the same number of them.
@abstract func layers() -> Array[String]


## The text of all that changes the shapes of the room. A new text needs new pictures.
@abstract func key() -> String


## What a view shows in addition to the shapes of the room.
@abstract func view_key(view: String) -> String


## True if a view has something to show.
@abstract func has_view(view: String) -> bool


@abstract func view_eye(view: String, near: int = near_index) -> Transform3D


@abstract func view_fov(view: String, near: int = near_index) -> float


## Puts the camera at the place of one still picture.
@abstract func use_view(view: String) -> void


@abstract func build() -> void


@abstract func has_work() -> bool


## Makes one thing that is not there yet.
@abstract func do_work() -> void


@abstract func has_mirror_work() -> bool


## One drawn frame of the reflection. The owner draws the full room after each step.
@abstract func mirror_step() -> void


## Uses the light quality of `is_low`.
@abstract func apply_quality() -> void


## Shows the room in one light only.
@abstract func show_layer(layer: String) -> void


## Shows the room in all lights at one time, each with its weight.
@abstract func show_live(weights: Dictionary[String, Color]) -> void


## Makes the reflection again. The engine drops it when the room leaves the tree.
@abstract func drop_mirrors() -> void


## True if the room shows the paper of the sticky note.
func has_note() -> bool:
	return false


## The name of the view of the full room.
func main_view() -> String:
	return views()[0]
