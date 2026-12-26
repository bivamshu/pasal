class_name Customer
extends RefCounted
## One visitor. Moves through a simple state machine driven by GameSim.

enum State { QUEUE, ENTERING, ORDERING, WAITING, EATING, LEAVING, GONE }

const GROUPS := {
	"student": {"names": ["Prakash", "Sujata", "Bibek", "Anisha"], "patience": 80.0, "tea": 0.35},
	"office": {"names": ["Rajan", "Sarita", "Deepak", "Nirmala"], "patience": 65.0, "tea": 0.55},
	"elder": {"names": ["Hari ba", "Maiya", "Krishna ba", "Laxmi"], "patience": 120.0, "tea": 0.85},
	"worker": {"names": ["Santosh", "Bal Bahadur", "Manoj", "Rita"], "patience": 85.0, "tea": 0.5},
}

var id := 0
var display_name := ""
var group := "student"
var look := 0  ## picks clothing colours in the view
var order := "tea"
var state := State.QUEUE
var pos := Vector2.ZERO
var facing := Vector2(0, -1)
var path := PackedVector2Array()
var seat := -1
var timer := 0.0
var patience := 60.0
var patience_max := 60.0
var satisfaction := -1.0
var comment := ""


func patience_left() -> float:
	return clampf(patience / patience_max, 0.0, 1.0)


func is_seated() -> bool:
	return state in [State.ORDERING, State.WAITING, State.EATING]
