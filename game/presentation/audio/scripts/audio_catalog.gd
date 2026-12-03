extends RefCounted
## What sounds exist and where they go. Data only, no playback.
##   const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")
## Every file is synthesized by assets_src/make_sounds.py (see assets/LICENSES.md).

const ASSETS_DIR := "res://game/presentation/audio/assets/"

## Sound effects (#185, #25). cue -> {files, bus, gain_db, group, label}.
## files: one or more variants (they rotate in order, never at random).
## bus: SFX, or Crews (which sends to SFX). The phone-app cues (Mensajes, LinkedOut,
## ScrollTok) go through SFX: only Crews has its own channel (UIX-015).
## gain_db: # PROVISIONAL (R5: mix of each sound)
const CUES: Dictionary[StringName, Dictionary] = {
	&"ui_click": {"files": ["sfx/ui_click.wav"], "bus": &"SFX", "gain_db": -6.0, "group": "Interfaz", "label": "Clic de botón"},
	&"ui_error": {"files": ["sfx/ui_error.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Interfaz", "label": "Aviso de error"},
	&"purchase": {"files": ["sfx/purchase.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "Interfaz", "label": "Compra"},
	&"notification": {"files": ["sfx/notification.wav"], "bus": &"Crews", "gain_db": -3.0, "group": "Interfaz", "label": "Notificación de Crews"},
	&"message_sent": {"files": ["sfx/message_sent.wav"], "bus": &"SFX", "gain_db": -2.0, "group": "Apps del celular", "label": "Mensaje enviado"},
	&"message_received": {"files": ["sfx/message_received.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "Apps del celular", "label": "Mensaje recibido"},
	&"linkedout_notification": {"files": ["sfx/linkedout_notification.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "Apps del celular", "label": "Aviso de LinkedOut"},
	&"scrolltok_swipe": {"files": ["sfx/scrolltok_swipe.wav"], "bus": &"SFX", "gain_db": 0.0, "group": "Apps del celular", "label": "Clip de ScrollTok"},
	&"hit": {"files": ["sfx/hit.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "Vibecoding", "label": "Acierto"},
	&"miss": {"files": ["sfx/miss.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "Vibecoding", "label": "Fallo"},
	&"button_press": {"files": ["sfx/button_press.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Avatar", "label": "Pulsar el botón"},
	&"step": {"files": ["sfx/step_1.wav", "sfx/step_2.wav", "sfx/step_3.wav", "sfx/step_4.wav"], "bus": &"SFX", "gain_db": -8.0, "group": "Avatar", "label": "Paso"},
	&"use_object": {"files": ["sfx/use_object.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Avatar", "label": "Usar objeto"},
	&"sit": {"files": ["sfx/sit.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Avatar", "label": "Sentarse"},
	&"saw_cut": {"files": ["sfx/saw_cut.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "El Aserrador", "label": "Acierto: corte"},
	&"saw_jam": {"files": ["sfx/saw_jam.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "El Aserrador", "label": "Fallo: sierra trabada"},
	&"saw_victory": {"files": ["sfx/saw_victory.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "El Aserrador", "label": "Reunión ganada"},
	&"saw_defeat": {"files": ["sfx/saw_defeat.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "El Aserrador", "label": "Reunión perdida"},
}

## Groups in the order the playground shows them.
const GROUPS: PackedStringArray = ["Interfaz", "Apps del celular", "Vibecoding", "Avatar", "El Aserrador"]

## interaction_kind of the FPS controller (#44) -> cue. Kinds not listed play nothing.
## # PROVISIONAL (R1/R3: final interaction kinds)
const INTERACTION_CUES: Dictionary[StringName, StringName] = {
	&"workstation": &"sit",
	&"seat": &"sit",
	&"meeting": &"sit",
	&"device": &"use_object",
	&"consumable": &"use_object",
	&"leisure": &"use_object",
	&"sleep": &"use_object",
}


static func cue_paths(cue: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	if CUES.has(cue):
		for file: String in CUES[cue]["files"]:
			out.append(ASSETS_DIR + file)
	return out
