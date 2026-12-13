class_name CommanderIntent
extends Resource
## What a side's commander is told to do: a posture and the areas it applies to. The
## commander picks the plays (hold, ambush, delay, attack with support and flanking, screen).

## The side's overall task.
enum Posture { DEFEND, ATTACK, DELAY, SCREEN }

@export var side: Stance.Side = Stance.Side.ENEMY
@export var posture: Posture = Posture.DEFEND
@export var areas: Array[IntentArea] = []


func to_dict() -> Dictionary:
	return {
		"side": Stance.Side.find_key(side),
		"posture": Posture.find_key(posture),
		"areas": areas.map(func(a: IntentArea) -> Dictionary: return a.to_dict()),
	}


static func from_dict(r: DictReader) -> CommanderIntent:
	var c := CommanderIntent.new()
	c.side = r.enum_index("side", Stance.Side.keys(), c.side) as Stance.Side
	c.posture = r.enum_index("posture", Posture.keys(), c.posture) as Posture
	for a in r.children("areas"):
		c.areas.append(IntentArea.from_dict(a))
	return c
