# Fichas de personajes y vistas previas de modelos (#193)

Catálogo visual y narrativo aprobado de los 18 personajes de VibeLiving (12 clientes, 2 vendedores y 4 arquetipos de empleado), alineado con [`characters_catalog.tres`](../../../game/content/characters/characters_catalog.tres) y el inventario 3D en [`game/presentation/_models/README.md`](../../../game/presentation/_models/README.md).

Las vistas previas corresponden a los modelos `.glb` disponibles hoy como referencia visual; las prendas específicas pendientes de modelado (chaleco de D2, polo de Ntronix y blazer con portapapeles) se producirán en #173.

## Clientes de Freelancer

### Camila Téllez

![Camila Téllez (employee_f1.glb)](previews/employee_f1.png)

- **Empresa y cargo:** Taller Creativo Chispazo — Dueña y Operadora Única
- **Etapa mínima / estima inicial:** `freelancer` / 50
- **Forma de hablar:** Relajada, irónica y sincera; admite que tampoco entiende bien la jerga tech, pero necesita mostrarle gráficas presentables a su clientela.
- **Disponibilidad:** Activa casi todo el día por Chateo y frecuente en la cafetería de la esquina; es la primera en darte un encargo cuando arrancas.
- **Condiciones:** Flexible en los primeros encargos y cumplida con los pagos, aunque cuando agarra confianza empieza a pedir dashboards cada vez más ambiciosos.
- **Encargos:** Dashboard de entregas de papelería sin excusas (`freelancer_02_entregas_papeleria`); Dashboard de cotizaciones exprés para eventos del barrio (`freelancer_07_cotizaciones_barrio`); Dashboard de gastos de tinto y fotocopias (`intro_dashboard_chispazo`)
- **Modelo de referencia:** `employee_f1.glb` — Camiseta morada, jean azul y pelo largo.
- **Receta en recurso:** `base_model_id=npc_base_feminine_02`, `outfit_id=outfit_hoodie_tote`, `color_palette_id=palette_mint_amber`, `hair_id=hair_short_bob` ([`client_camila_tellez.tres`](../../../game/content/contracts/freelancer/clients/client_camila_tellez.tres))

### Damián Orjuela

![Damián Orjuela (exec_m2.glb)](previews/exec_m2.png)

- **Empresa y cargo:** Consultora Humo & Método — Director de Sinergia y Cultura
- **Etapa mínima / estima inicial:** `freelancer` / 50
- **Forma de hablar:** Habla en jerga corporativa vacía ('alinear sinergias', 'visibilidad holística') y confunde una reunión de dos horas con avance real.
- **Disponibilidad:** Vive conectado a Crews en estado 'En reunión'; escribe por Chateo quince minutos antes de terminar la jornada.
- **Condiciones:** Valora más que las curvas apunten hacia arriba que la veracidad del dato y castiga cualquier dashboard que se vea 'poco ejecutivo'.
- **Encargos:** Dashboard de productividad para empresa sin metas (`freelancer_04_productividad_sin_metas`); Dashboard ejecutivo de reuniones sobre reuniones (`freelancer_08_reuniones_crews`)
- **Modelo de referencia:** `exec_m2.glb` — Camisa clara, pantalón formal gris y gafas.
- **Receta en recurso:** `base_model_id=npc_base_masculine_02`, `outfit_id=outfit_vest_shirt`, `color_palette_id=palette_corporate_slate`, `hair_id=hair_side_part` ([`client_damian_orjuela.tres`](../../../game/content/contracts/freelancer/clients/client_damian_orjuela.tres))

### Fabio Rincón

![Fabio Rincón (anchor.glb)](previews/anchor.png)

- **Empresa y cargo:** Academia EscalaX — Fundador y Mentor de Mentalidad
- **Etapa mínima / estima inicial:** `freelancer` / 50
- **Forma de hablar:** Usa anglicismos de gurú cada tres palabras, jura que todo es 'disruptivo' y manda notas de voz de seis minutos por Chateo.
- **Disponibilidad:** Responde Chateo entre transmisiones en vivo de ScrollTok; de vez en cuando se cruza en la calle repartiendo tarjetas con código QR.
- **Condiciones:** Pide gráficas llamativas para presumir en redes, exige que todo diga 'con IA' aunque no tenga datos y cambia prioridades cada tarde.
- **Encargos:** Dashboard de métricas del curso para vender cursos (`freelancer_03_curso_de_cursos`); Dashboard predictivo con IA sin una sola base de datos (`freelancer_06_prediccion_ia_sin_datos`); Dashboard viral de embudos cuánticos para ScrollTok (`freelancer_10_embudos_scrolltok`)
- **Modelo de referencia:** `anchor.glb` — Chaqueta oscura y pantalón gris.
- **Receta en recurso:** `base_model_id=npc_base_masculine_01`, `outfit_id=outfit_blazer_sneakers`, `color_palette_id=palette_neon_pitch`, `hair_id=hair_slick_back` ([`client_fabio_rincon.tres`](../../../game/content/contracts/freelancer/clients/client_fabio_rincon.tres))

### Gladys Bermúdez

![Gladys Bermúdez (customer_f.glb)](previews/customer_f.png)

- **Empresa y cargo:** Bodega El Remate Feliz — Gerente General
- **Etapa mínima / estima inicial:** `freelancer` / 50
- **Forma de hablar:** Cercana y directa; habla con mucho cariño mientras agrega diez requisitos contradictorios al final de cada mensaje por Chateo.
- **Disponibilidad:** Atiende en horario de bodega y responde Chateo apenas cierra caja; suele pasar caminando cerca de D2.
- **Condiciones:** Pide ajustes de último minuto porque 'es solo un botoncito más', pero paga cumplido si el dashboard se entiende sin lupa.
- **Encargos:** Dashboard de pedidos con requisitos imposibles (`freelancer_01_pedidos_contradictorios`); Dashboard minimalista de inventario con todas las métricas (`freelancer_05_inventario_minimalista`); Dashboard omnicanal de fiados, domicilios y promociones (`freelancer_09_fiados_omnicanal`)
- **Modelo de referencia:** `customer_f.glb` — Blusa lavanda y pantalón beige.
- **Receta en recurso:** `base_model_id=npc_base_feminine_01`, `outfit_id=outfit_cardigan_apron`, `color_palette_id=palette_warm_terracotta`, `hair_id=hair_low_bun` ([`client_gladys_bermudez.tres`](../../../game/content/contracts/freelancer/clients/client_gladys_bermudez.tres))

## Clientes de Startup

### Valeria Montoya

![Valeria Montoya (exec_f2.glb)](previews/exec_f2.png)

- **Empresa y cargo:** NubeRápida Logística — Directora de Operaciones
- **Etapa mínima / estima inicial:** `startup` / 50
- **Forma de hablar:** Acelerada y práctica; mezcla métricas de despachos con expresiones cotidianas y siempre remata pidiendo que el tablero cargue en tiempo real sin gastar de más.
- **Disponibilidad:** Escribe por Crews desde temprano entre despachos de bodega y solicita reuniones breves de El Aserrador al mediodía.
- **Condiciones:** Exige dashboards de rutas y tiempos de entrega sin adornos innecesarios; castiga los retrasos, pero vuelve con proyectos mayores si se entrega cumplido.
- **Encargos:** Dashboard de rutas exprés para NubeRápida Logística (`startup_01_rutas_nuberapida`); Dashboard predictivo de bodegas de NubeRápida (`startup_06_bodegas_nuberapida`); Dashboard maestro de flota nacional NubeRápida (`startup_11_flota_nuberapida`)
- **Modelo de referencia:** `exec_f2.glb` — Blusa lavanda y pantalón oscuro.
- **Receta en recurso:** `base_model_id=npc_base_feminine_01`, `outfit_id=outfit_utility_jacket`, `color_palette_id=palette_logistics_cobalt`, `hair_id=hair_high_ponytail` ([`client_valeria_montoya.tres`](../../../game/content/characters/clients/client_valeria_montoya.tres))

### Sergio Benavides

![Sergio Benavides (anchor.glb)](previews/anchor.png)

- **Empresa y cargo:** FinMágica Pagos — Cofundador y Líder de Producto
- **Etapa mínima / estima inicial:** `startup` / 50
- **Forma de hablar:** Habla como si estuviera presentando ante inversionistas; cita métricas infladas y promete que cada dashboard va a revolucionar el ecosistema.
- **Disponibilidad:** Activa alertas por Crews a deshoras tras revisar métricas y suele aparecer en reuniones de negociación con poca paciencia para los detalles técnicos.
- **Condiciones:** Pide gráficas financieras llamativas con estética futurista, exige confidencialidad exagerada y negocia fuerte el plazo antes de aprobar el presupuesto.
- **Encargos:** Dashboard de transacciones sin fricción de FinMágica (`startup_02_pagos_finmagica`); Dashboard antifraude en vivo para FinMágica Pagos (`startup_08_antifraude_finmagica`); Dashboard ejecutivo Serie A para FinMágica Pagos (`startup_12_ronda_finmagica`)
- **Modelo de referencia:** `anchor.glb` — Chaqueta oscura y pantalón formal.
- **Receta en recurso:** `base_model_id=npc_base_masculine_01`, `outfit_id=outfit_turtleneck_blazer`, `color_palette_id=palette_fintech_emerald`, `hair_id=hair_textured_fade` ([`client_sergio_benavides.tres`](../../../game/content/characters/clients/client_sergio_benavides.tres))

### Paola Castañeda

![Paola Castañeda (customer_f.glb)](previews/customer_f.png)

- **Empresa y cargo:** SaludClick Bienestar — Jefa de Experiencia Digital
- **Etapa mínima / estima inicial:** `startup` / 50
- **Forma de hablar:** Amable y serena en el trato, aunque empaqueta cambios enormes de alcance como pequeños ajustes de bienestar para el tablero.
- **Disponibilidad:** Coordina entregas por Crews durante la mañana y agenda reuniones puntuales de seguimiento cuando el proyecto supera la mitad del plazo.
- **Condiciones:** Prioriza claridad visual, etiquetas amables y cero errores evidentes en pantalla; valora la buena calidad final por encima de las promesas grandilocuentes.
- **Encargos:** Dashboard de bienestar corporativo para SaludClick (`startup_03_habitos_saludclick`); Dashboard de agenda y retención para SaludClick (`startup_09_telemedicina_saludclick`)
- **Modelo de referencia:** `customer_f.glb` — Blusa lavanda, pantalón beige y pelo largo.
- **Receta en recurso:** `base_model_id=npc_base_feminine_02`, `outfit_id=outfit_soft_blazer`, `color_palette_id=palette_wellness_sage`, `hair_id=hair_shoulder_waves` ([`client_paola_castaneda.tres`](../../../game/content/characters/clients/client_paola_castaneda.tres))

### Esteban Quintero

![Esteban Quintero (employee_m1.glb)](previews/employee_m1.png)

- **Empresa y cargo:** RentaFácil Inmobiliaria — Gerente Comercial
- **Etapa mínima / estima inicial:** `startup` / 50
- **Forma de hablar:** Hablador, confianzudo y optimista; todo le parece un negocio redondo y presume sus resultados en Crews mientras pide rebajas.
- **Disponibilidad:** Aparece en Crews después de cerrar visitas comerciales y prefiere negociar cara a cara en reuniones rápidas cuando quiere apretar el precio.
- **Condiciones:** Quiere dashboards con mapas de ocupación y comparativas llamativas para convencer propietarios; si el tablero luce vacío o improvisado, su estima cae rápido.
- **Encargos:** Dashboard de arriendos relámpago de RentaFácil (`startup_04_arriendos_rentafacil`); Dashboard integral de cartera e inventario RentaFácil (`startup_10_cartera_rentafacil`)
- **Modelo de referencia:** `employee_m1.glb` — Camiseta azul y pantalón cargo.
- **Receta en recurso:** `base_model_id=npc_base_masculine_02`, `outfit_id=outfit_polo_chinos`, `color_palette_id=palette_realty_ochre`, `hair_id=hair_short_crop` ([`client_esteban_quintero.tres`](../../../game/content/characters/clients/client_esteban_quintero.tres))

### Marcela Duarte

![Marcela Duarte (exec_f1.glb)](previews/exec_f1.png)

- **Empresa y cargo:** SaborExpress Franquicias — Directora de Expansión
- **Etapa mínima / estima inicial:** `startup` / 50
- **Forma de hablar:** Directa, incisiva y con humor seco; corta la charla corporativa en seco y pregunta cuántos locales aguanta el tablero sin caerse.
- **Disponibilidad:** Envía encargos por Crews en horarios de pico comercial y exige confirmaciones rápidas antes de aprobar cualquier cambio de fecha.
- **Condiciones:** Exige métricas unificadas de ventas, mermas y tiempos de cocina por sucursal; paga muy bien los proyectos complejos si resisten su revisión.
- **Encargos:** Dashboard de cocinas y combos para SaborExpress (`startup_05_combos_saborexpress`); Dashboard de expansión de franquicias SaborExpress (`startup_07_franquicias_saborexpress`)
- **Modelo de referencia:** `exec_f1.glb` — Blusa lavanda y falda burdeos.
- **Receta en recurso:** `base_model_id=npc_base_feminine_01`, `outfit_id=outfit_structured_trench`, `color_palette_id=palette_bistro_burgundy`, `hair_id=hair_asymmetrical_bob` ([`client_marcela_duarte.tres`](../../../game/content/characters/clients/client_marcela_duarte.tres))

## Clientes de Enterprise

### Ricardo Salazar

![Ricardo Salazar (exec_m1.glb)](previews/exec_m1.png)

- **Empresa y cargo:** Banco Horizonte S.A. — Vicepresidente de Transformación Digital
- **Etapa mínima / estima inicial:** `enterprise` / 50
- **Forma de hablar:** Solemnemente burocrático; habla de gobierno del dato, comités de riesgo y sinergia estratégica para describir el mismo tablero con otra paleta.
- **Disponibilidad:** Solo se comunica mediante mensajes formales en Crews y exige reuniones de El Aserrador con agenda cerrada y puntualidad estricta.
- **Condiciones:** Pide entregables voluminosos, auditoría impecable y cero tolerancia a retrasos; sus presupuestos son los más altos si se mantiene la estima en verde.
- **Encargos:** Dashboard de atención en sucursales de Banco Horizonte (`enterprise_01_sucursales_horizonte`); Dashboard de riesgo crediticio para Banco Horizonte (`enterprise_04_riesgo_horizonte`); Dashboard global de tesorería para Banco Horizonte (`enterprise_07_tesoreria_horizonte`)
- **Modelo de referencia:** `exec_m1.glb` — Esmoquin oscuro con camisa blanca.
- **Receta en recurso:** `base_model_id=npc_base_masculine_02`, `outfit_id=outfit_tailored_suit`, `color_palette_id=palette_bank_navy`, `hair_id=hair_silver_combover` ([`client_ricardo_salazar.tres`](../../../game/content/characters/clients/client_ricardo_salazar.tres))

### Elena Villalobos

![Elena Villalobos (exec_f2.glb)](previews/exec_f2.png)

- **Empresa y cargo:** Grupo Industrial Vértice — Directora Corporativa de Innovación
- **Etapa mínima / estima inicial:** `enterprise` / 50
- **Forma de hablar:** Fría, elocuente y afilada; exige tableros de clase mundial impulsados por IA aunque los datos sigan saliendo de hojas sueltas.
- **Disponibilidad:** Lanza convocatorias por Crews para equipos completos y entra a reuniones clave para medir si tu empresa realmente soporta escala corporativa.
- **Condiciones:** Impone requisitos estrictos de calidad y volumen de trabajo; recompensa con contratos encadenados a los proveedores que no se quiebran bajo presión.
- **Encargos:** Dashboard de turnos y producción para Grupo Vértice (`enterprise_02_plantas_vertice`); Dashboard de cadena de suministro Grupo Vértice (`enterprise_05_cadena_vertice`); Dashboard corporativo total de Grupo Industrial Vértice (`enterprise_08_directorio_vertice`)
- **Modelo de referencia:** `exec_f2.glb` — Blusa lavanda y pantalón oscuro.
- **Receta en recurso:** `base_model_id=npc_base_feminine_02`, `outfit_id=outfit_executive_suit`, `color_palette_id=palette_industrial_graphite`, `hair_id=hair_sleek_chignon` ([`client_elena_villalobos.tres`](../../../game/content/characters/clients/client_elena_villalobos.tres))

### Héctor Cárdenas

![Héctor Cárdenas (exec_m2.glb)](previews/exec_m2.png)

- **Empresa y cargo:** TeleRed Nacional — Gerente Nacional de Infraestructura
- **Etapa mínima / estima inicial:** `enterprise` / 50
- **Forma de hablar:** Seco, técnico y escéptico; desconfía de las promesas de vibecoding y siempre pregunta qué pasa cuando el tablero recibe millones de eventos.
- **Disponibilidad:** Manda tickets urgentes por Crews cuando hay picos de tráfico y aparece en negociaciones para poner a prueba el plazo y el precio.
- **Condiciones:** Demanda alta exigencia técnica y plazos ajustados para su tamaño; si se falla la entrega, la penalización en estima y pago es severa.
- **Encargos:** Dashboard de cobertura y tráfico para TeleRed Nacional (`enterprise_03_trafico_telered`); Dashboard de retención de abonados TeleRed Nacional (`enterprise_06_abonados_telered`)
- **Modelo de referencia:** `exec_m2.glb` — Camisa clara, pantalón gris y gafas.
- **Receta en recurso:** `base_model_id=npc_base_masculine_01`, `outfit_id=outfit_smart_cardigan`, `color_palette_id=palette_telecom_steel`, `hair_id=hair_short_salt_pepper` ([`client_hector_cardenas.tres`](../../../game/content/characters/clients/client_hector_cardenas.tres))

## Vendedores

### Rosaura Prieto

![Rosaura Prieto (employee_f2.glb)](previews/employee_f2.png)

- **Tienda y cargo:** D2 — Cajera y Encargada de Turno
- **Forma de hablar:** Práctica, cálida y con ironía cotidiana; atiende sin perder el ritmo, recomienda Papas y Speedmin para sobrevivir la jornada y no se deja impresionar por los títulos de fundador.
- **Disponibilidad:** Atiende detrás de la caja de D2 durante el horario del barrio y recuerda qué tan seguido pasas por comida barata o energizantes.
- **Modelo de referencia:** `employee_f2.glb` — Camiseta y falda como referencia. El chaleco D2 queda pendiente para #173.
- **Receta en recurso:** `base_model_id=npc_base_feminine_01`, `outfit_id=outfit_d2_vest`, `color_palette_id=palette_d2_crimson_navy`, `hair_id=hair_tied_braid` ([`vendor_d2.tres`](../../../game/content/characters/vendors/vendor_d2.tres))

### Mateo Galindo

![Mateo Galindo (employee_m1.glb)](previews/employee_m1.png)

- **Tienda y cargo:** Ntronix — Asesor de Tecnología y Equipamiento
- **Forma de hablar:** Entusiasta y vendedor nato; te ofrece computadores, celulares, muebles y hasta una WasteStation como si cada compra te acercara al club de los fundadores exitosos.
- **Disponibilidad:** Permanece en el mostrador de Ntronix durante la jornada comercial y amplía el catálogo visible conforme desbloqueas las etapas de Startup y Enterprise.
- **Modelo de referencia:** `employee_m1.glb` — Camiseta azul como referencia. El polo de Ntronix queda pendiente para #173.
- **Receta en recurso:** `base_model_id=npc_base_masculine_01`, `outfit_id=outfit_ntronix_polo`, `color_palette_id=palette_ntronix_cyan_dark`, `hair_id=hair_spiky_short` ([`vendor_ntronix.tres`](../../../game/content/characters/vendors/vendor_ntronix.tres))

## Arquetipos de empleado

### Junior Entusiasta

![Junior Entusiasta (protagonist.glb)](previews/protagonist.png)

- **Nivel:** Junior (`junior`)
- **Forma de hablar:** Energético y optimista; llama increíble oportunidad a cualquier tablero repetitivo, celebra cada prompt en Crews y pregunta si ya somos unicornio.
- **Comportamiento en el trabajo:** Arranca el turno con mucho impulso y disciplina moderada, pero se distrae rápido con ScrollTok cuando el jefe sale de la sala; al escucharlo entrar se sobreactúa frente al monitor.
- **Modelo de referencia:** `protagonist.glb` — Buzo con capucha, jean y gafas.
- **Receta en recurso:** `base_model_id=npc_base_masculine_01`, `outfit_id=outfit_hoodie_lanyard`, `color_palette_id=palette_junior_cobalt`, `hair_id=hair_messy_curls` ([`junior_entusiasta.tres`](../../../game/content/characters/employees/junior_entusiasta.tres))

### Senior Agotado

![Senior Agotado (employee_m2.glb)](previews/employee_m2.png)

- **Nivel:** Senior (`senior`)
- **Forma de hablar:** Lacónico, cansado y sarcástico; suspira antes de responder en Crews, advierte que eso ya se rompió tres veces y toma café como si fuera salario emocional.
- **Comportamiento en el trabajo:** Mantiene alta productividad y disciplina estable incluso sin supervisión, pero acumula estrés con entregas tardías o interrupciones constantes y puede renunciar si rebasa el límite.
- **Modelo de referencia:** `employee_m2.glb` — Suéter rojo, pantalón beige y gafas.
- **Receta en recurso:** `base_model_id=npc_base_masculine_02`, `outfit_id=outfit_wrinkled_flannel`, `color_palette_id=palette_senior_charcoal`, `hair_id=hair_tired_part` ([`senior_agotado.tres`](../../../game/content/characters/employees/senior_agotado.tres))

### Experto en Parecer Productivo

![Experto en Parecer Productivo (employee_f2.glb)](previews/employee_f2.png)

- **Nivel:** Intermedio (`intermediate`)
- **Forma de hablar:** Elocuente en excusas corporativas; suelta frases inspiradoras en Crews, siempre dice estar destrabando bloqueos y deja abierta una gráfica llamativa en pantalla.
- **Comportamiento en el trabajo:** Alta dependencia de ScrollTok y baja disciplina sin supervisión: apenas el jefe sale de la habitación se encorva a ver el celular bajo el escritorio, pero al volver finge teclear con fervor.
- **Modelo de referencia:** `employee_f2.glb` — Camiseta morada, falda azul y gafas.
- **Receta en recurso:** `base_model_id=npc_base_feminine_01`, `outfit_id=outfit_smart_casual_glasses`, `color_palette_id=palette_pretend_teal`, `hair_id=hair_layered_lob` ([`experto_parecer_productivo.tres`](../../../game/content/characters/employees/experto_parecer_productivo.tres))

### Coordinador Obsesionado con Reuniones

![Coordinador Obsesionado con Reuniones (exec_f1.glb)](previews/exec_f1.png)

- **Nivel:** Intermedio (`intermediate`)
- **Forma de hablar:** Protocolario y redundante; propone hacer una reunión corta para alinear la próxima reunión en Crews y mide el progreso por cantidad de minutas enviadas.
- **Comportamiento en el trabajo:** Alta habilidad social orientada a políticas y coordinación; se luce en agendas y asignaciones, pero tiende a dispersarse cuando no hay decisiones de equipo o supervisión activa.
- **Modelo de referencia:** `exec_f1.glb` — Blusa y falda. El blazer con portapapeles queda pendiente para #173.
- **Receta en recurso:** `base_model_id=npc_base_feminine_02`, `outfit_id=outfit_blazer_clipboard`, `color_palette_id=palette_coord_plum`, `hair_id=hair_neat_bun` ([`coordinador_reuniones.tres`](../../../game/content/characters/employees/coordinador_reuniones.tres))
