extends RefCounted
## What sounds exist and where they go. Data only, no playback.
##   const AudioCatalog = preload("res://game/presentation/audio/scripts/audio_catalog.gd")
## Most files are synthesized by assets_src/make_sounds.py; the vendored CC0 sounds
## (door, miss, sit, step and ui_error) are documented in assets/LICENSES.md.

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
	&"hit": {"files": ["sfx/hit.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "Vibecoding", "label": "Acierto"},
	&"miss": {"files": ["sfx/miss.wav"], "bus": &"SFX", "gain_db": 0.0, "group": "Vibecoding", "label": "Fallo"},
	&"button_press": {"files": ["sfx/button_press.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Avatar", "label": "Pulsar el botón"},
	&"step": {"files": ["sfx/step_1.wav", "sfx/step_2.wav", "sfx/step_3.wav", "sfx/step_4.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Avatar", "label": "Paso"},
	&"use_object": {"files": ["sfx/use_object.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Avatar", "label": "Usar objeto"},
	&"sit": {"files": ["sfx/sit.wav"], "bus": &"SFX", "gain_db": -1.8, "group": "Avatar", "label": "Sentarse"},
	&"stand": {"files": ["sfx/stand.wav"], "bus": &"SFX", "gain_db": -1.8, "group": "Avatar", "label": "Levantarse"},
	&"saw_cut": {"files": ["sfx/saw_cut.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "El Aserrador", "label": "Acierto: corte"},
	&"saw_jam": {"files": ["sfx/saw_jam.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "El Aserrador", "label": "Fallo: sierra trabada"},
	&"saw_victory": {"files": ["sfx/saw_victory.wav"], "bus": &"SFX", "gain_db": -0.5, "group": "El Aserrador", "label": "Reunión ganada"},
	&"saw_defeat": {"files": ["sfx/saw_defeat.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "El Aserrador", "label": "Reunión perdida"},
	&"door": {"files": ["sfx/door.wav"], "bus": &"SFX", "gain_db": -2.5, "group": "Avatar", "label": "Puerta: abrir"},
	&"door_close": {"files": ["sfx/door_close.wav"], "bus": &"SFX", "gain_db": -2.5, "group": "Puertas", "label": "Puerta: cerrar"},
	&"door_hotel_open": {"files": ["sfx/door_hotel_open.wav"], "bus": &"SFX", "gain_db": -2.5, "group": "Puertas", "label": "Puerta de hotel: abrir"},
	&"door_hotel_close": {"files": ["sfx/door_hotel_close.wav"], "bus": &"SFX", "gain_db": -2.5, "group": "Puertas", "label": "Puerta de hotel: cerrar"},
	&"door_auto_open": {"files": ["sfx/door_auto_open.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Puertas", "label": "Puerta automática: abrir"},
	&"door_auto_close": {"files": ["sfx/door_auto_close.wav"], "bus": &"SFX", "gain_db": -5.0, "group": "Puertas", "label": "Puerta automática: cerrar"},
	&"door_glass_open": {"files": ["sfx/door_glass_open.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "Puertas", "label": "Corrediza de vidrio: abrir"},
	&"door_glass_close": {"files": ["sfx/door_glass_close.wav"], "bus": &"SFX", "gain_db": -3.0, "group": "Puertas", "label": "Corrediza de vidrio: cerrar"},
	&"window_open": {"files": ["sfx/window_open.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Puertas", "label": "Ventana: abrir"},
	&"window_close": {"files": ["sfx/window_close.wav"], "bus": &"SFX", "gain_db": -4.0, "group": "Puertas", "label": "Ventana: cerrar"},
	# Opening animation (boot_intro.gd plays them itself: it runs before the AudioDirector exists).
	&"intro_letter": {"files": ["sfx/intro_letter.wav"], "bus": &"SFX", "gain_db": -11.0, "group": "Apertura", "label": "Apertura: letra que cae"},
	&"intro_jump": {"files": ["sfx/intro_jump.wav"], "bus": &"SFX", "gain_db": -12.0, "group": "Apertura", "label": "Apertura: ficha que salta"},
	&"intro_wink": {"files": ["sfx/intro_wink.wav"], "bus": &"SFX", "gain_db": -10.0, "group": "Apertura", "label": "Apertura: guiño"},
	&"intro_glasses_down": {"files": ["sfx/intro_glasses_down.wav"], "bus": &"SFX", "gain_db": -13.0, "group": "Apertura", "label": "Apertura: gafas que bajan"},
	&"intro_glasses_up": {"files": ["sfx/intro_glasses_up.wav"], "bus": &"SFX", "gain_db": -13.0, "group": "Apertura", "label": "Apertura: gafas que suben"},
	&"intro_spin": {"files": ["sfx/intro_spin.wav"], "bus": &"SFX", "gain_db": -13.0, "group": "Apertura", "label": "Apertura: giro de la chispa"},
	&"intro_snap": {"files": ["sfx/intro_snap.wav"], "bus": &"SFX", "gain_db": -11.0, "group": "Apertura", "label": "Apertura: corchetes que cierran"},
	&"intro_finale": {"files": ["sfx/intro_finale.wav"], "bus": &"SFX", "gain_db": -10.0, "group": "Apertura", "label": "Apertura: brillo final"},
}

## Groups in the order the playground shows them.
## (The other doors, group "Puertas", stay out of the playground: the sound board lists them.)
const GROUPS: PackedStringArray = ["Interfaz", "Apps del celular", "Vibecoding", "Avatar", "El Aserrador"]

## interaction_kind of the FPS controller (#44) -> cue. Kinds not listed play nothing.
## # PROVISIONAL (R1/R3: final interaction kinds)
const INTERACTION_CUES: Dictionary[StringName, StringName] = {
	&"workstation": &"sit",
	&"seat": &"sit",
	&"meeting": &"sit",
	&"stand": &"stand",
	&"device": &"use_object",
	&"consumable": &"use_object",
	&"leisure": &"use_object",
	&"sleep": &"use_object",
	&"portal": &"door",
}

## Loops of ambience and music (#186). id -> {file, bus, gain_db, label}.
## gain_db: # PROVISIONAL (R5: mix of each loop)
## Home and street sat 10 dB under their own music, which hid them: now they are ~2 dB under it.
const LOOPS: Dictionary[StringName, Dictionary] = {
	&"amb_home": {"file": "ambience/amb_home.wav", "bus": &"Ambience", "gain_db": -15.2, "label": "Casa"},
	&"amb_street": {"file": "ambience/amb_street.wav", "bus": &"Ambience", "gain_db": -16.0, "label": "Calle"},
	&"amb_office": {"file": "ambience/amb_office.wav", "bus": &"Ambience", "gain_db": -30.0, "label": "Oficina tranquila"},
	&"amb_office_active": {"file": "ambience/amb_office_active.wav", "bus": &"Ambience", "gain_db": -22.0, "label": "Oficina activa"},
	&"amb_keys_a": {"file": "ambience/amb_keys_a.wav", "bus": &"Ambience", "gain_db": -10.7, "label": "Teclados"},
	&"amb_keys_b": {"file": "ambience/amb_keys_b.wav", "bus": &"Ambience", "gain_db": -10.4, "label": "Más teclados"},
	&"amb_fan": {"file": "ambience/amb_fan.wav", "bus": &"Ambience", "gain_db": -25.6, "label": "Computadores"},
	&"amb_corporate": {"file": "ambience/amb_corporate.wav", "bus": &"Ambience", "gain_db": -24.2, "label": "Corporativo"},
	&"amb_shop": {"file": "ambience/amb_shop.wav", "bus": &"Ambience", "gain_db": -21.3, "label": "Local"},
	&"amb_ending": {"file": "ambience/amb_ending.wav", "bus": &"Ambience", "gain_db": -21.2, "label": "Desenlace"},
	&"mus_d2": {"file": "music/mus_d2.wav", "bus": &"Music", "gain_db": -11.0, "label": "Jingle de D2"},
	&"mus_ntronix": {"file": "music/mus_ntronix.wav", "bus": &"Music", "gain_db": -13.0, "label": "Ntronix"},
	&"mus_startup": {"file": "music/mus_startup.wav", "bus": &"Music", "gain_db": -12.0, "label": "Oficina Startup"},
	&"mus_enterprise": {"file": "music/mus_enterprise.wav", "bus": &"Music", "gain_db": -12.0, "label": "Oficina Enterprise", "mood": &"bright"},
	&"mus_ending": {"file": "music/mus_ending.wav", "bus": &"Music", "gain_db": -8.0, "label": "Cierre"},
	# Zone music (2026-12-16): soft background tracks of 2-3 minutes in sections, a little
	# under the shop jingles. They follow the Música slider and yield to Stopify.
	&"mus_home_day": {"file": "music/mus_home_day.wav", "bus": &"Music", "gain_db": -10.0, "label": "Casa (día)"},
	&"mus_home_night": {"file": "music/mus_home_night.wav", "bus": &"Music", "gain_db": -17.0, "label": "Casa (noche)"},
	&"mus_street_day": {"file": "music/mus_street_day.wav", "bus": &"Music", "gain_db": -12.0, "label": "Calle (día)"},
	&"mus_street_night": {"file": "music/mus_street_night.wav", "bus": &"Music", "gain_db": -13.0, "label": "Calle (noche)"},
	&"mus_freelancer": {"file": "music/mus_freelancer.wav", "bus": &"Music", "gain_db": -11.0, "label": "Oficina Freelancer"},
	# Music of the animations (2026-12-17): under the words, softer than the zone music.
	&"sto_hope": {"file": "music/sto_hope.wav", "bus": &"Music", "gain_db": -16.6, "label": "Historia: esperanza"},
	&"sto_stress": {"file": "music/sto_stress.wav", "bus": &"Music", "gain_db": -16.2, "label": "Historia: estrés"},
	&"sto_frustration": {"file": "music/sto_frustration.wav", "bus": &"Music", "gain_db": -14.8, "label": "Historia: frustración"},
	&"sto_dignity": {"file": "music/sto_dignity.wav", "bus": &"Music", "gain_db": -16.2, "label": "Historia: dignidad"},
	&"sto_goal": {"file": "music/sto_goal.wav", "bus": &"Music", "gain_db": -15.8, "label": "Historia: meta"},
	&"sto_sly": {"file": "music/sto_sly.wav", "bus": &"Music", "gain_db": -15.6, "label": "Cuento: picardía"},
	&"sto_road": {"file": "music/sto_road.wav", "bus": &"Music", "gain_db": -16.4, "label": "Cuento: camino"},
	&"sto_shore": {"file": "music/sto_shore.wav", "bus": &"Music", "gain_db": -18.2, "label": "Cuento: la otra orilla"},
	&"sto_feast": {"file": "music/sto_feast.wav", "bus": &"Music", "gain_db": -15.2, "label": "Cuento: buena vida"},
	&"sto_trouble": {"file": "music/sto_trouble.wav", "bus": &"Music", "gain_db": -15.4, "label": "Cuento: apuro"},
	&"sto_craft": {"file": "music/sto_craft.wav", "bus": &"Music", "gain_db": -17.6, "label": "Cuento: oficio"},
}

## Music of each story cinematic (CinematicScriptData.id), one loop per subtitle, following
## what the scene feels. The loops of a story share tempo and length, so they cross in time.
const STORY_BEATS: Dictionary[StringName, Array] = {
	&"intro_resignation": [&"sto_hope", &"sto_stress", &"sto_stress", &"sto_stress", &"sto_frustration",
		&"sto_frustration", &"sto_frustration", &"sto_dignity", &"sto_dignity", &"sto_goal"],
	&"aserrador_story": [&"sto_sly", &"sto_sly", &"sto_road", &"sto_road", &"sto_sly", &"sto_sly", &"sto_shore",
		&"sto_feast", &"sto_feast", &"sto_feast", &"sto_trouble", &"sto_trouble", &"sto_craft", &"sto_craft", &"sto_shore"],
}

## Places (ids: # PROVISIONAL (R1/R3: place ids of the world)). ambience: loops always on
## there; music: place music (&"" = none); music_night, when present, replaces it from
## 18:00 to 5:59 (AudioDirector.is_night_hour). Stopify covers either while a song plays.
## office: true when the stage decides the music and the employees the density.
const PLACES: Dictionary[StringName, Dictionary] = {
	&"home": {"label": "Casa", "ambience": [&"amb_home", &"amb_fan"], "music": &"mus_home_day", "music_night": &"mus_home_night", "office": false},
	&"street": {"label": "Calle", "ambience": [&"amb_street"], "music": &"mus_street_day", "music_night": &"mus_street_night", "office": false},
	&"parking": {"label": "Parqueadero", "ambience": [&"amb_street"], "music": &"mus_street_day", "music_night": &"mus_street_night", "office": false},
	&"office": {"label": "Oficina", "ambience": [&"amb_office", &"amb_fan"], "music": &"", "office": true},
	&"startup_office": {"label": "Oficina Startup", "ambience": [&"amb_office", &"amb_fan"], "music": &"mus_startup", "office": true},
	&"enterprise_office": {"label": "Oficina Enterprise", "ambience": [&"amb_office", &"amb_fan", &"amb_corporate"], "music": &"mus_enterprise", "office": true},
	&"d2": {"label": "D2", "ambience": [&"amb_shop"], "music": &"mus_d2", "office": false},
	&"ntronix": {"label": "Ntronix", "ambience": [&"amb_shop"], "music": &"mus_ntronix", "office": false},
}

## Stages (ids of the balance data: freelancer, startup, enterprise; ending for the final
## sequence). office_music / office_ambience apply inside the office. ending replaces the
## whole soundscape with its own ambience and closing music (ART-016).
## Enterprise music is bright and never changes as the end nears (ART-015).
const STAGES: Dictionary[StringName, Dictionary] = {
	&"freelancer": {"label": "Freelancer", "office_music": &"mus_freelancer", "office_ambience": []},
	&"startup": {"label": "Startup", "office_music": &"mus_startup", "office_ambience": []},
	&"enterprise": {"label": "Enterprise", "office_music": &"mus_enterprise", "office_ambience": []},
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


## Name of the player in subtitles (same as El Aserrador, #180). # PROVISIONAL (R5)
const PLAYER_SPEAKER := "Tú"


static func cue_paths(cue: StringName) -> PackedStringArray:
	var out := PackedStringArray()
	if CUES.has(cue):
		for file: String in CUES[cue]["files"]:
			out.append(ASSETS_DIR + file)
	return out
