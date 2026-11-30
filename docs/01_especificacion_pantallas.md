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

- **Sincronización de Estado (Backend):** **Firebase Realtime Database**.

- **Motor Narrativo (LLM):** Integración con API de Modelos de Lenguaje (LLM) con validación estricta de esquema JSON para generar dilemas contextuales, emitir veredictos de ronda y clasificar a cada jugador dentro de un catálogo cerrado de 16 arquetipos filosóficos.

---

## Mecánicas de Interacción

1. **Modo A — Debate Absurdo (Flujo Bifurcado):** El sistema divide a la sala en _Defensor_, _Detractor_ y _Público_. Los debatientes reciben posturas radicalmente opuestas que deben sostener a muerte.
   Durante la discusión oral, la pantalla entra en modo de bloqueo cromático (_Obsidian_) con una capa interactiva _Hold-to-Reveal_ que oculta las instrucciones a simple vista y solo las revela mientras el propietario mantiene el dedo presionado sobre su dispositivo.
2. **Modo B — Señalados (Flujo Lineal):** Todo el grupo enfrenta simultáneamente un dilema relacional o ético. Cada jugador emite primero un voto ciego para señalar al integrante de la mesa que mejor encaja en la premisa, seguido del revelado de resultados y la discusión presencial.
3. **Cierre y Diagnóstico:** Al completar las cinco rondas, el sistema cruza el historial de victorias argumentativas contra los señalamientos recibidos para asignar un arquetipo satírico exportable en formato de imagen.

---

## Especificación de Pantallas

> **Estrategia Mock-First.** Cada grupo de pantallas se construye y valida visualmente contra un controlador simulado (`lib/features/<modulo>/data/mock_<modulo>_controller.dart`) cuyos campos replican el esquema de Firebase (`docs/02_esquema_firebase_fsm.md`). Al conectar el backend solo se sustituye el controlador; las pantallas no cambian.

| Estado | Significado |
| :----- | :---------- |
| ✅ | Implementada y validada con controlador `mock_*` (pendiente de verificación en dispositivo físico) |
| ⏳ | Pendiente |

### Convenciones visuales y de navegación (aplican a todas las pantallas)

- **Paleta estricta:** solo `AppColors.lavender` (`#BCBDF0`), `AppColors.obsidian` (`#1D1D1F`) y `AppColors.cream` (`#FAF5F0`). Sin degradados ni sombras difusas.
- **Excepción única — paleta de avatares:** `PlayerAvatarColors` (`lib/core/constants/player_avatar_colors.dart`) define 8 colores que **solo** pueden usarse como relleno de fondo de `PlayerAvatarIcon`. Ninguna otra superficie, texto o borde los usa.

  | Índice | Color | Hex |
  | :----: | :---- | :-- |
  | 0 | Rosa pastel | `#F4A6C0` |
  | 1 | Amarillo cálido | `#FFD166` |
  | 2 | Verde menta | `#6BCB77` |
  | 3 | Coral | `#FF7B54` |
  | 4 | Azul cielo | `#74C0FC` |
  | 5 | Lavanda | `#BCBDF0` |
  | 6 | Morado suave | `#C792EA` |
  | 7 | Obsidiana | `#1D1D1F` |

  Cada jugador que entra a la sala recibe automáticamente el primer índice libre (`PlayerAvatarColors.siguienteLibre`), así que el color es único por sala; se guarda en `/jugadores/{uid}/avatar_color_index`.
- **Sombras geométricas reales:** `BrutalistCard` y `BrutalistButton` dibujan la sombra como un segundo contenedor dentro de un `Stack` (`Positioned.fill` + `Transform.translate` desplazado `(4, 4)`). **Nunca** se usa `BoxShadow`. Si la superficie es `Obsidian`, la sombra es `Cream` con borde `Obsidian`. `BrutalistCard` acepta `borderColor` y `shadowColor` opcionales para tarjetas montadas sobre lienzos `Obsidian` (p. ej. contorno `Cream`, sombra `Lavender`).
- **Contraste de ilustraciones:** las caricaturas son trazos en tinta negra con fondo transparente. Sobre superficies `Obsidian` siempre se montan dentro de un medallón `Lavender` (`IllustrationMedallion`).
- **`BrutalistCard` respeta el tamaño de su padre** (`Stack` con `StackFit.passthrough`): dentro de un `Expanded` o de una columna `stretch` ocupa todo el ancho asignado en lugar de encogerse a su contenido.
- **Regla estricta de carpetas de imágenes:**

  | Carpeta | Contenido | Uso permitido |
  | :------ | :-------- | :------------ |
  | `assets/images/pensadores/` | 14 retratos en tinta negra con fondo transparente: `bandura`, `bauman`, `beauvoir`, `camus`, `foucault`, `greene`, `haidt`, `kant`, `kohlberg`, `marx`, `mill`, `nietzsche`, `sartre`, `schopenhauer` | Ilustraciones (`ThinkerAvatars`, `lib/core/constants/thinker_avatars.dart`): categorías, fondo del Home, rol, espera rotativa de `EL PÚBLICO DELIBERA`, empates y cualquier ilustración de lobby y partida. **Ya no** son avatares de jugador (ver `PlayerAvatarIcon`) |
  | `assets/images/personajes/` | 16 cartas coleccionables (`personaje_id`) | **Exclusivamente** el diagnóstico final: `DiagnosisCatalog`, `FinalDiagnosisScreen` y `TradingCardWidget` |

  Los avatares de jugador son vectoriales (`PlayerAvatarIcon`) y no usan ninguna carpeta de imágenes. Un test (`test/debate_flow_test.dart`) falla si algún archivo fuera de `diagnosis` referencia `personajes/`.
- **Salida segura:** toda pantalla con estado activo intercepta el gesto/botón de retroceso con `PopScope(canPop: false)` y confirma con `showBrutalistConfirmDialog`.
- **Navegación:** imperativa (`Navigator`) solo en el lobby. Desde *Comenzar Partida*, las pantallas cambian exclusivamente cuando cambia `/salas/{pin}/estado` (`RoomStateRouter`).

---

### Grupo 1 — Lobby (`lib/features/lobby/`)

#### 1.1 `HomeScreen` ✅
- **Fondo:** entre **10 y 12** retratos flotantes de `pensadores/`, sin interacción, **sorteados en cada apertura** de la app: en `initState()` un `Random()` elige la cantidad (10–12), baraja los 14 pensadores y fija para cada uno desplazamiento, escala (`0.85`–`1.15`), giro (`−0.14`–`+0.14` rad) y **opacidad propia entre `0.78` y `0.90`** (alto contraste), así que la composición es asimétrica y distinta cada vez.
  - **Zonas seguras medidas:** tras el primer frame se miden (con `GlobalKey`) la tarjeta `ABSURD APP`, los dos botones y la fila de enlaces. Hay tres zonas con 10 px de margen: **superior** (barra de estado → tarjeta), **media** (tarjeta → *Crear Sala*) e **inferior** (*Unirse a Sala* → enlaces). Cada zona se divide en una rejilla de celdas disjuntas (columnas de ≥ 72 px, mínimo 4; hasta 3 filas; se descartan celdas de menos de 44 px) y los pensadores se reparten en proporción a la capacidad de cada zona, en celdas elegidas al azar. El tamaño se acota para que la caja **ya rotada** a escala máxima quepa entera en su celda: ninguno se superpone con la tarjeta, los botones ni los enlaces (lo verifica un test a 360 × 640 y 412 × 915). Se vuelve a medir si cambia el tamaño de la pantalla.
  - **Aparición escalonada:** fundido del **bloque superior** primero (0–55 % de 1.3 s) y, instantes después, del **bloque inferior** (zonas media e inferior, 40–100 %).
- **Jerarquía vertical** (espaciadores **3 : 2 : 4**): el logotipo `ABSURD` + bloque `Obsidian` rotado `APP` (dentro de una `BrutalistCard`) queda en el tercio superior; **Crear Sala** y **Unirse a Sala** suben al centro-bajo, cerca del logo, sin hueco intermedio; los enlaces quedan anclados al pie.
- Acciones: **Crear Sala** (→ `HostSetupScreen`) y **Unirse a Sala** (→ `PlayerJoinScreen`).
- Al pie, dos **enlaces de texto discretos** en fila (`Wrap`: con texto grande bajan de línea en lugar de desbordar), sin borde ni sombra y subrayados (estilo *"Recordar contraseña"*): **Acerca de este juego** · **Desarrolladores**. Cada uno abre `showAppInfoDialog()` (`lib/core/widgets/app_info_dialog.dart`): una `BrutalistCard` con título, botón circular de cierre `✕` y cuerpo desplazable. **Los textos se editan a mano en `lib/core/constants/app_info_content.dart`** (`\n\n` separa párrafos).

#### 1.2 `HostSetupScreen` — "Arma la Mesa" ✅
Configuración de la partida por parte del anfitrión. Diseño editorial tipo póster en una sola columna desplazable, **sin AppBar ni botón superior de regreso**.

1. **Salida por gesto (`PopScope`):** la única salida es el gesto/botón *Atrás* del sistema, interceptado con `PopScope(canPop: false)`.
   - Sin cambios respecto a los valores por defecto → vuelve directo a `HomeScreen`.
   - Con cambios → diálogo *"¿Cancelar configuración?"* (`Seguir editando` / `Salir`).
2. **Cabecera editorial:** píldora `NUEVA SESIÓN • ANFITRIÓN` y titular **"ARMA LA"** seguido de un bloque `Obsidian` ligeramente rotado (−0.05 rad) con la palabra **"MESA"** en `Cream`.
3. **Identidad de la sala:** `BrutalistCard` con los campos *Nombre de la sala* (ej. "Noche de Viernes") y *Tu alias (Anfitrión)*.
4. **Categorías — grid de mini-cards de pensadores:** cuadrícula de 2 columnas con las 6 categorías de `GameCategories.all` (`lib/core/constants/game_categories.dart`). Cada mini-card muestra **solo** el indicador circular de selección (esquina superior derecha), el retrato del pensador dentro de un medallón circular `Lavender` de 68 px y el nombre de la categoría (sin texto con el apellido). En la cabecera de la sección, junto al contador `N elegidas`, una **píldora de selección masiva**: `Todas` (`Lavender`) marca las 6 de un toque; con las 6 marcadas se invierte a `Obsidian` con la etiqueta `Desmarcar` y las desmarca todas. Selección múltiple; por defecto: *Mal Menor* (`GameCategories.porDefecto`).
   - **Seleccionada:** fondo `Obsidian`, texto `Cream`, check en círculo `Lavender`, sombra `(4, 4)`.
   - **No seleccionada:** fondo `Cream`, sombra reducida `(2, 2)`.

   | # | Categoría | Pensador vinculado (`thinkerTag`, no visible) | Ilustración |
   | :- | :-------- | :------------------------------------------- | :---------- |
   | 1 | Mal Menor | GREENE | `pensadores/greene.png` |
   | 2 | Doble Moral | KANT | `pensadores/kant.png` |
   | 3 | Vínculos Líquidos | BAUMAN | `pensadores/bauman.png` |
   | 4 | Tribunal Digital | FOUCAULT | `pensadores/foucault.png` |
   | 5 | Coartadas Perfectas | SARTRE | `pensadores/sartre.png` |
   | 6 | Caos Cotidiano | CAMUS | `pensadores/camus.png` |

   > El retrato es solo un guiño visual al configurar; los prompts de ronda siguen sin mencionar filósofos (ver `docs/03`).
5. **Modos de juego — tarjetas compactas:** dos tarjetas conmutables (ambas activas por defecto), solo tipográficas, **sin imagen ni insignia**: título del modo, descripción corta y píldora `ON/OFF`.
   - **Debate Absurdo** · *"Posturas opuestas e indefendibles cara a cara."*
   - **Señalados** · *"Señala sin filtro a quien encaja en el dilema."*

   La cabecera de la sección muestra la mezcla resultante: `5 RONDAS MIXTAS`, `5 RONDAS DE DEBATE`, `5 RONDAS DE SEÑALADOS` o `ELIGE AL MENOS 1 MODO`.
6. **Tiempo de debate:** stepper `−` / `+` en pasos de 30 s, rango `01:00`–`05:00`, por defecto `02:00` (`tiempo_debate_seg`).
7. **Crear Sala:** valida nombre y alias, ≥ 1 categoría y ≥ 1 modo (errores en `SnackBar` `Obsidian`). Llama a `crearSala()` y reemplaza la ruta por `HostWaitingRoomScreen`.

#### 1.3 `HostWaitingRoomScreen` ✅
Tarjeta `Obsidian` con el **PIN** de 4 dígitos y botón de copiar (medallón `Lavender`), `PlayersLobbyCard` (cada jugador con su `PlayerAvatarIcon` de 38 px en el color único que se le asignó al entrar, insignia `HOST` y cupos vacíos punteados hasta el mínimo) y botón de prueba *"Simular entrada de jugador"*. **Comenzar Partida** se habilita con ≥ 3 jugadores y reemplaza la ruta por `RoomStateRouter` (última navegación imperativa). `PopScope` → *"¿Cerrar la sala y salir?"*.

#### 1.4 `PlayerJoinScreen` ✅
Formulario de PIN de 4 dígitos + alias y botón **Unirse** (→ `PlayerWaitingRoomScreen`).

#### 1.5 `PlayerWaitingRoomScreen` ✅
Resumen de la configuración (modos, tiempo, temas), jugadores en sala y aviso *"Esperando a que el anfitrión inicie la partida..."*. `PopScope` → *"¿Abandonar la sala?"*.
> En modo mock el invitado no recibe el inicio de partida (requiere la suscripción a `/estado` de Firebase); el flujo de juego se prueba desde el anfitrión.

---

### Componentes compartidos de partida (`lib/core/widgets/`)

#### `SegmentedRoundBar` ✅
Barra superior de todas las pantallas de ronda.
- Fila superior: `RONDA n/5`, **insignia del modo activo** (`DEBATE ABSURDO` / `SEÑALADOS`, valor de `modo_ronda_actual`) y botón circular **`?`** de ayuda rápida.
- Fila inferior: **5 bloques de progreso**. Completados: rellenos del color de primer plano; actual: `Cream` (o `Lavender` en fondo oscuro) con borde grueso; futuros: solo contorno atenuado.
- `sobreFondoOscuro: true` invierte la paleta para el lienzo `Obsidian` del temporizador.
- El `?` abre `showModeHelpDialog()` (las reglas de *Señalados* describen ya el careo de 13 s y el revelado por consenso): tarjeta (desplazable si no cabe) con resumen y 3 reglas numeradas del modo (`ModoJuegoInfo`), sin sacar al jugador de la ronda. Reemplaza las pantallas introductorias por modo. Con `onNoVolverAMostrar` añade la casilla neobrutalista **"No volver a mostrar"** (ver `DebateRoleScreen`). `onAyuda` permite al llamador interceptar el `?` (p. ej. para pausar una cuenta regresiva).

#### `HoldToRevealCard` ✅
Capa de bloqueo cromático `Obsidian` con medallón `Lavender` (icono de huella) y la instrucción *"MANTÉN PRESIONADO PARA VER TU POSTURA"*.
- Usa `Listener` (`onPointerDown` / `onPointerUp` / `onPointerCancel`): la revelación es inmediata, sin esperar el umbral de pulsación larga.
- Lleva la cuenta de punteros activos: solo se oculta cuando se levanta el último dedo.
- El contenido secreto **no se construye** mientras está oculto. Al revelar emite `HapticFeedback.selectionClick()`.
- **Fondo claro:** `BrutalistCard` `Obsidian` con borde y sombra geométrica.
- **`sobreFondoOscuro: true`:** sin `Border.all` ni sombra desplazada; la capa se funde con el lienzo `Obsidian` y solo se ven el círculo `Lavender` con la huella y la instrucción. Al revelar se convierte en una placa `Cream` de lectura.
- **`expandir: true`:** ocupa todo el espacio que le asigna su padre (`Expanded`); toda esa área es superficie táctil. La huella crece a 84 px y la capa se escala (`FittedBox`) si el alto disponible es pequeño.
- En modo expandido, el contenido revelado va dentro de un scroll de seguridad para no desbordar en pantallas de 640 px.
- Uso actual: solo `DebateTimerScreen`, que es cuando el teléfono está sobre la mesa. **Lo que revela depende del rol:** Defensor/Detractor → su postura secreta; Público → el dilema + consejos de jurado.

#### `PlayerAvatarIcon` ✅ (`player_avatar_icon.dart`)
Avatar vectorial del jugador dibujado con `CustomPainter` (sin imágenes): círculo exterior con contorno `Obsidian` de 2.5 px, relleno con el color de `PlayerAvatarColors` del jugador (`avatarColorIndex`) y busto minimalista (círculo de cabeza + arco de hombros recortado por el círculo) en `Cream` delineado en `Obsidian` de 2 px.
- `size` libre (24, 36, 48, 64, 92, 110…); los trazos escalan proporcionalmente (referencia 48 px).
- `borderColor` opcional: sobre superficies `Obsidian` se pasa `AppColors.cream` para que el contorno no se pierda (mismo criterio que `IllustrationMedallion`).
- Lo usan `PlayersLobbyCard`, los candidatos de ambas votaciones, `EsperandoVotosCard` (público / Señalados), `SenaladosDiscussionScreen` y la tarjeta del ganador de `RoundResultsScreen`. El controlador expone `avatarColorIndexDe(uid)`.

#### Otros
- `IllustrationMedallion`: medallón `Lavender` (circular o redondeado) para cualquier ilustración.
- `DilemaCard`: tarjeta `Cream` pública con la etiqueta `EL DILEMA` y el texto del dilema (sin chip de categoría).
- `showAppInfoDialog()` (`app_info_dialog.dart`): modal informativo con botón de cierre (ver `HomeScreen`).
- `EsperandoVotosCard` (`esperando_votos_card.dart`): tarjeta `Obsidian` con un `visual` de 110 px (el `PlayerAvatarIcon` del propio jugador o el `PensadorRotativo` de los debatientes), título (`VOTO REGISTRADO` / `EL PÚBLICO DELIBERA`), mensaje y barra `VOTOS RECIBIDOS: x DE y`. Nunca muestra el sentido de los votos. La usan las dos votaciones.
- `SelloSeleccionado` (`sello_seleccionado.dart`): sello `Lavender` rotado `✓ SELECCIONADO` (o `✓ SEÑALADO`) que se superpone con `Positioned` en el borde superior de la tarjeta elegida sin alterar su layout.
- `EsperandoAnfitrionBanner` (`waiting_host_banner.dart`): píldora de contorno con indicador de carga para invitados mientras el anfitrión controla la transición.
- `CargaGameMasterScreen` / `BarraCargaBrutalista` (`carga_game_master.dart`): espera breve mientras responde el LLM. Lienzo `Lavender`, `BrutalistCard` `Cream` con el título de la espera (*"EL GAME MASTER PREPARA LA RONDA N..."* o *"EL JURADO DELIBERA..."*) y una barra indeterminada: carril `Cream` con contorno `Obsidian` de 2.5 px y un bloque `Obsidian` que lo recorre de lado a lado. Sin degradados, sin sombras difuminadas y sin `CircularProgressIndicator`.

---

### Enrutador de partida — `RoomStateRouter` ✅ (`lib/features/game_router/`)

Raíz de la partida activa. Llama a `iniciarPartida()` al montarse, elige la pantalla según el par **(`modo_ronda_actual`, `fase_actual`)** y monta un árbol nuevo para cada par `(ronda_actual, fase_actual)` (reinicia relojes, selecciones y animaciones). Contiene el `PopScope(canPop: false)` de las rondas, que cubre a todas las pantallas de juego porque comparten ruta:
- Anfitrión → *"¿Terminar y cerrar la sala?"* · Invitado → *"¿Abandonar la partida?"*.
- En `diagnostico` el router no actúa y cede el retroceso al `PopScope` propio de `FinalDiagnosisScreen` (Flutter avisa a todos los `PopScope` de la ruta, así se evita un doble diálogo).
- Mientras `MockPartidaController.cargandoIa` es `true` (esperando el dilema de la ronda o el veredicto del LLM), el router monta `CargaGameMasterScreen` en lugar de la pantalla de la fase. El `PopScope` sigue activo. Sin API keys el banco local responde en el mismo frame y la carga no aparece.

| `fase_actual` | `debate_absurdo` | `senalados` |
| :------------ | :--------------- | :---------- |
| `roles` | `DebateRoleScreen` | — |
| `debate` | `DebateTimerScreen` | — |
| `votacion` | `DebateDecisionScreen` | `SenaladosVotingScreen` |
| `discusion` | — | `SenaladosDiscussionScreen` |
| `resultados` | `RoundResultsScreen` | `RoundResultsScreen` |
| `diagnostico` | `FinalDiagnosisScreen` (con `MockDiagnosisController.desdePartida`, creado una sola vez) | ← |

Versión actual: `ListenableBuilder` sobre `MockPartidaController` (`lib/features/game_router/data/mock_partida_controller.dart`, compartido por los Grupos 2 y 3); al conectar Firebase pasa a ser un `StreamBuilder` sobre `/salas/{pin}/estado`.

---

### Grupo 2 — Debate Absurdo (`lib/features/debate/`)

Controlador simulado: `MockPartidaController` (`lib/features/game_router/data/mock_partida_controller.dart`). Visuales por rol: `widgets/debate_role_visuals.dart`.

| Rol | Ilustración (solo donde aplica) | Instrucción |
| :-- | :------------------------------ | :---------- |
| Defensor | `pensadores/sartre.png` | Sostén tu postura a muerte. |
| Detractor | `pensadores/nietzsche.png` | Destruye la postura contraria. |
| Público | `pensadores/foucault.png` | Escucha a ambos y decide quién defendió mejor. |

Los avatares de jugador (candidatos, espera y ganador) son `PlayerAvatarIcon` con `MockPartidaController.avatarColorIndexDe(uid)`.

#### 2.1 `DebateRoleScreen` (fase `roles`) ✅
Lectura del dilema, del rol y sorteo visual del turno. **La postura secreta ya no se muestra aquí**: vive exclusivamente en el Hold-to-Reveal de `DebateTimerScreen`.
1. `SegmentedRoundBar` (su `?` está interceptado por la pantalla: ver paso 6).
2. **Modal automático de instrucciones:** al entrar se abre solo `showModeHelpDialog` de *Debate Absurdo* (el mismo del `?`), con la casilla **"No volver a mostrar"**. Si el jugador la marca, la preferencia se guarda en `MockPartidaController.ocultarAyudaDebate` (preferencia local de sesión, no viaja a Firebase) y el modal deja de abrirse automáticamente en las siguientes rondas de esa partida. El `?` manual sigue siempre disponible.
3. **Aparición secuencial escalonada** (arranca al cerrar el modal, o de inmediato si se omitió). Cada bloque entra con fundido + desplazamiento de 18 px hacia arriba (380 ms):
   1. `DilemaCard` (**EL DILEMA**).
   2. Tras **750 ms**, la **tarjeta de rol** `Obsidian` puramente tipográfica: `TU ROL`, título grande (`DEFENSOR` / `DETRACTOR` / `PÚBLICO`, 34 px) e instrucción breve.
   3. Tras otros **750 ms**, la sección **¿QUIÉN ABRE EL DEBATE?** con `SpeakerFocusDuel`.
4. **`SpeakerFocusDuel`:** dos tarjetas `DEFENSOR` vs `DETRACTOR` **simétricas** (dos `Expanded` del mismo ancho, misma sombra `(4, 4)` en ambos estados, contenido centrado: rol, alias y un hueco fijo de 20 px para la insignia) con un sello `VS` central. El foco (fondo `Obsidian`) salta entre ambas con retardos crecientes (50 → 340 ms, efecto ruleta) y a los **900 ms** se detiene en `primer_orador_id` con un `HapticFeedback.mediumImpact()`, una píldora `ABRE` integrada en el hueco reservado y el texto *"¡ALIAS ABRE EL DEBATE!"*.
5. **Botón con cuenta regresiva automática:** solo cuando todo lo anterior apareció y el duelo se resolvió, el anfitrión ve **"Iniciar debate (7s)"**. Un `Timer.periodic` de 1 s descuenta `7s → 6s → … → 0s`. Pulsarlo antes avanza de inmediato; al llegar a `0s` avanza solo. En ambos casos escribe `fase_actual = debate` y `tiempo_inicio_fase` (el router monta `DebateTimerScreen`; la pantalla no navega). Invitados: banner de espera.
6. Si el jugador abre el `?` mientras corre la cuenta, ésta **se pausa** hasta cerrar el modal. Todos los timers (secuencia y cuenta) se cancelan en `dispose()`.

#### 2.2 `DebateTimerScreen` (fase `debate`) ✅
Inversión cromática total a **`Obsidian`**.
1. `SegmentedRoundBar(sobreFondoOscuro: true)`.
2. Titular **"TELÉFONOS ABAJO."** y *"Debate en curso. Mírense a los ojos."*
3. **Reloj expandido** `mm:ss` a todo el ancho: marco `Cream` de 3.5 px y 132 px de alto, con la tipografía escalada por `FittedBox` al máximo que permita la pantalla (cifras tabulares), legible a distancia sobre la mesa. Se calcula localmente cada 250 ms: `tiempo_debate_seg − ⌊(ahora − tiempo_inicio_fase)/1000⌋`. Al llegar a 0 el marco pasa a `Lavender` con **"¡TIEMPO!"** y vibra una vez (`HapticFeedback.heavyImpact()`).
4. *"Abre: Alias"* (recordatorio del primer orador).
5. **Toda la mesa:** `HoldToRevealCard(sobreFondoOscuro: true, expandir: true)` ocupa **todo el alto disponible** entre el reloj y el botón inferior, sin borde ni sombra (solo la huella `Lavender` y la instrucción sobre el negro). Desde fuera todos los teléfonos se ven iguales; solo cambia lo que revela al mantener presionado:
   - **Defensor / Detractor** (*"MANTÉN PRESIONADO PARA RECORDAR TU POSTURA"*): `ERES DEFENSOR • TU POSTURA`, su **postura secreta** (`postura_a` / `postura_b`, movida desde `DebateRoleScreen`) y *"Defiéndela a muerte…"*.
   - **Público** (*"MANTÉN PRESIONADO PARA VER EL DILEMA"*): `ERES EL PÚBLICO • EL DILEMA`, el **dilema** de la ronda y la lista fija **`CONSEJOS DE JURADO`**:
     - *"Elige a quien argumenta mejor, no a quien tiene razón."*
     - *"Si alguien acapara más tiempo del debido, párenlo."*
     - *"Premia la creatividad para sostener lo indefendible."*
6. Anfitrión: **Cerrar debate y votar** (cierre anticipado). Al agotarse el tiempo, el dispositivo anfitrión pasa a `votacion` tras 1.5 s de gracia para que todos los teléfonos lleguen a 00:00 y vibren.

#### 2.3 `DebateDecisionScreen` (fase `votacion`) ✅
- **Público (sin votar):** titular *"¿QUIÉN DEFENDIÓ MEJOR SU POSTURA?"* y aviso de voto secreto. Debajo, **dos tarjetas de candidato que se reparten todo el alto disponible** (`Expanded`), cada una con el `PlayerAvatarIcon` del debatiente de 92 px, chip de rol (`DEFENSOR` / `DETRACTOR`), alias en 26 px y la postura que defendió (hasta 4 líneas). Al tocarla se invierte a `Obsidian` y aparece superpuesto en su esquina superior un sello rotado `✓ SELECCIONADO` (no altera el layout). Botón **Confirmar voto** (deshabilitado hasta elegir): escribe solo `/rondas/{n}/votos/{uid_propio}` y bloquea el voto.
- **Público (ya votó):** tarjeta `Obsidian` con el `PlayerAvatarIcon` **del propio jugador** y *"VOTO REGISTRADO"*.
- **Debatientes (*"EL PÚBLICO DELIBERA"*):** en lugar de su avatar, `PensadorRotativo`: un `Timer.periodic` de **1.4 s** (cancelado en `dispose()`) cambia a un pensador aleatorio de `pensadores/` **sin repetir el inmediato anterior**, con fundido de `AnimatedSwitcher` (380 ms) dentro de un `IllustrationMedallion` de borde `Cream`.
- En ambos casos, debajo, una barra segmentada `VOTOS RECIBIDOS: x DE y`. Nunca se muestra el sentido de los votos hasta el resultado.
- La ronda se resuelve automáticamente cuando votan todos los miembros del público.

---

### Vista compartida (`lib/features/shared_round/`)

#### `RoundResultsScreen` (fase `resultados`) ✅ *(ambos modos)*
1. `SegmentedRoundBar`, `RONDA n • RESULTADO` y titular *"EL PÚBLICO HA HABLADO"* (debate) o *"LA MESA HA HABLADO"* (Señalados).
2. **Tarjeta del ganador** `Obsidian`: `PlayerAvatarIcon` del ganador (`size: 64`, borde `Cream`) con su color de jugador, chip `GANA EL DEFENSOR/DETRACTOR` y alias. En empate: `SIN GANADOR` / **EMPATE** (`pensadores/kohlberg.png`).
3. **Conteo de votos — marcador comparativo:** por debatiente, rol + alias a la izquierda y, a la derecha, el **conteo en 40 px**; debajo, una **barra continua ancha** (26 px, pista `Cream`, borde `Obsidian`, píldora) rellena en proporción a los votos: `Obsidian` para el ganador y `Lavender` para el otro. Se evita deliberadamente el patrón segmentado de `SegmentedRoundBar`.
   - **Porcentaje dentro de la barra** (`67%`, `33%`, `0%`), alineado a la izquierda con cifras tabulares.
   - **Contraste dinámico:** si el relleno es `Obsidian` y cubre **≥ 22 %** de la barra, el número va en `Cream` sobre el relleno; si cubre menos (incluido `0%`) y no alcanza a tapar el texto, va en `Obsidian` sobre la pista `Cream`. Sobre relleno `Lavender` siempre va en `Obsidian`.
4. Tarjeta `Lavender` **`VEREDICTO DE ESTA RONDA:`** con la cita en cursiva (Prompt 2).
**Rama `senalados`:**
- Tarjeta `Obsidian` con el chip `MÁS SEÑALADO • N VOTOS`, el `PlayerAvatarIcon` y el alias. Las barras de `SEÑALAMIENTOS` usan el mismo porcentaje interno con contraste dinámico. En empate: `EMPATE EN LA MESA` y los alias empatados unidos con `·` (`pensadores/kohlberg.png`).
- Marcador **`SEÑALAMIENTOS`** con una fila por jugador, ordenada de más a menos votos. La fila del jugador local lleva la etiqueta `TÚ` y los más señalados (incluidos los empates) se pintan en `Obsidian`. No se revela quién votó a quién.

5. Anfitrión: **Siguiente ronda**; en la ronda 5, **Ver diagnóstico final**. De la ronda 3 a la 4 también aparece **Terminar partida** (con confirmación) → `diagnostico`. Invitados: banner de espera. Ninguno de los dos botones navega: escriben `fase_actual = diagnostico` y `RoomStateRouter` monta `FinalDiagnosisScreen` con los jugadores y métricas de lo jugado hasta ese momento.

---

### Grupo 3 — Señalados ✅ (`lib/features/senalados/`)

Flujo lineal: **votar primero, hablar después**. Todos son `participante`; el anfitrión también vota. Si ambos modos están activos, las rondas alternan Debate (1, 3, 5) y Señalados (2, 4).

#### 3.1 `SenaladosVotingScreen` (fase `votacion`) ✅
Es la primera fase de la ronda. Replica el ritmo de onboarding de `DebateRoleScreen`:
1. `SegmentedRoundBar` con la insignia `SEÑALADOS` (su `?` abre el mismo modal).
2. **Modal automático de instrucciones:** al entrar se abre `showModeHelpDialog` de *Señalados* con la casilla **"No volver a mostrar"**. La preferencia se guarda en `MockPartidaController.ocultarAyudaSenalados` (sesión local, independiente de la de Debate) y evita que se abra solo en las rondas siguientes.
3. **Aparición escalonada** (al cerrar el modal o de inmediato si se omitió), con `AparicionAnimada` (`lib/core/widgets/aparicion_animada.dart`: `AnimatedOpacity` + `AnimatedSlide` leve; el bloque reserva su sitio e ignora toques mientras está oculto):
   1. `DilemaCard` con la etiqueta **`SEÑALA EN SECRETO`** y la pregunta (*"¿Quién de esta mesa…?"*), más el aviso *"Vota por instinto, antes de hablar. Nadie sabrá a quién señalaste."*
   2. Tras **750 ms**, la **cuadrícula de candidatos** de 2 columnas (celdas de 152 px): una `BrutalistCard` por jugador **excepto uno mismo**, con su `PlayerAvatarIcon` de 72 px en su color y el alias. Al tocarla se invierte a `Obsidian` y aparece el sello superpuesto `✓ SEÑALADO`.
   3. Tras otros **750 ms**, el botón **"Señalar a {alias}"** (bloqueado con *"Elige a alguien de la mesa"* hasta elegir): escribe solo `/rondas/{n}/votos/{uid_propio}` y bloquea el voto.
4. Tras votar: el dilema sigue visible y debajo aparece `EsperandoVotosCard` (*"VOTO REGISTRADO"*, avance `x DE y`).
5. Cuando votan **todos** los jugadores se resuelve la ronda (el resultado se calcula, pero **no se muestra**) y se pasa a `discusion`.

#### 3.2 `SenaladosDiscussionScreen` (fase `discusion`) ✅ — Careo sin spoiler
Mantiene el suspenso: nadie sabe todavía quién fue el más señalado. Lienzo claro (el dilema se lee en voz alta).
1. `SegmentedRoundBar`.
2. **Dilema protagonista:** `DilemaCard` (`EL DILEMA`) arriba, para que cualquiera lo lea en voz alta.
3. **Bloque de careo** (`BrutalistCard` `Obsidian`):
   - Píldora `Lavender` **`VOTOS EMITIDOS • x DE y`**.
   - *"¿Quieren justificar su voto? ¿Alguien quiere justificar su inocencia?"* (20 px) y, debajo, *"Este es el momento"*.
   - **Reloj de urgencia** con contorno `Cream`: **"Tienen 13s"** → `12s` → … → `0s` (`MockPartidaController.segundosCareo = 13`). Se deriva de `tiempo_inicio_fase` y se refresca con un `Timer.periodic` local (cancelado en `dispose()`); nada se escribe cada segundo. En `0s` se vuelve `Lavender` y vibra (`heavyImpact`).
4. **Consenso para revelar:**
   - Texto discreto en cursiva: *"Si era obvio y no hay nada más que decir..."*
   - `BrutalistButton` **"Listo para revelar (x de N listos)"**: escribe solo `/rondas/{n}/listos/{uid_propio} = true`. Tras pulsarlo pasa a *"Esperando al resto (x de N listos)"* (deshabilitado).
   - **Solo mock:** enlace *"Simular listos restantes (mock)"* que marca listos al resto de la mesa.
5. **Transición:** cuando **toda la mesa** está lista, o cuando el reloj llega a `0s` (+0.5 s de gracia), se escribe `fase_actual = resultados` y todos pasan juntos a `RoundResultsScreen`, donde se destapa al más señalado (`PlayerAvatarIcon`), las barras con porcentaje interno y el veredicto. La pantalla no navega.
6. Nunca se muestra quién votó a quién. `primer_comentador_id` sigue en el contrato de datos, pero esta pantalla ya no lo usa.

### Grupo 4 — Diagnóstico ✅ (`lib/features/diagnosis/`)

Controlador: `MockDiagnosisController` (`lib/features/diagnosis/data/mock_diagnosis_controller.dart`), construido con `desdePartida(partida)`. Envía el `resumen_jugadores` al Prompt 3 de `LlmGameMasterService` (Groq → OpenRouter → banco local) con un esquema **1 protagonista + expedientes menores**, para no gastar el catálogo de 16 personajes en una sola partida y dar motivos para jugar otra:
- **Protagonista (1 por partida):** el jugador con mayor **puntuación = debates ganados + señalamientos** (desempate: haber debatido más y, después, orden de entrada). Recibe la carta completa con un `personaje_id` del catálogo cerrado, elegido por el LLM (validado contra `DiagnosisCatalog`; fuera de catálogo → `rebelde_absurdo`). En el banco local se sortea entre los 3 arquetipos que mejor encajan con su partida (el mismo estilo de juego no siempre da la misma carta).
- **El resto de la mesa:** `MockVeredictoSecundario` sin personaje: avatar, alias, etiqueta `SIN ARQUETIPO • PERFIL BAJO` y un comentario satírico de 1–2 líneas (`veredicto_secundario`) sobre por qué pasó desapercibido, que invita a jugar otra partida. No se repite la misma plantilla dentro de la mesa.

La pantalla de carga dura como mínimo 1.2 s aunque la respuesta llegue antes. Es la **única** sección de la app que usa `assets/images/personajes/`.

| Dato | Origen |
| :--- | :----- |
| `personaje_id`, `titulo`, `filosofo`, `marcoTeorico`, PNG (solo protagonista) | `DiagnosisCatalog` (catálogo cerrado de 16) |
| `analisis`, `frase` (solo protagonista) | Prompt 3: `diagnostico` y `frase_lapidaria` (banco local: `analisis` = descripción del arquetipo + remate con sus métricas; frase fija por arquetipo) |
| `numero_carta`, `rareza` (solo protagonista) | Calculados en Flutter (número aleatorio de 3 dígitos; rareza según la regla de `docs/03` §4.4) |
| `veredicto_secundario` (resto de la mesa) | Prompt 3: `secundarios[].comentario` (banco local: plantillas según debates jugados/ganados y señalamientos; también rellena a quien el LLM omita) |
| Debates `ganados/jugados`, `SEÑALADO` (rondas como más señalado), `COHERENCIA` % | Calculados en Flutter desde `/jugadores` y `/rondas/{n}/votos`. Coherencia = % de los votos del jugador que coincidieron con el veredicto final de la mesa (sin votos emitidos: valor neutro 40–60) |

#### 4.1 `FinalDiagnosisScreen` (fase `diagnostico`) ✅
1. **Carga:** mientras el Game Master "redacta" (Prompt 3, mínimo 1.2 s), `BarraCargaBrutalista` y *"EL GAME MASTER REDACTA LOS EXPEDIENTES..."*.
2. **`SingleChildScrollView` vertical** (sin carrusel) con:
   1. **Cabecera:** `PARTIDA CONCLUIDA • N RONDAS` (5 normalmente; 3 o 4 si el anfitrión terminó antes) y titular **AUTOPSIA FILOSÓFICA** (30 px, `FittedBox`).
   2. Píldora `Obsidian` **`PROTAGONISTA DE LA PARTIDA`** + alias (con `(TÚ)` si es el jugador local).
   3. **Carta protagonista:** `TradingCardWidget` centrada con `FittedBox(scaleDown)` dentro de un único `RepaintBoundary` con fondo `Cream` de 10 px (PNG limpio, con la sombra geométrica incluida).
   4. **Compartir carta** (`BrutalistButton` primario) justo debajo: `ShareCardService.capturarPng()` captura la carta a `pixelRatio 3` (960 × 1620 px) y `compartirPng()` la escribe en el directorio temporal (`path_provider`) y abre la hoja nativa (`share_plus`). Mientras exporta: *"Preparando carta..."*. Sin plugin nativo: `SnackBar` `Obsidian` *"Carta lista (N KB), pero este dispositivo no permite compartirla."*
   5. **EL RESTO DE LA MESA** (*"Sin carta esta vez. Hagan más ruido en la próxima partida."*): una `BrutalistCard` compacta por jugador con su `PlayerAvatarIcon` (48 px), alias (`(TÚ)` si es el local), píldora `Lavender` **`SIN ARQUETIPO • PERFIL BAJO`** y el comentario satírico en cursiva (máx. 3 líneas).
3. **Volver al inicio** (`isPrimary: false`), fijo al pie: confirma con `showBrutalistConfirmDialog` (*"¿Volver al inicio?"*), limpia la sala y vacía la pila hasta `HomeScreen`.
4. **Retroceso:** `PopScope(canPop: false)` propio con el mismo diálogo.

#### 4.2 `TradingCardWidget` (`widgets/trading_card_widget.dart`) ✅
Carta TCG editorial con **tamaño de diseño fijo 320 × 540** (la pantalla la escala; la exportación es idéntica en todo dispositivo). `BrutalistCard` `Cream` con radio 18 y sombra geométrica `(4, 4)`.
1. **Cabecera:** alias en 22 px negrita + píldora `Obsidian` con el autor (`SARTRE`). Debajo, `N.º 042` y píldora `Lavender` con la rareza (`RARO` / `ÉPICO` / `LEGENDARIO`).
2. **Marco de ilustración** (`Expanded`, absorbe el alto sobrante): contenedor `Lavender` con borde `Obsidian` de 2.5 px y radio 12 con el PNG de `assets/images/personajes/<personaje_id>.png` (`BoxFit.contain`). En su base, franja `Obsidian` con el marco teórico en `Cream` (`EXISTENCIALISMO`).
3. **Título del arquetipo:** 23 px, hasta 2 líneas (*"EL ABOGADO DEL DIABLO"*).
4. **Autopsia:** etiqueta `AUTOPSIA` + análisis satírico (hasta 6 líneas) y la **frase lapidaria** en cursiva negrita.
5. **Métricas:** tres casillas con borde: `DEBATES` (`ganados/jugados`), `SEÑALADO` y `COHERENCIA` (`%`, destacada en `Obsidian`).
6. **Pie:** filete `Obsidian` de 2 px y sello `ABSURD APP • EXPEDIENTE MORAL`.

---

## Estructura del Proyecto

La arquitectura del repositorio separa la documentación, los recursos gráficos y el código fuente organizado por responsabilidades funcionales:

```text
absurd_app/
├── docs/                                  # Documentación técnica del proyecto
│   ├── 01_especificacion_pantallas.md       # Idea funcional y visual de las 13 pantallas
│   ├── 02_esquema_firebase_fsm.md           # JSON en Firebase y Máquina de Estados Finitos
│   ├── 03_prompts_game_master.md            # Prompts estructurados y reglas de salida del LLM
│   └── 04_justificacion_hci.md              # Fundamentación teórica (Interacción Humano-Computadora)
│
├── assets/                                # Recursos estáticos declarados en pubspec.yaml
│   ├── icons/                               # Íconos vectoriales simples en formato SVG
│   └── images/                              # Ilustraciones editoriales PNG (3x) con canal alfa
│       ├── pensadores/                      # 14 retratos: categorías y toda ilustración de lobby/partida (no avatares)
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
│   │       ├── illustration_medallion.dart # Medallón Lavender para ilustraciones sobre fondos oscuros
│   │       ├── player_avatar_icon.dart    # Avatar vectorial del jugador (CustomPainter, color por jugador)
│   │       ├── aparicion_animada.dart     # Entrada escalonada (AnimatedOpacity + AnimatedSlide)
│   │       ├── dilema_card.dart           # Tarjeta pública del dilema de la ronda
│   │       ├── waiting_host_banner.dart   # Banner de espera mientras el anfitrión avanza la fase
│   │       ├── app_info_dialog.dart       # Modal informativo con botón de cierre (HomeScreen)
│   │       ├── esperando_votos_card.dart  # Espera tras votar con avance x de y (ambos modos)
│   │       ├── sello_seleccionado.dart    # Sello superpuesto "✓ SELECCIONADO / SEÑALADO"
│   │       ├── exit_confirm_dialog.dart   # Modales de confirmación para PopScope y cierre de sala
│   │       ├── carga_game_master.dart     # Pantalla y barra de carga brutalista mientras responde el LLM
│   │       └── players_lobby_card.dart    # Tarjeta de jugadores conectados y cupos en sala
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
│       │   │   └── mock_partida_controller.dart # Controlador simulado de la partida: FSM de ambos modos, Game Master, bots
│       │   └── room_state_router.dart     # Raíz que elige pantalla por (modo_ronda_actual, fase_actual)
│       ├── lobby/                         # Grupo 1: Entrada, creación y salas de espera
│       │   ├── data/
│       │   │   └── mock_lobby_controller.dart   # Controlador simulado para pruebas locales de UI
│       │   ├── home_screen.dart           # Pantalla principal (Crear Sala / Unirse a Sala)
│       │   ├── host_setup_screen.dart     # Configuración de sala, categorías, modos y tiempo
│       │   ├── host_waiting_room_screen.dart    # Sala de espera del anfitrión con PIN y control de inicio
│       │   ├── player_join_screen.dart    # Formulario de ingreso mediante PIN de 4 dígitos
│       │   └── player_waiting_room_screen.dart  # Sala de espera del invitado con resumen de reglas
│       ├── debate/                        # Grupo 2: Flujo bifurcado del modo Debate Absurdo
│       │   ├── widgets/
│       │   │   └── debate_role_visuals.dart     # Título, instrucción e ilustración de cada rol
│       │   ├── debate_role_screen.dart    # Modal de ayuda, dilema → rol → duelo escalonados y auto-inicio en 7 s
│       │   ├── debate_timer_screen.dart   # Cronómetro regresivo con Hold-to-Reveal por rol (postura / dilema + consejos)
│       │   └── debate_decision_screen.dart # Votación del público y pantalla de espera de debatientes
│       ├── senalados/                     # Grupo 3: Flujo lineal del modo Señalados
│       │   ├── senalados_voting_screen.dart     # Modal de ayuda, dilema → candidatos → botón escalonados y voto ciego
│       │   └── senalados_discussion_screen.dart # Careo sin spoiler: VOTOS EMITIDOS, 13 s y consenso Listo
│       ├── shared_round/                  # Vistas compartidas entre ambos modos de juego
│       │   └── round_results_screen.dart  # Conteo de votos, veredicto IA, terminar partida (≥ ronda 3) y cierre tras ronda 5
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

3. **Configurar las claves del LLM (opcional):** copiar `env.example.json` a `env.json` (ignorado por git) y completar `GROQ_API_KEY` y, si se desea respaldo, `OPENROUTER_API_KEY`. Sin claves, el juego usa el banco local del Game Master.

4. **Verificar dispositivos disponibles:**

   ```bash
   flutter devices
   ```

5. **Compilar y ejecutar en modo desarrollo** (la configuración de `.vscode/launch.json` ya incluye el argumento):
   ```bash
   flutter run --dart-define-from-file=env.json
   ```
