# ABSURD APP

**Tecnología convivencial, fricción moral y autopsia filosófica.**

**Absurd APP** Funciona como un árbitro incómodo que obliga a quienes comparten una habitación a dejar el dispositivo unos momentos sobre la mesa, mirarse a los ojos y defender en voz alta posturas moralmente indefendibles.

La idea surge con la intención de disminuir el impacto negativo de la tecnología en las interacciones humanas. Es evidente para la mayoría de las personas que las formas de interacción en los eventos sociales han cambiado a lo largo de los años. Con la adopción de los dispositivos móviles como accesorios multifuncionales indispensables en el día a día, resulta difícil pedirle a una persona que ignore las notificaciones para prestar atención al momento presente.

Los temas de conversación, que antes eran variados y capaces de fortalecer lazos y acercar a las personas, han sido reemplazados casi en su totalidad por tendencias que cambian semana tras semana; como resultado, se empobrece y homogeneiza la diversidad y la cultura de la población. Esto deja de lado la profundización en los temas, el pensamiento crítico, las relaciones interpersonales y las cuestiones y sentimientos que nos hacen humanos.

Absurd App busca que las personas se cuestionen, miren a su alrededor y conversen sobre cuestiones inherentemente humanas; que se quiten por un momento la máscara y el velo de las tendencias actuales y que, de forma absurda, disfruten un momento más de tantos.

El sistema opera como un laboratorio social de cinco rondas. Mientras los participantes discuten, negocian lealtades y se traicionan mutuamente, un modelo de lenguaje actúa como un maquina de juegos automatizada. Sin mencionar tecnicismos ni palabras sofisticadas durante la partida, el motor evalúa las decisiones del grupo a través de diversos marcos teóricos.

Al concluir la sesión, la aplicación abandona toda cortesía y entrega a cada jugador una tarjeta con el diagnóstico satírico de su verdadera arquitectura moral (Parodia de resultado de "test de personalidad").

---

Alternativa corta:
Absurd App nace para contrarrestar el efecto de la tecnología sobre las interacciones humanas. En los eventos sociales, los móviles y las notificaciones nos sacan del presente; las conversaciones se vuelven tendencias efímeras que empobrecen la diversidad cultural y dejan fuera la profundidad, el pensamiento crítico, los vínculos y lo que nos hace humanos. La app propone lo contrario: un momento absurdo para mirar alrededor, cuestionarnos y conversar sobre lo inherentemente humano; quitarnos por un rato la máscara y el velo de lo popular para disfrutar más de los demás.

---

---

## Arquitectura y Stack Tecnológico

- **Cliente Móvil (Frontend):** Desarrollado en **Flutter (Dart)**

- **Exportación de cartas:** `RepaintBoundary` → PNG (`share_card_service.dart`), con `path_provider` para el archivo temporal y `share_plus` para la hoja nativa de compartir.

- **Sincronización de Estado (Backend):** **Firebase Realtime Database**.

- **Motor Narrativo (LLM):** Integración con API de Modelos de Lenguaje (LLM) con validación estricta de esquema JSON para generar dilemas contextuales, emitir veredictos de ronda y clasificar a cada jugador dentro de un catálogo cerrado de 16 arquetipos filosóficos.

---

## Mecánicas de Interacción

1. **Modo A — Debate Absurdo (Flujo Bifurcado):** El sistema divide a la sala en _Defensor_, _Detractor_ y _Público_. Los debatientes reciben posturas radicalmente opuestas que deben sostener a muerte.
   Durante la discusión oral, la pantalla entra en modo de bloqueo cromático (_Obsidian_) con una capa interactiva _Hold-to-Reveal_ que oculta las instrucciones a simple vista y solo las revela mientras el propietario mantiene el dedo presionado sobre su dispositivo.
2. **Modo B — Señalados (Flujo Lineal):** Todo el grupo enfrenta simultáneamente un dilema relacional o ético. Cada jugador emite primero un voto ciego (sin poder votarse a sí mismo) para señalar al integrante de la mesa que mejor encaja en la premisa. Después se revela al más señalado, la app sortea quién explica su voto primero y empieza la discusión presencial.
3. **Cierre y Diagnóstico:** Al completar las cinco rondas, el sistema cruza el historial de victorias argumentativas contra los señalamientos recibidos para asignar un arquetipo satírico exportable en formato de imagen.

---

## Estructura del Proyecto

La arquitectura del repositorio separa la documentación, los recursos gráficos y el código fuente organizado por responsabilidades funcionales:

```text
absurd_app/
├── docs/                                  # Documentación técnica del proyecto
│   ├── 01_especificacion_pantallas.md       # Idea funcional y visual de las 15 pantallas
│   ├── 02_esquema_firebase_fsm.md           # JSON en Firebase y Máquina de Estados Finitos
│   ├── 03_prompts_game_master.md            # Prompts estructurados y reglas de salida del LLM
│   └── 04_justificacion_hci.md              # Fundamentación teórica (Interacción Humano-Computadora)
│
├── assets/                                # Recursos estáticos declarados en pubspec.yaml
│   ├── icons/                               # Íconos vectoriales simples en formato SVG
│   └── images/                              # Ilustraciones editoriales PNG (3x) con canal alfa
│       ├── pensadores/                      # 14 retratos de pensadores: categorías e ilustraciones de lobby/partida
│       ├── personajes/                      # SOLO las 16 cartas del diagnóstico final
│       └── ui/                              # Ilustraciones de interfaz (cabecera, temporizador Sísifo)
│
├── lib/
│   ├── main.dart                          # Punto de entrada, inicialización de Firebase y MaterialApp
│   │
│   ├── core/                              # Núcleo transversal de diseño, constantes y widgets base
│   │   ├── constants/
│   │   │   ├── app_colors.dart            # Paleta oficial (#BCBDF0, #1D1D1F, #FAF5F0)
│   │   │   ├── game_categories.dart       # Catálogo de las 6 categorías temáticas (retratos de pensadores/)
│   │   │   ├── thinker_avatars.dart       # Catálogo de los 14 pensadores (ilustraciones)
│   │   │   ├── player_avatar_colors.dart  # Paleta de 8 colores EXCLUSIVA del fondo de PlayerAvatarIcon
│   │   │   ├── app_info_content.dart      # Textos editables de "Acerca de este juego" y "Desarrolladores"
│   │   │   └── diagnosis_catalog.dart     # Mapeo cerrado de los 16 personaje_id a assets y autores
│   │   ├── theme/
│   │   │   └── app_theme.dart             # Configuración tipográfica y estilos globales de bordes
│   │   └── widgets/                       # Componentes neobrutalistas reutilizables en toda la app
│   │       ├── brutalist_card.dart        # Contenedor estándar con borde grueso y sombra sólida
│   │       ├── brutalist_button.dart      # Botón tipo píldora en variantes Obsidian y Cream
│   │       ├── segmented_round_bar.dart   # Indicador superior de progreso (5 bloques + modo activo)
│   │       ├── hold_to_reveal_card.dart   # Capa de privacidad táctil (Listener multi-puntero)
│   │       ├── player_avatar_icon.dart    # Avatar vectorial del jugador (CustomPainter, color por jugador)
│   │       ├── aparicion_animada.dart     # Entrada escalonada (AnimatedOpacity + AnimatedSlide)
│   │       └── exit_confirm_dialog.dart   # Modales de confirmación para PopScope y cierre de sala
│   │
│   ├── models/                            # Estructuras de datos tipadas (serialización fromJson/toJson)
│   │   ├── room_model.dart                  # Representación del nodo /salas/{pin}, config y estado
│   │   ├── player_model.dart                # Datos del participante, rol actual y métricas acumuladas
│   │   ├── round_model.dart                 # Estructura de ronda, posturas, votos y veredicto IA
│   │   └── diagnosis_model.dart             # Modelo de carta coleccionable del diagnóstico final
│   │
│   ├── services/                          # Capa de comunicación externa y lógica de negocio
│   │   ├── firebase_room_service.dart       # Gestión de salas, validación de PIN, votos y limpieza
│   │   ├── llm_game_master_service.dart     # Cliente Groq → OpenRouter → banco local (3 prompts, JSON validado)
│   │   └── share_card_service.dart          # Renderizado de widget a PNG y hoja nativa de compartir
│   │
│   └── features/                          # Módulos de interfaz divididos por flujo de usuario
│       ├── game_router/
│       │   ├── data/
│       │   │   └── mock_partida_controller.dart # Controlador simulado de la partida (ambos modos)
│       │   └── room_state_router.dart     # Raíz que elige pantalla por (modo_ronda_actual, fase_actual)
│       ├── lobby/                         # Grupo 1: Entrada, creación y salas de espera
│       │   ├── home_screen.dart           # Pantalla principal (Crear Sala / Unirse a Sala)
│       │   ├── host_setup_screen.dart     # Configuración de sala, categorías, modos y tiempo
│       │   ├── host_waiting_room_screen.dart    # Sala de espera del anfitrión con PIN y control de inicio
│       │   ├── player_join_screen.dart    # Formulario de ingreso mediante PIN de 4 dígitos
│       │   └── player_waiting_room_screen.dart  # Sala de espera del invitado con resumen de reglas
│       ├── debate/                        # Grupo 2: Flujo bifurcado del modo Debate Absurdo
│       │   ├── widgets/
│       │   │   └── debate_role_visuals.dart     # Título, instrucción e ilustración de cada rol
│       │   ├── debate_role_screen.dart    # Modal de ayuda, dilema → rol → duelo escalonados y auto-inicio en 7 s
│       │   ├── debate_timer_screen.dart   # Cronómetro con Hold-to-Reveal por rol (postura / dilema + consejos)
│       │   └── debate_decision_screen.dart # Votación del público y pantalla de espera de debatientes
│       ├── senalados/                     # Grupo 3: Flujo lineal del modo Señalados
│       │   ├── senalados_voting_screen.dart     # Modal de ayuda, dilema → candidatos → botón escalonados y voto ciego
│       │   └── senalados_discussion_screen.dart # Careo sin spoiler: VOTOS EMITIDOS, 13 s y consenso Listo
│       ├── shared_round/                  # Vistas compartidas entre ambos modos de juego
│       │   └── round_results_screen.dart  # Conteo de votos/señalamientos, veredicto IA y cierre tras ronda 5
│       └── diagnosis/                     # Grupo 4: Resolución filosófica de la partida
│           ├── data/
│           │   └── mock_diagnosis_controller.dart # Diagnóstico simulado: 1 protagonista con carta + veredictos breves
│           ├── final_diagnosis_screen.dart      # Scroll vertical: carta protagonista, exportación y resto de la mesa
│           └── widgets/
│               └── trading_card_widget.dart     # Anatomía visual de la carta coleccionable
│
└── pubspec.yaml                           # Declaración de dependencias y rutas de assets
```

---

### Avatares de jugador (`PlayerAvatarIcon`)

- Los jugadores no usan imágenes: `PlayerAvatarIcon` (`lib/core/widgets/player_avatar_icon.dart`) dibuja con `CustomPainter` un círculo con contorno `Obsidian` (2.5 px), relleno del color del jugador y un busto minimalista `Cream` delineado en `Obsidian` (2 px). Acepta `size` (24, 36, 48, 64…) y escala los trazos.
- **Paleta exclusiva de avatares** (`PlayerAvatarColors`, `lib/core/constants/player_avatar_colors.dart`): rosa pastel `#F4A6C0`, amarillo cálido `#FFD166`, verde menta `#6BCB77`, coral `#FF7B54`, azul cielo `#74C0FC`, lavanda `#BCBDF0`, morado suave `#C792EA` y obsidiana `#1D1D1F`. Es la **única** excepción a la restricción cromática y solo vale para el relleno de `PlayerAvatarIcon`.
- Cada jugador que entra recibe el primer índice libre (`avatarColorIndex`, único por sala), que se guarda en `/jugadores/{uid}/avatar_color_index`.

### Flujo de Debate Absurdo (resumen)

- **`DebateRoleScreen`:** al entrar se abre solo el modal de ayuda del modo, con la casilla **"No volver a mostrar"** (preferencia de sesión en `MockPartidaController.ocultarAyudaDebate`; el `?` manual sigue disponible). Al cerrarlo aparecen escalonados *El dilema* → 750 ms → *Tu rol* → 750 ms → *¿Quién abre el debate?* (el duelo resalta al primer orador a los 900 ms). Entonces el anfitrión ve **"Iniciar debate (7s)"**: cuenta regresiva de 7 s que avanza sola a `debate` al llegar a 0 (o antes, si se pulsa) y se pausa mientras el `?` está abierto. La postura **ya no** se muestra aquí.
- **`DebateTimerScreen`:** todos los jugadores tienen la misma superficie Hold-to-Reveal expandida. Defensor/Detractor revelan su **postura secreta**; el Público revela el **dilema** y tres **consejos de jurado** fijos (*"Elige a quien argumenta mejor, no a quien tiene razón."*, *"Si alguien acapara más tiempo del debido, párenlo."*, *"Premia la creatividad para sostener lo indefendible."*).

### Flujo de Señalados y cierre (resumen)

- **`SenaladosVotingScreen`:** mismo onboarding que el debate: modal automático con *"No volver a mostrar"* (`ocultarAyudaSenalados`) y aparición escalonada dilema → 750 ms → candidatos → 750 ms → botón de voto.
- **`SenaladosDiscussionScreen` (careo sin spoiler):** dilema arriba, bloque `VOTOS EMITIDOS` con *"¿Quieren justificar su voto?…"*, *"Este es el momento"* y el reloj **"Tienen 13s"**. Se revela en `RoundResultsScreen` cuando toda la mesa pulsa **"Listo para revelar (x de N listos)"** o cuando el reloj llega a 0 s.
- **`FinalDiagnosisScreen`:** **1 protagonista por partida** (mayor debates ganados + señalamientos) recibe la carta coleccionable con personaje; el resto aparece en **"EL RESTO DE LA MESA"** con `SIN ARQUETIPO • PERFIL BAJO` y un comentario satírico breve.

### Regla de assets

- `assets/images/pensadores/`: 14 retratos en tinta negra (fondo transparente). Se usan para categorías, el fondo del Home y cualquier ilustración del lobby o la partida (incluido el pensador rotativo de *"EL PÚBLICO DELIBERA"*). **Ya no** son avatares de jugador.
- `assets/images/personajes/`: reservada **exclusivamente** para las 16 cartas del diagnóstico final (`DiagnosisCatalog`, `FinalDiagnosisScreen`, `TradingCardWidget`).

---

## Configuración de Prompts y Flujo del Game Master (IA)

### Mapa de archivos

| Ruta | Qué se configura |
| :--- | :--------------- |
| `lib/services/llm_game_master_service.dart` | System prompts de `generarRonda` (`promptRonda`), `generarVeredictoRonda` (`promptVeredicto`) y `generarDiagnosticoFinal` (`promptDiagnostico`); mapa operativo de las 6 temáticas (`tematicas`); ejemplos *few-shot* de cada modo dentro de `promptRonda`; perfiles conductuales de los personajes (`perfilesPersonaje`); parámetros del modelo (`temperatura`, `timeout`, `maxTokens`, modelos de Groq y OpenRouter); reglas de validación (`validarRonda`, límites `maxDilema`, `maxDilemaSenalados`, `maxPostura`, `maxVeredicto`, `maxDiagnostico`, `maxComentario`, filtro de filósofos y términos académicos) y banco local de respaldo (`_BancoLocal`). |
| `lib/core/constants/diagnosis_catalog.dart` | Catálogo cerrado de los 16 `personaje_id` (`DiagnosisCatalog.characters`): título, filósofo, marco teórico, descripción de respaldo y ruta del PNG en `assets/images/personajes/<id>.png`. El prompt de diagnóstico construye su lista de IDs a partir de este mapa. |
| `env.json` / `env.example.json` | `GROQ_API_KEY`, `GROQ_MODEL` (opcional; por defecto `openai/gpt-oss-120b`) y `OPENROUTER_API_KEY`. `env.json` está ignorado por git y se inyecta con `--dart-define-from-file=env.json`; `env.example.json` es la plantilla versionada, sin claves reales. |
| `docs/03_prompts_game_master.md` | Documentación vigente de los prompts (copia literal), contratos JSON de entrada y salida, temáticas, reglas de validación y jerarquía de respaldo. |

**Sincronización obligatoria.** Cualquier cambio manual en los prompts, en las temáticas o en los `personaje_id` debe reflejarse en el mismo cambio en `lib/core/constants/diagnosis_catalog.dart` y en `docs/03_prompts_game_master.md`. Un ID nuevo o renombrado también requiere su PNG en `assets/images/personajes/` y su entrada en `perfilesPersonaje`. Las pruebas de `test/llm_game_master_service_test.dart` fallan si el catálogo y `perfilesPersonaje` divergen, o si las temáticas no coinciden con `GameCategories`.

### Qué hace la aplicación con las respuestas del modelo

1. **Parseo, validación y respaldo en cascada.** Cada respuesta se limpia (sin cercas Markdown), se decodifica como JSON y se valida contra su contrato: campos obligatorios, longitud máxima, formato por modo (en Señalados, pregunta que empieza con *"¿Quién de esta mesa..."* o *"¿Quién de aquí..."*; en debate, afirmación con dos posturas distintas), dilemas no repetidos y ausencia de filósofos durante las rondas. Si la llamada o la validación fallan, se pasa al siguiente eslabón: `openai/gpt-oss-120b` → `openai/gpt-oss-20b` (solo ante `429` o `5xx`) → OpenRouter (`meta-llama/llama-3.3-70b-instruct:free`, si hay clave) → banco local. Los errores HTTP se registran con `debugPrint` junto con el cuerpo de la respuesta. Sin claves configuradas, el banco local responde de inmediato y el juego funciona offline.
2. **Precarga e inyección en las rondas.** `MockPartidaController` pide el dilema de la ronda 1 al iniciar la partida y precarga en segundo plano el de cada ronda siguiente mientras se muestran los resultados, con una sola temática por ronda y el historial de dilemas ya jugados. `dilema`, `postura_defensor` y `postura_detractor` se inyectan en las pantallas de ronda (`DebateRoleScreen`, `DebateTimerScreen`, `DebateDecisionScreen`, `SenaladosVotingScreen`, `SenaladosDiscussionScreen`). Al cerrar cada votación se pide el `veredicto`, que se muestra en `RoundResultsScreen`. Si una respuesta no ha llegado cuando hace falta, `RoomStateRouter` muestra `CargaGameMasterScreen`.
3. **Diagnóstico final.** Flutter calcula al protagonista (mayor debates ganados + señalamientos) antes de llamar al modelo y lo envía como `protagonista_id`; el modelo solo le asigna un `personaje_id`, redacta su diagnóstico y su frase lapidaria, y escribe los comentarios de los secundarios. `MockDiagnosisController` cruza el `personaje_id` con `DiagnosisCatalog` (un ID fuera de catálogo se reemplaza por `rebelde_absurdo`) para construir la carta coleccionable: título, filósofo, PNG, rareza, número de carta y métricas calculadas en Flutter. Los demás jugadores aparecen en *"EL RESTO DE LA MESA"* con su comentario breve; a quien el modelo omita se le asigna uno del banco local.

---

## Requisitos Previos y Ejecución Local

### Requisitos del Entorno

- **Flutter SDK:** Versión 3.19.0 o superior.
- **Dart SDK:** Versión 3.3.0 o superior.
- **Entorno de Ejecución:** Dispositivo físico Android/iOS con depuración USB habilitada, emulador configurado o entorno de escritorio nativo (Linux/macOS/Windows) para pruebas rápidas de interfaz.
- **Credenciales de Servicios:** Archivo de configuración de Firebase (`google-services.json` para Android / `GoogleService-Info.plist` para iOS) y clave de API del proveedor LLM (requeridos una vez integrados los servicios en `lib/services/`).

### Instalación y Despliegue

1. **Clonar el repositorio:**

   ```bash
   git clone [https://github.com/555Rocket555/Absurd_app.git](https://github.com/555Rocket555/Absurd_app.git)
   cd Absurd_app
   ```

2. **Descargar dependencias aisladas del proyecto:**

   ```bash
   flutter pub get
   ```

3. **Configurar las claves del LLM (opcional):** copiar `env.example.json` a `env.json` (ignorado por git) y completar `GROQ_API_KEY` y, como respaldo, `OPENROUTER_API_KEY`. Sin claves, el Game Master usa su banco local y el juego funciona offline.

4. **Verificar dispositivos disponibles:**

   ```bash
   flutter devices
   ```

5. **Compilar y ejecutar en modo desarrollo** (`.vscode/launch.json` ya incluye el argumento):
   ```bash
   flutter run --dart-define-from-file=env.json
   ```

---

## Convenciones de Desarrollo en Equipo

Para evitar colisiones en el árbol de código durante el desarrollo paralelo, cada integrante trabaja sobre ramas independientes (`feat/backend-ia`, `feat/lobby-diagnosis`, `feat/gameplay-modes`) antes de integrar cambios mediante _Pull Requests_ hacia `main`:

- **Control de Navegación:** Ninguna pantalla de juego activo (`lib/features/debate/`, `lib/features/senalados/`, `lib/features/shared_round/`) debe utilizar `Navigator.push` manual. Toda transición entre fases ocurre exclusivamente reactiva a los cambios en `/salas/{pin}/estado`.
- **Protección de Sesión:** Toda pantalla con estado activo en la base de datos debe implementar `PopScope` (`canPop: false`) para interceptar el gesto o botón físico de retroceso del sistema operativo y ejecutar la limpieza correspondiente en Firebase.
- **Restricción Cromática:** Queda prohibido introducir colores fuera de `AppColors` (`#BCBDF0`, `#1D1D1F`, `#FAF5F0`), degradados o sombras difuminadas en los componentes de interfaz. Única excepción: los 8 colores de `PlayerAvatarColors`, solo como relleno de `PlayerAvatarIcon`.
