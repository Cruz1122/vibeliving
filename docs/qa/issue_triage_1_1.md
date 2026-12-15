# Issue triage for 1.1 (T-615)

Written report only. **No issue was closed, labelled or commented on.** The triage comes from the audit shard A27 (issues checked against the code at `6054857c`). All 55 issues in the tables were still open when this report was written, and no other issue was open. Each proposed action below is for the repository owner to approve and apply by hand.

## How to read this

- **Depth** is how far the audit checked: `V` traced the identifier or behaviour in code, `S` only confirmed the file exists (not read end to end, values not re-verified), `D` checked docs only.
- Close an issue only after the PR that owns the fix is merged, then paste its link into the comment. Issues with depth `S` need a quick look at the cited file before closing.
- Comments are drafted in Spanish because the issues are in Spanish. `<PR>` is the merged pull request to link.

## Draft comments

- **Close, shipped:** «Esto ya está implementado en `release/1.1` (evidencia: _<evidence column>_, PR <PR>). Cierro el issue.»
- **Close, text obsolete:** «Se implementó, pero el texto del issue describe una decisión anterior (_<what changed>_). Se cierra como hecho; la decisión vigente está en `docs/design/` (PR <PR>).»
- **Keep open, owned by a 1.1 task:** «Sigue abierto: lo cubre la tarea _<task>_ de `release/1.1-hardening` (PR <PR>). Queda pendiente: _<what is left>_.»

## Close as shipped (36)

| # | Title | Depth | Evidence |
|---|---|---|---|
| 4 | [EJEMPLO — R1 / Dev] Verificar flujo completo de CI, reglas de ramas y contrato de integración | D | all boxes checked |
| 35 | [R2-01] [Contrato] Estado del personaje: cuatro barras y atributos | S | gameplay_vitals contract + vitals_state.gd exist |
| 36 | [R2-02] Módulo `vitals`: estado de barras y atributos con pruebas unitarias | S | game/gameplay/vitals/vitals_state.gd + tests |
| 47 | [R1-09] [Contrato] ADR sobre Git LFS para modelos, audio y texturas | D | docs/adr/0004_git_lfs_and_blender_asset_policy.md |
| 101 | [R1-12] Exportación reproducible de demo para Linux (x86_64) | V | export_linux.yml, Linux preset in export_presets.cfg, tools/export_demo.py |
| 110 | [R1-15] Integrar el día 1 de Freelancer de punta a punta | V | main.tscn runs; test_r2_gameplay_integration exists; see A27-007 (rule violated, see T-135) |
| 113 | [R1-18] Integrar Enterprise, los 14 días y el final | S | ending_triggered + FINISHED save status (app_root 873-892); day-13 test in tests/integration |
| 118 | [R2-14] Suscripciones de herramientas por estación cada 5 días | S | economy/company state + tests; values not re-verified |
| 119 | [R2-15] Empleados: contratar, asignar, producir y cobrar nómina | S | game/gameplay/company/employee_state.gd |
| 120 | [R2-16] Ascensos por pago fijo y cuenta regresiva del final | V | company_progression.gd fees 5000/100000, ENDING_DELAY_DAYS 14, ending once |
| 121 | [R2-17] Reglas de El Aserrador: cada frase cambia una condición del encargo | S | meetings/aserrador_rules.gd, aserrador_meeting.gd |
| 122 | [R2-18] Bienestar: tasas de las cuatro barras y bufo de elucubración | S | wellbeing_cycle.gd; bar ranges not re-verified |
| 124 | [R2-20] Políticas de Enterprise: aceptar y asignar encargos solos | V | enterprise_policies.gd: roles, 5%+0.4/pt+10, cap 50%, tests |
| 126 | [R3-12] Casa de Freelancer y calle con las cuatro puertas | S | street + house in model_playtest_map; six ids partly (shop ids, door_* seen) |
| 127 | [R3-13] Edificio Startup de dos pisos, vacío y recorrible | S | two_story_house office, building_room.gd room_id |
| 128 | [R3-14] Colocar estaciones y muebles comprados | S | game/world/placement/furniture_placement.gd (signal `confirmed`, not `station_placed`) |
| 129 | [R3-15] Empleados en la oficina: trabajar, distraerse y sobresaltarse | S | office_worker.gd update_shift(on_shift, distracted, working) |
| 130 | [R3-16] Edificio Enterprise de tres pisos | S | three_story_luxury_building EnterpriseOffice |
| 131 | [R3-17] Interiores de D2 y Ntronix con vendedor y exhibidores | S | D2 / Ntronix interiors, shop_d2 / shop_ntronix ids |
| 132 | [R3-18] Día y noche visibles en la calle | S | world/visuals/day_night_cycle.gd, street_lamp_*.gd |
| 151 | [R1-20] Controles de exploración según el GDD: correr, saltar y aviso «E · Interactuar» | V | fps_controller run/jump, input_bindings, interaction_prompt.gd; E prompt is a keycap label, reticle label hidden by design |
| 153 | [R1-22] Preferencias guardadas aparte: volumen, sensibilidad y campo de visión | V | user://settings.cfg (player_preferences.gd), audio_buses.gd ensure_buses, per-channel volume signals |
| 156 | [R1-25] Integrar ocio y descanso: consumibles, vaper, ducha y WasteStation | S | leisure/consumables/wastestation wired in session_flow |
| 157 | [R1-26] Integrar reuniones diarias, cambios de alcance y sucesos inesperados | S | daily_meetings, scope_changes, unexpected_events, appointments wired |
| 162 | [R2-25] Reuniones diarias: generar, saltar y delegar | S | daily_meetings.gd |
| 163 | [R2-26] Cambios de alcance en un proyecto activo | V | scope_changes.gd chance 0.25, +25% price |
| 164 | [R2-27] Sucesos inesperados: caída de IA, ausencia, requisitos y conexión | V | unexpected_events.gd first_day, event_started; no power-outage event |
| 166 | [R2-29] Empleados: cuatro barras, experiencia y efecto diario en la calidad | S | employee_vitals_config.gd, employee_state.gd |
| 167 | [R2-30] Pruebas de reglas límite: saldo, etapas y trabajo a mano | S | tests/integration/test_boundary_rules.gd, test_balance_abuses.gd |
| 170 | [R3-21] Ducha instalable, cama y consola WasteStation | S | ntronix_ducha/wastestation products, shower id in world |
| 171 | [R3-22] Decoración libre en la casa y las oficinas | S | decor products (posters, plants, lamps), placement saved via inventory |
| 172 | [R3-23] Peatones y cliente del día en la calle | S | MannequinPedestrian/PedestrianNetwork spawned (model_playtest_map 267); client_visits.gd |
| 173 | [R3-24] Clientes y vendedores: variantes del modelo base con reacciones | S | play_reaction in sawing_meeting_backdrop.gd |
| 174 | [R3-25] Manos en primera persona, objetos en la mano y animaciones de uso | S | game/world/first_person/viewmodel.* + tests/integration viewmodel tests |
| 207 | [R2-31] Guardar y cargar el estado de gameplay: `to_save()` y `from_save()` en cada módulo | V | to_save/from_save in all listed gameplay modules (rg) |
| 209 | [R1-27] Integrar el guardado: montar la sesión, Continuar y partida nueva | V | session_flow save_service wiring, continue_requested→_prepare_continue, CORRUPT status; test_game_save_round_trip |

## Close as shipped, but edit the text first (4)

The feature exists; the issue body still states a retired decision.

| # | Title | Depth | What is stale |
|---|---|---|---|
| 137 | [R4-29] Pantalla de tienda: comprar y vender en D2 y Ntronix | V | shop.gd, sell_panel.gd; Human retired (OQ via #144) |
| 158 | [R2-21] Consumibles: papas, Speedmin y Human | V | consumables_inventory.gd; Human removed ("Human was removed from this catalog") |
| 159 | [R2-22] Vaper, ducha y resistencia a la dopamina | S | wellbeing/dopamine_resistance.gd, shower() in wellbeing_cycle |
| 160 | [R2-23] Ocio que acelera el tiempo: ScrollTok y WasteStation | V | leisure_state.gd: ScrollTok ramps x1→x2.5 over 75 s (OQ-32), not x2→x8 |

## Keep open (15)

| # | Title | Verdict | Depth | Owning 1.1 task | What is left |
|---|---|---|---|---|---|
| 125 | [R3-11] Dejar la PR #103 de modelos lista para fusionar | PARTIAL | V | T-616 (PR merge state still unknown) | no .zip tracked; 21 files with spaces (A27-012); PR merge state unknown |
| 143 | [R4-35] [SM] Review final y acta de entrega | NOT-STARTED | D | T-606 | no acta (A27-002, A27-011) |
| 149 | [R5-18] Prueba de aceptación T01 a T11 sobre el build exportado | NOT-STARTED | D | T-606 | A27-002 |
| 155 | [R1-24] Fijar la versión exacta del motor y medir el build en equipos reales | PARTIAL | V | T-607 | engine pinned 4.7.2 everywhere; zero measurement logs (A27-003) |
| 168 | [R3-19] Tienda de barrio y parqueadero | NOT-STARTED | V | T-516 | no neighbourhood shop (A27-006); parking lot done |
| 169 | [R3-20] Mesa de reuniones y reunión sentada en primera persona | PARTIAL/DONE | S | other shards (user reports a broken setup) | mesa_reuniones product, meeting_furniture.gd; user reports setup broken → other shards |
| 175 | [R3-26] Revisión de arte: estilo low poly, registro de modelos generados con IA y set del epílogo | NOT-STARTED | D | T-602, T-603 (the AI-model register section exists; R3 must fill it) | AI-model register absent; registry rows blocked (A27-001) |
| 176 | [R4-36] Revisar el celular contra el catálogo: cuatro apps, LinkedOut y Stopify | PARTIAL | V | T-541 | six apps, GDD says 4/5 (A27-009) |
| 178 | [R4-38] Revisión de estilo: una tipografía, una selección y barras que se leen sin color | PARTIAL | S | T-617 | one theme font (Fredoka) with documented Jersey 10 exception in test_one_style; logo PNG exists; grayscale/polarity criterion NOT verified |
| 190 | [R4-50] Portada, capturas reales y clips de promoción | PARTIAL | D | T-610 (itch page only; the clips stay open) | covers done, no clips (A27-010) |
| 197 | [R5-26] Correr la prueba con cinco personas y escribir el informe | NOT-STARTED | D | T-608 | A27-005 |
| 199 | [R5-28] Auditoría: el jugador nunca pierde ni queda obligado | NOT-STARTED | D | T-605 | A27-004 |
| 200 | [R5-29] Auditoría: la sátira existe como mecánica y nada avanza con el juego cerrado | NOT-STARTED | D | T-605 | A27-004 |
| 201 | [R5-30] Auditoría: sin red, sin pagos, gratis y en español | NOT-STARTED | D | T-605 | A27-004 |
| 202 | [R5-31] Página de itch.io: descripción, texto promocional y advertencia de contenido | NOT-STARTED | D | T-610 | A27-010 |

## Not covered

- Depth `S` and `D` rows (and #4) were not exercised in the game; read the cited file before closing.
- A27-011 says five issues carry `status:in-progress`. A read-only `gh issue list` found four: #4, #35, #47 and #101 (all four are in the "Close as shipped" table). Drop the label when you close them.
- Nothing was changed on GitHub. Re-run `gh issue list` before applying anything: the board may have changed since this report.
