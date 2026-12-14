class_name PhoneAppCatalog
extends RefCounted
## Canonical player-facing names of the phone apps (T-300, glossary, UX-D1, UX-D2).
##
## This is the single source of truth for the names the player reads on the home screen.
## `game/presentation/phone/scripts/phone.gd` re-exports [constant APP_IDS] and
## [constant APP_NAMES] unchanged, so the phone keeps its public surface, and
## `game/content/tests/test_player_copy.gd` can lint authored content against the same
## values without a content-to-presentation dependency (module rule, `docs/architecture.md`).
##
## Player-facing strings stay in Spanish. The identifiers stay in English and never change,
## because saves and the phone API use them.

## Canonical app ids, in home-screen order (contract #12).
const APP_IDS: Array[StringName] = [
	&"crews",
	&"chateo",
	&"linkedout",
	&"scrolltok",
	&"stopify",
	&"linterna",
]

## Display name per app id. `&"crews"` is the team channel that interrupts the player
## (satire). `&"chateo"` shows as "Mensajes", the client app (team decision of 2026-12-01,
## #176); its id stays `&"chateo"` for save and API compatibility.
const APP_NAMES: Dictionary[StringName, String] = {
	&"crews": "Crews",
	&"chateo": "Mensajes",
	&"linkedout": "LinkedOut",
	&"scrolltok": "ScrollTok",
	&"stopify": "Stopify",
	&"linterna": "Linterna",
}

## Player-facing app names that are no longer correct, mapped to the reason they stay banned.
## Content that needs one of them is a copy bug, never a reason to relax this list.
const RETIRED_APP_NAMES: Dictionary[String, String] = {
	"Chateo": "The client app is named Mensajes since #176; only the internal id &\"chateo\" survives.",
}

## App names whose spelling is distinctive enough to lint case exactly. "Mensajes" and
## "Linterna" are also ordinary Spanish nouns, so content may use them in lower case.
const SPELLING_LINTED_APPS: Array[StringName] = [
	&"crews",
	&"linkedout",
	&"scrolltok",
	&"stopify",
]


## Returns the display name of [param app_id], or an empty string for an unknown id.
static func display_name(app_id: StringName) -> String:
	return String(APP_NAMES.get(app_id, ""))


## Returns the canonical display names, in home-screen order.
static func display_names() -> PackedStringArray:
	var names: PackedStringArray = []
	for app_id: StringName in APP_IDS:
		names.append(display_name(app_id))
	return names
