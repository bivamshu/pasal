class_name Customer
extends RefCounted
## One visitor. Moves through a simple state machine driven by GameSim.

enum State { QUEUE, ENTERING, ORDERING, WAITING, EATING, LEAVING, GONE, ASKING, SMOKING, SMOKING_OUT, TO_POOL, PLAYING }

const GROUPS := {
	"student": {"names": ["Prakash", "Sujata", "Bibek", "Anisha"], "patience": 80.0},
	"office": {"names": ["Rajan", "Binita", "Kiran", "Nirmala"], "patience": 65.0},
	"elder": {"names": ["Hari ba", "Maiya", "Ram ba", "Laxmi"], "patience": 120.0},
	"worker": {"names": ["Santosh", "Bal Bahadur", "Manoj", "Rita"], "patience": 85.0},
	"tourist": {"names": ["Anna", "Tom", "Yuki", "Marco"], "patience": 75.0},
}
## Chance that someone of this group smokes. Students never do.
const SMOKERS := {"student": 0.0, "office": 0.15, "elder": 0.25, "worker": 0.35, "tourist": 0.1}

var id := 0
var display_name := ""
var group := "student"
var look := 0  ## picks clothing colours in the view
var order := ""
var price := 0.0  ## what the board said when they ordered
var regular := ""  ## key in Regulars.CAST, or ""
var greeted := false
var smokes := false
var table := -1  ## the pool table they play at
var side := 0
var cheer := 0.0  ## seconds of cheering left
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
	return state in [State.ORDERING, State.WAITING, State.EATING, State.ASKING, State.SMOKING]
