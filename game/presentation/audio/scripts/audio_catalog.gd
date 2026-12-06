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
	&"door": {"files": ["sfx/door.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Avatar", "label": "Puerta"},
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
	&"portal": &"door",
}

## Loops of ambience and music (#186). id -> {file, bus, gain_db, label}.
## gain_db: # PROVISIONAL (R5: mix of each loop)
const LOOPS: Dictionary[StringName, Dictionary] = {
	&"amb_home": {"file": "ambience/amb_home.wav", "bus": &"Ambience", "gain_db": -23.0, "label": "Casa"},
	&"amb_street": {"file": "ambience/amb_street.wav", "bus": &"Ambience", "gain_db": -17.0, "label": "Calle"},
	&"amb_office": {"file": "ambience/amb_office.wav", "bus": &"Ambience", "gain_db": -12.0, "label": "Oficina"},
	&"amb_keys_a": {"file": "ambience/amb_keys_a.wav", "bus": &"Ambience", "gain_db": -6.0, "label": "Teclados"},
	&"amb_keys_b": {"file": "ambience/amb_keys_b.wav", "bus": &"Ambience", "gain_db": -6.0, "label": "Más teclados"},
	&"amb_fan": {"file": "ambience/amb_fan.wav", "bus": &"Ambience", "gain_db": -29.0, "label": "Computadores"},
	&"amb_corporate": {"file": "ambience/amb_corporate.wav", "bus": &"Ambience", "gain_db": -12.0, "label": "Corporativo"},
	&"amb_shop": {"file": "ambience/amb_shop.wav", "bus": &"Ambience", "gain_db": -10.0, "label": "Local"},
	&"amb_ending": {"file": "ambience/amb_ending.wav", "bus": &"Ambience", "gain_db": -8.0, "label": "Desenlace"},
	&"mus_d2": {"file": "music/mus_d2.wav", "bus": &"Music", "gain_db": -8.0, "label": "Jingle de D2"},
	&"mus_ntronix": {"file": "music/mus_ntronix.wav", "bus": &"Music", "gain_db": -8.0, "label": "Ntronix"},
	&"mus_startup": {"file": "music/mus_startup.wav", "bus": &"Music", "gain_db": -12.0, "label": "Oficina Startup"},
	&"mus_enterprise": {"file": "music/mus_enterprise.wav", "bus": &"Music", "gain_db": -12.0, "label": "Oficina Enterprise", "mood": &"bright"},
	&"mus_ending": {"file": "music/mus_ending.wav", "bus": &"Music", "gain_db": -6.0, "label": "Cierre"},
}

## Places (ids: # PROVISIONAL (R1/R3: place ids of the world)). ambience: loops always on
## there; music: place music (&"" = none; Stopify is the music at home). office: true when
## the stage decides the music and the employees the density.
const PLACES: Dictionary[StringName, Dictionary] = {
	&"home": {"label": "Casa", "ambience": [&"amb_home", &"amb_fan"], "music": &"", "office": false},
	&"street": {"label": "Calle", "ambience": [&"amb_street"], "music": &"", "office": false},
	&"parking": {"label": "Parqueadero", "ambience": [&"amb_street"], "music": &"", "office": false},
	&"office": {"label": "Oficina", "ambience": [&"amb_office", &"amb_fan"], "music": &"", "office": true},
	&"d2": {"label": "D2", "ambience": [&"amb_shop"], "music": &"mus_d2", "office": false},
	&"ntronix": {"label": "Ntronix", "ambience": [&"amb_shop"], "music": &"mus_ntronix", "office": false},
}

## Stages (ids of the balance data: freelancer, startup, enterprise; ending for the final
## sequence). office_music / office_ambience apply inside the office. ending replaces the
## whole soundscape with its own ambience and closing music (ART-016).
## Enterprise music is bright and never changes as the end nears (ART-015).
const STAGES: Dictionary[StringName, Dictionary] = {
	&"freelancer": {"label": "Freelancer", "office_music": &"", "office_ambience": []},
	&"startup": {"label": "Startup", "office_music": &"mus_startup", "office_ambience": []},
	&"enterprise": {"label": "Enterprise", "office_music": &"mus_enterprise", "office_ambience": [&"amb_corporate"]},
	&"ending": {"label": "Desenlace", "ambience": [&"amb_ending"], "music": &"mus_ending"},
}

## Stopify songs (own compositions; the GDD's five reference songs are AI music not
## approved by R5, #150). min_phone_level: phone that lists it (the balance data names
## "stopify_pistas_extra_nivel_2"). Titles: # PROVISIONAL (R5: song titles)
const SONGS: Array[Dictionary] = [
	{"title": "Lo-fi para no entregar", "file": "music/song_1.wav", "min_phone_level": 1},
	{"title": "Sinergia en do mayor", "file": "music/song_2.wav", "min_phone_level": 1},
	{"title": "Daily de las ocho", "file": "music/song_3.wav", "min_phone_level": 1},
	{"title": "Deploy un viernes", "file": "music/song_4.wav", "min_phone_level": 1},
	{"title": "Ascensor al piso tres", "file": "music/song_5.wav", "min_phone_level": 1},
	{"title": "Reunión que pudo ser correo", "file": "music/song_6.wav", "min_phone_level": 2},
	{"title": "Cafeína y sprint", "file": "music/song_7.wav", "min_phone_level": 3},
]


## Stylized voices (#187): six syllables each, chained in a seeded random order so no
## sequence forms a word (ASE-005). gain_db: # PROVISIONAL (R5: mix)
const VOICES: Dictionary[StringName, Dictionary] = {
	&"grave": {"label": "Grave", "gain_db": -6.0},
	&"media": {"label": "Media", "gain_db": -6.0},
	&"aguda": {"label": "Aguda", "gain_db": -7.0},
	&"jugador": {"label": "Jugador", "gain_db": -6.0},
}
const SYLLABLES_PER_VOICE := 6
## Voices characters get when nobody assigned one (by a stable hash of the name).
const NPC_VOICES: Array[StringName] = [&"grave", &"media", &"aguda"]
## Name of the player in subtitles (same as El Aserrador, #180). # PROVISIONAL (R5)
const PLAYER_SPEAKER := "Tú"


static func voice_paths(voice: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	if VOICES.has(voice):
		for i in SYLLABLES_PER_VOICE:
			out.append(ASSETS_DIR + "voices/%s_%d.wav" % [voice, i + 1])
	return out


static func cue_paths(cue: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	if CUES.has(cue):
		for file: String in CUES[cue]["files"]:
			out.append(ASSETS_DIR + file)
	return out
