extends RefCounted
## Picks a face emotion (mannequin_face.gd EMOTIONS) from the four well-being bars
## (0..1: dopamine, sleep, stress, rumination; sleep grows while awake). Rules are
## read in priority order: furioso > mareado > asustado > estresado > cansado >
## triste > pensativo > feliz. An emotion already shown keeps while its bars stay
## within HOLD of the threshold (hysteresis), so a bar hovering at a threshold does
## not make the face flicker. No rule: "" (the avatar keeps its own face).
## Used for the player in the cinematics and the wardrobe; never in the HUD.

const Face := preload("res://game/world/characters/mannequins/mannequin_face.gd")

## Margin an emotion already shown may drop below its threshold before it leaves.
const HOLD := 0.06

## [emotion, {bar: threshold}]: every bar listed must reach its threshold. A negative
## threshold means "at most" (dopamine -0.15: dopamine at or below 0.15).
## "psychosis" is the wellbeing cycle's state (sleep and stress both at the limit).
const RULES: Array = [
	["furioso", {"stress": 0.9}],
	["mareado", {"psychosis": 1.0}],
	["asustado", {"stress": 0.7, "rumination": 0.8}],
	["estresado", {"stress": 0.65}],
	["cansado", {"sleep": 0.7}],
	["triste", {"dopamine": -0.15}],
	["pensativo", {"rumination": 0.6}],
	["feliz", {"dopamine": 0.55}],
]


## The emotion for [param bars] ({dopamine, sleep, stress, rumination, optional
## psychosis as 0/1}), or "" when none applies. [param previous] is the emotion
## shown now, which gets the HOLD margin.
static func pick(bars: Dictionary, previous: String = "") -> String:
	for rule: Array in RULES:
		var id: String = rule[0]
		var margin := HOLD if id == previous else 0.0
		if _meets(bars, rule[1], margin):
			return id
	return ""


## Face parts for [param emotion_id] ({} for "": keep the avatar's own face).
static func parts(emotion_id: String) -> Dictionary:
	return Face.emotion(emotion_id) if not emotion_id.is_empty() else {}


static func _meets(bars: Dictionary, needs: Dictionary, margin: float) -> bool:
	for bar: String in needs:
		var threshold: float = needs[bar]
		var value := float(bars.get(bar, 0.0))
		if threshold < 0.0:
			if value > -threshold + margin:
				return false
		elif value < threshold - margin:
			return false
	return true
