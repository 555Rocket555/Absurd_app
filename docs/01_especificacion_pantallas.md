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

Una sala admite **de 3 a 11 jugadores** (`PartidaController.minJugadores` / `maxJugadores`).

1. **Modo A — Debate Absurdo (Flujo Bifurcado):** El sistema divide a la sala en _Defensor_, _Detractor_ y _Público_: **1 vs. 1** con 3 a 6 jugadores y **2 vs. 2** (dos parejas) con 7 a 11. Los debatientes reciben posturas radicalmente opuestas que deben sostener a muerte; el público vota por bando.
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

  Cada jugador que entra a la sala recibe automáticamente el primer índice libre (`PlayerAvatarColors.siguienteLibre`), así que el color es único mientras alcanza la paleta (hasta 8 jugadores; del noveno al undécimo se reutilizan de forma cíclica); se guarda en `/jugadores/{uid}/avatar_color_index`.
- **Sombras geométricas reales:** `BrutalistCard` y `BrutalistButton` dibujan la sombra como un segundo contenedor dentro de un `Stack` (`Positioned.fill` + `Transform.translate` desplazado `(4, 4)`). **Nunca** se usa `BoxShadow`. Si la superficie es `Obsidian`, la sombra es `Cream` con borde `Obsidian`. `BrutalistCard` acepta `borderColor` y `shadowColor` opcionales para tarjetas montadas sobre lienzos `Obsidian` (p. ej. contorno `Cream`, sombra `Lavender`).
- **Contraste de ilustraciones:** las caricaturas son trazos en tinta negra con fondo transparente. Sobre superficies `Obsidian` siempre se montan dentro de un medallón `Lavender` (`IllustrationMedallion`).
- **`BrutalistCard` respeta el tamaño de su padre** (`Stack` con `StackFit.passthrough`): dentro de un `Expanded` o de una columna `stretch` ocupa todo el ancho asignado en lugar de encogerse a su contenido.
- **Regla estricta de carpetas de imágenes:**

  | Carpeta | Contenido | Uso permitido |
  | :------ | :-------- | :------------ |
  | `assets/images/pensadores/` | 14 retratos en tinta negra con fondo transparente: `bandura`, `bauman`, `beauvoir`, `camus`, `foucault`, `greene`, `haidt`, `kant`, `kohlberg`, `marx`, `mill`, `nietzsche`, `sartre`, `schopenhauer` | Ilustraciones (`ThinkerAvatars`, `lib/core/constants/thinker_avatars.dart`): categorías, fondo del Home, rol, medallón rotativo (`PensadorRotativo`) en `EL PÚBLICO DELIBERA`, en la carga del Game Master y en `TELÉFONOS ABAJO.`, empates y cualquier ilustración de lobby y partida. **Ya no** son avatares de jugador (ver `PlayerAvatarIcon`) |
  | `assets/images/personajes/` | 16 cartas coleccionables (`personaje_id`) | **Exclusivamente** el diagnóstico final: `DiagnosisCatalog`, `FinalDiagnosisScreen` y `TradingCardWidget` |
  | `assets/images/logo_app.png` | Logotipo de la app | **Solo** la generación del ícono con `flutter_launcher_icons` (no se empaqueta como asset ni lo usa ninguna pantalla) |

  **14 pensadores frente a 16 arquetipos:** `pensadores/` tiene los 14 retratos que aparecen en rondas, categorías e ilustraciones; las 16 cartas de `personajes/` incluyen además a **Maquiavelo** (`principe_sombras`) y **Diógenes** (`cinico_barril`), que solo existen como marca de agua de su carta en el diagnóstico final (sin retrato en `pensadores/`).

  Los avatares de jugador son vectoriales (`PlayerAvatarIcon`) y no usan ninguna carpeta de imágenes. Un test (`test/debate_flow_test.dart`) falla si algún archivo fuera de `diagnosis` referencia `personajes/`.
- **Salida segura:** toda pantalla con estado activo intercepta el gesto/botón de retroceso con `PopScope(canPop: false)` y confirma con `showBrutalistConfirmDialog`.
- **Navegación:** imperativa (`Navigator`) solo en el lobby. Desde *Comenzar Partida*, las pantallas cambian exclusivamente cuando cambia `/salas/{pin}/estado` (`RoomStateRouter`).

---

### Grupo 1 — Lobby (`lib/features/lobby/`)

#### 1.1 `HomeScreen` ✅
- **Fondo — collage editorial fijo (`widgets/collage_pensadores.dart`):** los **14** retratos de `pensadores/`, sin interacción (`IgnorePointer`). La composición es **determinista**: sin sorteos, sin timers, sin medición post-frame ni animación de entrada, así que el Home se pinta completo en el primer frame y es igual en cada apertura.
  - **Tres franjas (`FranjaPensadores`) en los huecos del layout:** `CollageHome.superior` encima de la tarjeta `ABSURD APP` (5 retratos en dos filas: kant, nietzsche, beauvoir / camus, foucault), `CollageHome.media` entre la tarjeta y los botones (sartre, marx, bauman) y `CollageHome.inferior` entre los botones y los enlaces (6 retratos en dos filas: mill, schopenhauer, greene / haidt, kohlberg, bandura). Como cada franja vive en su propio `Expanded`, ningún retrato puede tapar ni quedar debajo del título, los botones o los enlaces.
  - **Celdas por fila:** cada fila reparte su ancho en celdas iguales con `separacion = 6` px por lado (≥ 12 px entre vecinos). Cada `PiezaCollage` fija `escala` (fracción de su celda, para tamaños variados), `giro` (−0.12 a +0.12 rad) y `alineacion` dentro de la celda (rompe la rejilla). El lado se calcula para que la caja **ya girada** quepa en la celda.
  - **Pantallas bajas:** si una franja de varias filas deja menos de `altoMinimoFila = 72` px por fila (p. ej. 360 × 640), todas sus piezas pasan a una sola fila para no quedar diminutas.
  - Un test a 360 × 640, 390 × 844 y 412 × 915 verifica que estén los 14 retratos sin repetir en el primer frame y sin animaciones pendientes, que ninguno se superponga con la tarjeta, los botones ni los enlaces, que todos queden dentro de la pantalla con al menos 10 dp de separación y que el mayor mida más de 1.5 veces el menor.
- **Jerarquía vertical** (franjas `flex` **3 : 2 : 4**): franja superior, logotipo `ABSURD` + bloque `Obsidian` rotado `APP` (dentro de una `BrutalistCard`), franja media, **Crear Sala** y **Unirse a Sala**, franja inferior y los enlaces anclados al pie.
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
7. **Crear Sala:** valida nombre y alias, ≥ 1 categoría y ≥ 1 modo (errores en `SnackBar` `Obsidian`). Llama a `crearSala()` (asíncrono: en Firebase reclama un PIN libre con una transacción). Mientras tanto el botón dice *"Creando sala..."* y queda deshabilitado; si falla, el error en español sale en el `SnackBar` y la pantalla no cambia. Si todo va bien, reemplaza la ruta por `HostWaitingRoomScreen`.

#### 1.3 `HostWaitingRoomScreen` ✅
Tarjeta `Obsidian` con el **PIN** de 4 dígitos y botón de copiar (medallón `Lavender`) y `PlayersLobbyCard` (cada jugador con su `PlayerAvatarIcon` de 38 px en el color único que se le asignó al entrar, insignia `HOST` y cupos vacíos punteados hasta el mínimo; el contador muestra `n / 3 mín.` hasta completar el mínimo y luego `n / 11 máx.`, y el título baja de línea si no cabe). La lista crece en columna dentro de un `SingleChildScrollView`, así que 11 jugadores caben a 360 × 640. Se actualiza en vivo desde `/salas/{pin}/jugadores`. **Comenzar Partida** se habilita con **3 a 11 jugadores** (`LobbyController.minJugadores` / `maxJugadores`) y reemplaza la ruta por `RoomStateRouter`. El botón de prueba *"Simular entrada de jugador"* solo aparece en modo simulación (`esSimulacion`) y llena la sala hasta 11. `PopScope` → *"¿Cerrar la sala y salir?"*: elimina `/salas/{pin}` para todos.

#### 1.4 `PlayerJoinScreen` ✅
Formulario de PIN de 4 dígitos + alias y botón **Unirse** (*"Entrando..."* mientras valida). `unirseASala()` comprueba, en este orden, y muestra el error correspondiente en el `SnackBar`:
- PIN de 4 dígitos entre 1000 y 9999 → *"El PIN debe tener 4 dígitos (1000 a 9999)."*
- la sala existe → *"No existe ninguna sala con el PIN NNNN."*
- sigue en `lobby` → *"La partida de esta sala ya comenzó."*
- hay cupo (máx. 11) → *"La sala está llena: ya hay 11 jugadores."*
- el alias no está repetido → *"Ya hay alguien llamado "X" en la sala. Elige otro alias."*
- conexión → *"No se pudo conectar con la sala. Revisa tu conexión e inténtalo de nuevo."* (timeout de 10 s)

Si todo va bien, escribe `/salas/{pin}/jugadores/{playerId}` con el primer color libre, programa `onDisconnect().remove()` sobre ese nodo y pasa a `PlayerWaitingRoomScreen`.

#### 1.5 `PlayerWaitingRoomScreen` ✅
Resumen de la configuración (modos, tiempo, temas), jugadores en sala (en vivo) y aviso *"Esperando a que el anfitrión inicie la partida..."*. `PopScope` → *"¿Abandonar la sala?"* (elimina solo el nodo propio).
- **Inicio de partida:** `VigilanteSala` (`lobby/widgets/vigilante_sala.dart`) detecta que `fase_actual` dejó `lobby` (o que el anfitrión ya está generando la ronda 1) y reemplaza la ruta por `RoomStateRouter`.
- **Sala cerrada:** si `/salas/{pin}` desaparece (el anfitrión salió o se desconectó), muestra el aviso brutalista *"La sala se cerró"* (`showSalaCerradaDialog`, un solo botón *Volver al inicio*) y vuelve a `HomeScreen`. La sala de espera del anfitrión usa el mismo vigilante para el aviso.

---

### Componentes compartidos de partida (`lib/core/widgets/`)

#### `SegmentedRoundBar` ✅
Barra superior de todas las pantallas de ronda.
- Fila superior: `RONDA n/5`, **insignia del modo activo** (`DEBATE ABSURDO` / `SEÑALADOS`, valor de `modo_ronda_actual`) y botón circular **`?`** de ayuda rápida.
- Fila inferior: **5 bloques de progreso**. Completados: rellenos del color de primer plano; actual: `Cream` (o `Lavender` en fondo oscuro) con borde grueso; futuros: solo contorno atenuado.
- `sobreFondoOscuro: true` invierte la paleta para el lienzo `Obsidian` del temporizador.
- El `?` abre `showModeHelpDialog()` (las reglas de *Señalados* describen ya el careo de 13 s y el revelado por consenso): tarjeta (desplazable si no cabe) con resumen y 3 reglas numeradas del modo (`ModoJuegoInfo`), sin sacar al jugador de la ronda. Reemplaza las pantallas introductorias por modo. Con `onNoVolverAMostrar` añade la casilla neobrutalista **"No volver a mostrar"** (ver `DebateRoleScreen`). `onAyuda` permite al llamador interceptar el `?` (p. ej. `DebateRoleScreen` y `SenaladosVotingScreen` reutilizan su propio modal, que arranca la secuencia escalonada al cerrarse).

#### `HoldToRevealCard` ✅
Capa de privacidad táctil. **Oculta:** círculo `Lavender` de 84 px con contorno `Cream` de 2 px y candado `Obsidian` (`Icons.lock_rounded`), la instrucción *"MANTÉN PARA REVELAR TU POSTURA"* y el subtítulo *"Mantén tu pantalla oculta de los demás"*. **Revelada:** tarjeta `Cream` con contorno `Obsidian` de 2.5 px y radio 18 que muestra el contenido secreto.
- Un `GestureDetector` con `HitTestBehavior.opaque` cubre toda la superficie: `onTapDown` revela (tras `kPressTimeout`, ~100 ms) y `onTapUp` / `onTapCancel` ocultan; si el dedo sigue apoyado, `onLongPressStart` mantiene el revelado y `onLongPressEnd` / `onLongPressCancel` ocultan al soltar. Al ganar la pulsación larga, el tap se cancela en el mismo frame, sin parpadeo.
- El contenido secreto **no se construye** mientras está oculto. Al revelar emite `HapticFeedback.selectionClick()`. `onRevealChanged` avisa al padre de cada cambio.
- **Fondo claro:** `BrutalistCard` `Obsidian` con borde y sombra geométrica.
- **`sobreFondoOscuro: true`:** sin borde ni sombra; la capa oculta se funde con el lienzo `Obsidian`, centrada y escalada con `FittedBox` si el alto es pequeño, y la instrucción sube a 24 px.
- **`expandir: true`:** ocupa todo el espacio que le asigna su padre (`Expanded`) y toda esa área es superficie táctil. Revelada, la tarjeta `Cream` llena todo el ancho y alto (padding 20, o 16 si el alto es menor de 340 px).
- Uso actual: solo `DebateTimerScreen`, cuando el teléfono está sobre la mesa (ver 2.2).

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
- `CargaGameMasterScreen` / `BarraCargaBrutalista` (`carga_game_master.dart`): espera mientras responde el LLM. Lienzo `Lavender`, `BrutalistCard` `Cream` con el `PensadorRotativo` (110 px, contorno `Obsidian`, un retrato cada **1300 ms** con fundido de 300 ms), el título de la espera (*"EL GAME MASTER PREPARA LA RONDA N..."* o *"EL JURADO DELIBERA..."*), el subtítulo *"El Game Master está pensando. Nadie toque nada."* y una barra indeterminada: carril `Cream` con contorno `Obsidian` de 2.5 px y un bloque `Obsidian` que lo recorre de lado a lado. Sin degradados, sin sombras difuminadas y sin `CircularProgressIndicator`. La variante *"La sala se cerró"* usa `mostrarPensadores: false`.
- `PensadorRotativo` (`pensador_rotativo.dart`): medallón circular (`IllustrationMedallion`) que rota entre los 14 retratos de `pensadores/` con un `AnimatedSwitcher` (fundido de 300 ms). Por defecto elige al azar sin repetir el inmediato anterior; con `reverse: true` empieza en el último de `ThinkerAvatars.all` y retrocede uno por tick, con vuelta al último. Intervalos: `intervaloPausado` (1400 ms) e `intervaloCarga` (1300 ms). El `Timer.periodic` se cancela en `dispose()`.
- `EtiquetaOrigenIa` (`etiqueta_origen_ia.dart`): solo en `kDebugMode`, muestra el origen del contenido del Game Master (`MetaLlm.etiqueta`, p. ej. `GROQ · 120B · 680ms`); ver `docs/03` §5.2.

---

### Enrutador de partida — `RoomStateRouter` ✅ (`lib/features/game_router/`)

Raíz de la partida activa. Llama a `iniciarPartida()` al montarse, elige la pantalla según el par **(`modo_ronda_actual`, `fase_actual`)** y monta un árbol nuevo para cada par `(ronda_actual, fase_actual)` (reinicia relojes, selecciones y animaciones). Contiene el `PopScope(canPop: false)` de las rondas, que cubre a todas las pantallas de juego porque comparten ruta:
- Anfitrión → *"¿Terminar y cerrar la sala?"* · Invitado → *"¿Abandonar la partida?"*.
- En `diagnostico` el router no actúa y cede el retroceso al `PopScope` propio de `FinalDiagnosisScreen` (Flutter avisa a todos los `PopScope` de la ruta, así se evita un doble diálogo).
- Mientras `PartidaController.cargandoIa` es `true` (el anfitrión espera el dilema, el veredicto o el diagnóstico; en los invitados, `estado/cargando_ia`), el router monta `CargaGameMasterScreen` en lugar de la pantalla de la fase. Una vez visible, la carga se mantiene al menos **2.6 s** (`RoomStateRouter.duracionMinimaCarga`, dos ciclos del carrusel) aunque el LLM responda antes; es un retardo solo de interfaz, no retrasa la FSM ni Firebase. También la muestra (*"SINCRONIZANDO CON LA SALA..."*) mientras un invitado aún no recibe la sala. El `PopScope` sigue activo. Sin API keys el banco local responde en el mismo frame y la carga no aparece.

| `fase_actual` | `debate_absurdo` | `senalados` |
| :------------ | :--------------- | :---------- |
| `ronda_activa` (`debate_iniciado = false`) | `DebateRoleScreen` | — |
| `ronda_activa` (`debate_iniciado = true`) | `DebateTimerScreen` | — |
| `votacion` | `DebateDecisionScreen` | `SenaladosVotingScreen` |
| `careo` | — | `SenaladosDiscussionScreen` |
| `resultados_ronda` | `RoundResultsScreen` | `RoundResultsScreen` |
| `diagnostico_final` | `FinalDiagnosisScreen` (con `partida.crearDiagnostico()`, creado una sola vez) | ← |

Versión actual: `StreamBuilder` sobre `PartidaController.cambios`. Recibe el controlador de `lobbyController.crearPartida()`: `FirebasePartidaController` en producción (emite tras cada instantánea de `/salas/{pin}`, así que todos los teléfonos cambian juntos) o `MockPartidaController` en modo simulación. Si la sala desaparece, muestra *"La sala se cerró"* y vuelve a `HomeScreen`. Al salir con confirmación, el anfitrión elimina la sala y un invitado solo su nodo.

---

### Grupo 2 — Debate Absurdo (`lib/features/debate/`)

Controlador simulado: `MockPartidaController` (`lib/features/game_router/data/mock_partida_controller.dart`). Visuales por rol: `widgets/debate_role_visuals.dart`.

| Rol | Ilustración (solo donde aplica) | Instrucción |
| :-- | :------------------------------ | :---------- |
| Defensor | `pensadores/sartre.png` | Sostén tu postura a muerte. No importa lo que pienses de verdad. |
| Detractor | `pensadores/nietzsche.png` | Destruye la postura contraria. Sin piedad y sin cambiar de bando. |
| Público | `pensadores/foucault.png` | Escucha a ambos y decide quién defendió mejor su postura. |

Los avatares de jugador (candidatos, espera y ganador) son `PlayerAvatarIcon` con `MockPartidaController.avatarColorIndexDe(uid)`.

**Tamaño de los bandos:** con 3 a 6 jugadores, **1 vs. 1** (1 Defensor, 1 Detractor, el resto Público); con 7 a 11, **2 vs. 2** (2 Defensores, 2 Detractores, el resto Público), rotando en bloques para que todos debatan al menos una vez (`docs/02` §3.3). `MockRonda` expone `defensorIds` / `detractorIds` (y `defensorId` / `detractorId`, el primero de cada lista), `companeroDe(uid)` y `equipoDe(representante)`; `PartidaController.aliasBando(representante)` une los alias con " y " (`"Ana y Luis"`).

#### 2.1 `DebateRoleScreen` (fase `roles`) ✅
Lectura del dilema, del rol y sorteo visual del turno. **La postura secreta ya no se muestra aquí**: vive exclusivamente en el Hold-to-Reveal de `DebateTimerScreen`.
1. `SegmentedRoundBar` (su `?` está interceptado por la pantalla: ver paso 6).
2. **Modal automático de instrucciones:** al entrar se abre solo `showModeHelpDialog` de *Debate Absurdo* (el mismo del `?`), con la casilla **"No volver a mostrar"**. Si el jugador la marca, la preferencia se guarda en `MockPartidaController.ocultarAyudaDebate` (preferencia local de sesión, no viaja a Firebase) y el modal deja de abrirse automáticamente en las siguientes rondas de esa partida. El `?` manual sigue siempre disponible.
3. **Aparición secuencial escalonada** (arranca al cerrar el modal, o de inmediato si se omitió). Cada bloque entra con fundido + desplazamiento de 18 px hacia arriba (380 ms):
   1. `DilemaCard` (**EL DILEMA**).
   2. Tras **750 ms**, la **tarjeta de rol** `Obsidian` puramente tipográfica: `TU ROL`, título grande (`DEFENSOR` / `DETRACTOR` / `PÚBLICO`, 34 px) e instrucción breve. En 2 vs. 2, debajo, una píldora `Lavender` con la pareja: *"Tu compañero defensor: <Alias>"* / *"Tu compañero detractor: <Alias>"*.
   3. Tras otros **750 ms**, la sección **¿QUIÉN ABRE EL DEBATE?** con `SpeakerFocusDuel`.
4. **`SpeakerFocusDuel`:** dos tarjetas `DEFENSOR` vs `DETRACTOR` **simétricas** (dos `Expanded` del mismo ancho, misma sombra `(4, 4)` en ambos estados, contenido centrado: rol, alias —en 2 vs. 2, la pareja (`"Ana y Luis"`)— y un hueco fijo de 20 px para la insignia) con un sello `VS` central. El foco (fondo `Obsidian`) salta entre ambas con retardos crecientes (50 → 340 ms, efecto ruleta) y a los **900 ms** se detiene en `primer_orador_id` con un `HapticFeedback.mediumImpact()`, una píldora `ABRE` integrada en el hueco reservado y el texto *"¡ALIAS ABRE EL DEBATE!"* (siempre una sola persona, `primer_orador_id`, también en 2 vs. 2).
5. **Botón sin cuenta regresiva:** el anfitrión ve **"Iniciar debate"** habilitado desde el primer frame (no espera a la secuencia ni al duelo) y el debate empieza **solo** cuando lo pulsa: escribe `debate_iniciado = true` y `tiempo_inicio_fase` (el router monta `DebateTimerScreen`; la pantalla no navega). Invitados: banner *"Esperando a que el anfitrión inicie el debate..."*.
6. El `Timer` de la secuencia escalonada se cancela en `dispose()`.

#### 2.2 `DebateTimerScreen` (fase `debate`) ✅
Inversión cromática total a **`Obsidian`**. Bloque superior compacto y de alto fijo; todo el alto sobrante es para el Hold-to-Reveal.
1. `SegmentedRoundBar(sobreFondoOscuro: true)`.
2. Titular **"TELÉFONOS ABAJO."** (28 px, w900, `Cream`) y subtítulo *"Debate en curso. Mírense a los ojos."*
3. **`ABRE: <ALIAS>`** (primer orador, en mayúsculas; en 2 vs. 2 sigue siendo una sola persona, el primer integrante del bando que abre), alineado a la izquierda justo debajo del subtítulo: mismo `TextStyle` que el titular (`estiloTitulo`), cambiando solo el color a `AppColors.lavender`. Sin fondo, borde ni insignia.
4. **Carrusel circular de pensadores:** `PensadorRotativo(reverse: true, intervalo: 1300 ms)` centrado, de **76 px** en pantallas de menos de 760 px de alto y de **84 px** en el resto, pegado (6 px) encima del cronómetro. Recorre los 14 retratos del último al primero. En pantallas compactas se oculta (`Offstage`, conserva su estado) mientras se mantiene el Hold-to-Reveal, para ceder su alto a la tarjeta.
5. **Tarjeta del cronómetro:** `BrutalistCard` `Lavender` con sombra dura `Cream` desplazada `(5, 5)` y radio 20, que contiene **solo los dígitos** `mm:ss` (cifras tabulares, escalados con `FittedBox` a 54 px de alto), centrados en horizontal y vertical, con padding vertical de 8 px. Se calcula localmente cada 250 ms: `tiempo_debate_seg − ⌊(ahora − tiempo_inicio_fase)/1000⌋`. Al llegar a 0 muestra **"¡TIEMPO!"** y vibra una vez (`HapticFeedback.heavyImpact()`).
6. **Toda la mesa:** `HoldToRevealCard(sobreFondoOscuro: true, expandir: true)` en un `Expanded` entre el cronómetro y el botón inferior. Desde fuera todos los teléfonos se ven iguales (candado y *"MANTÉN PARA REVELAR TU POSTURA"*). Al mantener presionado, la tarjeta `Cream` ocupa todo el bloque con tres secciones separadas por filetes de 1 px (`Column` con `spaceBetween`, escalada con `FittedBox` si no cabe):
   - **`EL DILEMA`** y el dilema de la ronda.
   - **Rol:** `ERES DEFENSOR · TU POSTURA` / `ERES DETRACTOR · TU POSTURA` con la **postura secreta** (`postura_a` / `postura_b`), o `ERES PÚBLICO · TU ROL` con *"Escucha a ambos y decide quién defendió mejor su postura."* En 2 vs. 2, los debatientes ven además *"Tu compañero defensor/detractor: <Alias>"* bajo su postura.
   - **Consejos:** debatientes → *"Defiéndela a muerte. No importa lo que pienses de verdad."*; público → *"Elige a quien argumenta mejor, no a quien tiene razón."*, *"Si alguien acapara más tiempo del debido, párenlo."* y *"Premia la creatividad para sostener lo indefendible."*

   Al soltar se oculta de nuevo. A 360 × 640 no hay `RenderFlex overflow` (lo verifican las pruebas).
7. Anfitrión: **Cerrar debate y votar** (cierre anticipado). Invitados: *"La votación empieza al terminar el tiempo."* Al agotarse el tiempo, el dispositivo anfitrión pasa a `votacion` tras 1.5 s de gracia para que todos los teléfonos lleguen a 00:00 y vibren.

#### 2.3 `DebateDecisionScreen` (fase `votacion`) ✅
- **Público (sin votar):** titular *"¿QUIÉN DEFENDIÓ MEJOR SU POSTURA?"* y aviso de voto secreto. Debajo, **dos tarjetas de candidato (una por bando) que se reparten todo el alto disponible** (`Expanded`). En 1 vs. 1: `PlayerAvatarIcon` del debatiente de 92 px, chip `DEFENSOR` / `DETRACTOR` y alias en 26 px. En 2 vs. 2: los dos avatares apilados (46 px), chip `DEFENSORES` / `DETRACTORES` y la pareja (`"Ana y Luis"`, 21 px, hasta 2 líneas). Ambas con la postura que se defendió (hasta 4 líneas); los avatares se encogen (`FittedBox`) si la tarjeta es más baja. Al tocarla se invierte a `Obsidian` y aparece superpuesto en su esquina superior un sello rotado `✓ SELECCIONADO` (no altera el layout). Botón **Confirmar voto** (deshabilitado hasta elegir): escribe solo `/rondas/{n}/votos/{uid_propio}` con el representante del bando (`defensor_id` / `detractor_id`) y bloquea el voto.
- **Público (ya votó):** tarjeta `Obsidian` con el `PlayerAvatarIcon` **del propio jugador** y *"VOTO REGISTRADO"*.
- **Debatientes (*"EL PÚBLICO DELIBERA"*):** en lugar de su avatar, `PensadorRotativo`: un `Timer.periodic` de **1.4 s** (cancelado en `dispose()`) cambia a un pensador aleatorio de `pensadores/` **sin repetir el inmediato anterior**, con fundido de `AnimatedSwitcher` (300 ms) dentro de un `IllustrationMedallion` de borde `Cream`.
- En ambos casos, debajo, una barra segmentada `VOTOS RECIBIDOS: x DE y`. Nunca se muestra el sentido de los votos hasta el resultado.
- La ronda se resuelve automáticamente cuando votan todos los miembros del público.

---

### Vista compartida (`lib/features/shared_round/`)

#### `RoundResultsScreen` (fase `resultados_ronda`) ✅ *(ambos modos)*
1. `SegmentedRoundBar`, `RONDA n • RESULTADO` y titular *"EL PÚBLICO HA HABLADO"* (debate) o *"LA MESA HA HABLADO"* (Señalados).
2. **Tarjeta del ganador** `Obsidian`: `PlayerAvatarIcon` del ganador (`size: 64`, borde `Cream`) con su color de jugador, chip `GANA EL DEFENSOR/DETRACTOR` y alias; en 2 vs. 2, `GANAN LOS DEFENSORES/DETRACTORES` y la pareja (hasta 2 líneas). El marcador de debate muestra también cada bando con sus alias unidos. En empate: `SIN GANADOR` / **EMPATE** (`pensadores/kohlberg.png`).
3. **Conteo de votos — marcador comparativo:** por debatiente, rol + alias a la izquierda y, a la derecha, el **conteo en 40 px**; debajo, una **barra continua ancha** (26 px, pista `Cream`, borde `Obsidian`, píldora) rellena en proporción a los votos: `Obsidian` para el ganador y `Lavender` para el otro. Se evita deliberadamente el patrón segmentado de `SegmentedRoundBar`.
   - **Porcentaje dentro de la barra** (`67%`, `33%`, `0%`), alineado a la izquierda con cifras tabulares.
   - **Contraste dinámico:** si el relleno es `Obsidian` y cubre **≥ 22 %** de la barra, el número va en `Cream` sobre el relleno; si cubre menos (incluido `0%`) y no alcanza a tapar el texto, va en `Obsidian` sobre la pista `Cream`. Sobre relleno `Lavender` siempre va en `Obsidian`.
4. Tarjeta `Lavender` **`VEREDICTO DE ESTA RONDA:`** con la cita en cursiva (Prompt 2).
**Rama `senalados`:**
- Tarjeta `Obsidian` con el chip `MÁS SEÑALADO • N VOTOS`, el `PlayerAvatarIcon` y el alias. Las barras de `SEÑALAMIENTOS` usan el mismo porcentaje interno con contraste dinámico. En empate: `EMPATE EN LA MESA` y los alias empatados unidos con `·` (`pensadores/kohlberg.png`).
- Marcador **`SEÑALAMIENTOS`** con una fila por jugador (hasta 11, dentro del scroll de la pantalla), ordenada de más a menos votos. La fila del jugador local lleva la etiqueta `TÚ` y los más señalados (incluidos los empates) se pintan en `Obsidian`. No se revela quién votó a quién.

5. Anfitrión: **Siguiente ronda**; en la ronda 5, **Ver diagnóstico final**. De la ronda 3 a la 4 también aparece **Terminar partida** (con confirmación) → `diagnostico_final`. Invitados: banner de espera. Ninguno de los dos botones navega: escriben `fase_actual = diagnostico` y `RoomStateRouter` monta `FinalDiagnosisScreen` con los jugadores y métricas de lo jugado hasta ese momento.

---

### Grupo 3 — Señalados ✅ (`lib/features/senalados/`)

Flujo lineal: **votar primero, hablar después**. Todos son `participante`; el anfitrión también vota. Si ambos modos están activos, las rondas alternan Debate (1, 3, 5) y Señalados (2, 4).

#### 3.1 `SenaladosVotingScreen` (fase `votacion`) ✅
Es la primera fase de la ronda. Replica el ritmo de onboarding de `DebateRoleScreen`:
1. `SegmentedRoundBar` con la insignia `SEÑALADOS` (su `?` abre el mismo modal).
2. **Modal automático de instrucciones:** al entrar se abre `showModeHelpDialog` de *Señalados* con la casilla **"No volver a mostrar"**. La preferencia se guarda en `MockPartidaController.ocultarAyudaSenalados` (sesión local, independiente de la de Debate) y evita que se abra solo en las rondas siguientes.
3. **Aparición escalonada** (al cerrar el modal o de inmediato si se omitió), con `AparicionAnimada` (`lib/core/widgets/aparicion_animada.dart`: `AnimatedOpacity` + `AnimatedSlide` leve; el bloque reserva su sitio e ignora toques mientras está oculto):
   1. `DilemaCard` con la etiqueta **`SEÑALA EN SECRETO`** y la pregunta (*"¿Quién de esta mesa…?"*), más el aviso *"Vota por instinto, antes de hablar. Nadie sabrá a quién señalaste."*
   2. Tras **750 ms**, la **cuadrícula de candidatos** de 2 columnas (celdas de 152 px, dentro de un `SingleChildScrollView`: con 11 jugadores son 10 candidatos en 5 filas y se alcanzan con scroll): una `BrutalistCard` por jugador **excepto uno mismo**, con su `PlayerAvatarIcon` de 72 px en su color y el alias. Al tocarla se invierte a `Obsidian` y aparece el sello superpuesto `✓ SEÑALADO`.
   3. Tras otros **750 ms**, el botón **"Señalar a {alias}"** (bloqueado con *"Elige a alguien de la mesa"* hasta elegir): escribe solo `/rondas/{n}/votos/{uid_propio}` y bloquea el voto.
4. Tras votar: el dilema sigue visible y debajo aparece `EsperandoVotosCard` (*"VOTO REGISTRADO"*, avance `x DE y`).
5. Cuando votan **todos** los jugadores se resuelve la ronda (el resultado se calcula, pero **no se muestra**) y se pasa a `careo`.

#### 3.2 `SenaladosDiscussionScreen` (fase `careo`) ✅ — Careo sin spoiler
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
   - **Solo en modo simulación** (`esSimulacion`): enlace *"Simular listos restantes (mock)"* que marca listos al resto de la mesa. En Firebase cada teléfono escribe su propio `/listos/{playerId}`.
5. **Transición:** cuando **toda la mesa** está lista, o cuando el reloj llega a `0s` (+0.5 s de gracia), se escribe `fase_actual = resultados_ronda` y todos pasan juntos a `RoundResultsScreen`, donde se destapa al más señalado (`PlayerAvatarIcon`), las barras con porcentaje interno y el veredicto. La pantalla no navega.
6. Nunca se muestra quién votó a quién. `primer_comentador_id` sigue en el contrato de datos, pero esta pantalla ya no lo usa.

### Grupo 4 — Diagnóstico ✅ (`lib/features/diagnosis/`)

Controlador: `MockDiagnosisController` (`lib/features/diagnosis/data/mock_diagnosis_controller.dart`), construido con `desdePartida(partida)`. Envía el `resumen_jugadores` al Prompt 3 de `LlmGameMasterService` (Groq → OpenRouter → banco local) con un esquema **1 protagonista + expedientes menores**, para no gastar el catálogo de 16 personajes en una sola partida y dar motivos para jugar otra:
- **Protagonista (1 por partida):** el jugador con mayor **puntuación = debates ganados + señalamientos**. Desempate: más debates jugados → mayor coherencia (`null` cuenta como 0) → azar (para no favorecer al anfitrión, que entra primero). Lo decide Flutter (`LlmGameMasterService`) antes de llamar al LLM; `MockDiagnosisController` aplica la misma regla solo si el servicio devolviera un protagonista ajeno a la sala. Recibe la carta completa con un `personaje_id` del catálogo cerrado elegido por el LLM: si el LLM devuelve uno fuera de `DiagnosisCatalog`, la respuesta se descarta y se pasa al siguiente modelo o al banco local (`docs/03` §4.5). En el banco local se sortea entre los 3 arquetipos que mejor encajan con su partida (el mismo estilo de juego no siempre da la misma carta).
- **El resto de la mesa:** `MockVeredictoSecundario` sin personaje: avatar, alias, etiqueta `SIN ARQUETIPO • PERFIL BAJO` y un comentario satírico de 1–2 líneas (`veredicto_secundario`) sobre por qué pasó desapercibido, que invita a jugar otra partida. No se repite la misma plantilla dentro de la mesa mientras queden disponibles (en mesas grandes alguna puede repetirse).

La pantalla de carga dura como mínimo 1.2 s aunque la respuesta llegue antes. Es la **única** sección de la app que usa `assets/images/personajes/`.

| Dato | Origen |
| :--- | :----- |
| `personaje_id`, `titulo`, `filosofo`, `marcoTeorico`, PNG (solo protagonista) | `DiagnosisCatalog` (catálogo cerrado de 16) |
| `analisis`, `frase` (solo protagonista) | Prompt 3: `diagnostico` y `frase_lapidaria` (banco local: `analisis` = descripción del arquetipo + remate con sus métricas; frase fija por arquetipo) |
| `numero_carta`, `rareza` (solo protagonista) | Calculados en Flutter (número aleatorio de 3 dígitos; rareza según la regla de `docs/03` §4.4) |
| `veredicto_secundario` (resto de la mesa) | Prompt 3: `secundarios[].comentario` (banco local: plantillas según debates jugados/ganados y señalamientos; también rellena a quien el LLM omita) |
| Debates `ganados/jugados`, `SEÑALADO` (rondas como más señalado), `COHERENCIA` % | Calculados en Flutter desde `/jugadores` y `/rondas/{n}/votos`. Coherencia = % de los votos del jugador que coincidieron con el veredicto final de la mesa (sin votos emitidos: valor neutro 40–60) |

#### 4.1 `FinalDiagnosisScreen` (fase `diagnostico_final`) ✅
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
3. **Título del arquetipo:** 23 px, hasta 2 líneas (*"ABOGADO DEL DIABLO"*; los títulos van sin artículo para no asumir género).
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
│   └── images/                              # Ilustraciones editoriales PNG (3x) con canal alfa
│       ├── logo_app.png                     # Fuente del ícono de la app (flutter_launcher_icons); no se empaqueta
│       ├── pensadores/                      # 14 retratos: categorías y toda ilustración de lobby/partida (no avatares)
│       └── personajes/                      # SOLO las 16 cartas del diagnóstico final
│
├── lib/
│   ├── main.dart                          # Punto de entrada, inicialización de Firebase y MaterialApp
│   ├── firebase_options.dart              # Configuración de Firebase por plataforma (FlutterFire)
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
│   │       ├── hold_to_reveal_card.dart   # Capa de privacidad táctil (GestureDetector: tap + pulsación larga)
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
│   │       ├── pensador_rotativo.dart     # Medallón que rota los 14 pensadores (aleatorio o en reversa)
│   │       ├── etiqueta_origen_ia.dart    # Origen del contenido del LLM (solo kDebugMode)
│   │       └── players_lobby_card.dart    # Tarjeta de jugadores conectados y cupos en sala
│   │
│   ├── services/                          # Capa de comunicación externa y lógica de negocio
│   │   ├── firebase_room_service.dart       # Gestión de salas, validación de PIN, votos y limpieza
│   │   ├── llm_game_master_service.dart     # Cliente Groq → OpenRouter → banco local (3 prompts, JSON validado)
│   │   └── share_card_service.dart          # Renderizado de widget a PNG y hoja nativa de compartir
│   │
│   └── features/                          # Módulos de interfaz divididos por flujo de usuario
│       ├── game_router/
│       │   ├── data/
│       │   │   ├── partida_controller.dart          # Motor común: FSM de ambos modos, rondas, votos, Game Master
│       │   │   ├── firebase_partida_controller.dart # Anfitrión publica en /salas/{pin}; invitados reflejan y votan
│       │   │   └── mock_partida_controller.dart     # Un solo dispositivo con bots (pruebas / sin conexión)
│       │   └── room_state_router.dart     # Raíz que elige pantalla por (modo_ronda_actual, fase_actual)
│       ├── lobby/                         # Grupo 1: Entrada, creación y salas de espera
│       │   ├── data/
│       │   │   ├── lobby_controller.dart            # Contrato común del lobby
│       │   │   ├── firebase_lobby_controller.dart   # Crear / unirse a /salas/{pin} y escuchar jugadores
│       │   │   └── mock_lobby_controller.dart       # Lobby simulado para pruebas locales de UI
│       │   ├── widgets/
│       │   │   ├── collage_pensadores.dart      # Franjas fijas de los 14 pensadores del Home
│       │   │   └── vigilante_sala.dart          # Inicio de partida y aviso de sala cerrada en las salas de espera
│       │   ├── home_screen.dart           # Pantalla principal (Crear Sala / Unirse a Sala)
│       │   ├── host_setup_screen.dart     # Configuración de sala, categorías, modos y tiempo
│       │   ├── host_waiting_room_screen.dart    # Sala de espera del anfitrión con PIN y control de inicio
│       │   ├── player_join_screen.dart    # Formulario de ingreso mediante PIN de 4 dígitos
│       │   └── player_waiting_room_screen.dart  # Sala de espera del invitado con resumen de reglas
│       ├── debate/                        # Grupo 2: Flujo bifurcado del modo Debate Absurdo
│       │   ├── widgets/
│       │   │   └── debate_role_visuals.dart     # Título, instrucción e ilustración de cada rol
│       │   ├── debate_role_screen.dart    # Modal de ayuda, dilema → rol → duelo escalonados; el anfitrión inicia el debate
│       │   ├── debate_timer_screen.dart   # TELÉFONOS ABAJO.: ABRE, carrusel inverso, cronómetro y Hold-to-Reveal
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

- **Dart SDK:** `^3.13.1` (restricción de `pubspec.yaml`); el proyecto se valida con Flutter 3.47 (canal stable).
- **Entorno de Ejecución:** Dispositivo físico Android/iOS con depuración USB habilitada, emulador configurado o entorno de escritorio nativo (Linux/macOS/Windows) para pruebas rápidas de interfaz.
- **Credenciales de Servicios:** archivo de configuración de Firebase (`android/app/google-services.json`, ignorado por git; `GoogleService-Info.plist` para iOS) y, opcionalmente, claves del LLM en `env.json` (ignorado por git). Sin Firebase, la app cae al modo simulación; sin claves, al banco local del Game Master.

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

6. **Regenerar el ícono de la app** (solo si cambia `assets/images/logo_app.png`): `flutter_launcher_icons` (dependencia de desarrollo, configurada en `pubspec.yaml`) genera los `mipmap-*` de Android, el ícono adaptativo (fondo `#BCBDF0`, `AppColors.lavender`; primer plano `logo_app.png`; `min_sdk_android: 21`) y el `AppIcon` de iOS (`remove_alpha_ios: true`):
   ```bash
   dart run flutter_launcher_icons
   ```
   La versión 0.14.4 introduce en `ios/Runner.xcodeproj/project.pbxproj` la línea `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = AppIcon`, que rompe la compilación de iOS: revertir ese archivo tras ejecutarlo (`git checkout ios/Runner.xcodeproj/project.pbxproj`).
