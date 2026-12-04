# Absurd APP

Juego de interacción social para móviles, multijugador y presencial, con un LLM como _Game Master_. Partidas de 5 rondas para **3 a 11 personas** reunidas en la misma habitación.

> Toda la base de código (identificadores, interfaz, comentarios y documentación) está en español.

---

## 1. Descripción

**Absurd APP** es un juego de interacción social móvil y multijugador local para **3 a 11 amigos** reunidos en persona. Actúa como un árbitro incómodo: obliga a quienes comparten una habitación a dejar el dispositivo unos momentos sobre la mesa, mirarse a los ojos y defender en voz alta posturas moralmente indefendibles, o señalar quién podría ser el protagonista de una situación igual de indefendible.

Cada partida tiene 5 rondas, que alternan dos modos de juego (_Debate Absurdo_ y _Señalados_) sobre seis temáticas éticas y psicológicas. Al final, cada jugador recibe un diagnóstico satírico. Solo el protagonista de la partida descubre en su carta el marco filosófico detrás de su comportamiento.

### Justificación

La idea surge con la intención de disminuir el impacto negativo de la tecnología en las interacciones humanas. Es evidente para la mayoría de las personas que las formas de interacción en los eventos sociales han cambiado a lo largo de los años. Con la adopción de los dispositivos móviles como accesorios multifuncionales indispensables en el día a día, resulta difícil pedirle a una persona que ignore las notificaciones para prestar atención al momento presente.

Los temas de conversación, que antes eran variados y capaces de fortalecer lazos y acercar a las personas, han sido reemplazados casi en su totalidad por tendencias que cambian semana tras semana; como resultado, se empobrece y homogeneiza la diversidad y la cultura de la población. Esto deja de lado la profundización en los temas, el pensamiento crítico, las relaciones interpersonales y las cuestiones y sentimientos que nos hacen humanos.

Absurd App busca que las personas se cuestionen, miren a su alrededor y conversen sobre cuestiones inherentemente humanas; que se quiten por un momento la máscara y el velo de las tendencias actuales y que, de forma absurda, disfruten un momento más de tantos.

El sistema opera como un laboratorio social de cinco rondas. Mientras los participantes discuten, negocian lealtades y se traicionan mutuamente, un modelo de lenguaje actúa como un maquina de juegos automatizada. Sin mencionar tecnicismos ni palabras sofisticadas durante la partida, el motor evalúa las decisiones del grupo a través de diversos marcos teóricos.

Al concluir la sesión, la aplicación abandona toda cortesía y entrega a cada jugador una tarjeta con el diagnóstico satírico de su verdadera arquitectura moral (Parodia de resultado de "test de personalidad").

---

## 2. Arquitectura y stack

### Stack tecnológico

| Capa                          | Tecnología                                                                                                                                                          |
| :---------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Interfaz y lógica             | **Flutter** (Material) y **Dart** `^3.13.1`                                                                                                                         |
| Sincronización en tiempo real | **Firebase Realtime Database** (`firebase_core ^5.2.0`, `firebase_database ^13.1.0`)                                                                                |
| Identidad de jugador          | Identificador local por dispositivo generado por `FirebaseRoomService` (la app **no** usa Firebase Authentication; el acceso se controla con `database.rules.json`) |
| Inferencia principal          | **Groq Cloud**: `openai/gpt-oss-120b`, con reintento en `openai/gpt-oss-20b`                                                                                        |
| Inferencia de respaldo        | **OpenRouter**: `openrouter/free`                                                                                                                                   |
| Red y compartir               | `http ^1.6.0`, `share_plus ^13.3.1`, `path_provider ^2.1.6`                                                                                                         |
| Herramientas de desarrollo    | `flutter_lints ^6.0.0`, `flutter_launcher_icons ^0.14.4`                                                                                                            |

### Arquitectura _host-authoritative_

No hay servidor backend. Cada sala es un árbol JSON aislado en `/salas/{pin}` (PIN de 4 dígitos), con los nodos `config`, `estado`, `jugadores`, `rondas/{1..5}` y `diagnostico_final`.

- **El anfitrión (host) es la autoridad.** Es el único que avanza la máquina de estados, escribe `estado`, el contenido de `rondas` y `diagnostico_final`, y ejecuta las **11 llamadas remotas** de cada partida: 2 por ronda (dilema y veredicto) más 1 diagnóstico final.
- **Los invitados** escuchan `/salas/{pin}` en tiempo real y solo escriben sus propias hojas: `jugadores/{id}`, `rondas/{n}/votos/{id}` y `rondas/{n}/listos/{id}`.
- **La navegación la dirige el estado.** `RoomStateRouter` es un `StreamBuilder` sobre `PartidaController.cambios` que elige la pantalla según `modo_ronda_actual` y `fase_actual`. Las pantallas de juego nunca llaman a `Navigator.push`.
- **Los temporizadores no se escriben cada segundo.** El host publica solo `tiempo_inicio_fase` (Unix ms) y cada dispositivo calcula localmente el tiempo restante.
- **Generación por ronda.** Al iniciar, los modos, roles y turnos de las 5 rondas se planifican de forma determinista. El LLM genera el dilema de la ronda 1, y cada dilema siguiente se precarga durante `resultados_ronda`.

### Cascada de inferencia, resiliencia y trazabilidad

```text
Groq openai/gpt-oss-120b
   └─(429, 5xx o FormatException)→ Groq openai/gpt-oss-20b
        └─(falla)→ OpenRouter openrouter/free
             └─(falla o sin claves)→ _BancoLocal (offline, síncrono)
```

- **Parámetros:** temperatura `0.75`, _timeout_ de `10 s` por llamada y `response_format: json_object` solo en Groq.
- **Tope de tokens:** `2048` para dilemas y veredictos y `3072` para el diagnóstico (`maxTokensDiagnostico`).
- **Validación:** toda respuesta se valida (JSON, longitudes y filtro `_teoria` contra filósofos y jerga académica en las rondas). Si no pasa, se descarta y se baja un nivel en la cascada.
- **Trazabilidad:** cada respuesta lleva un `MetaLlm` (proveedor, modelo y latencia), que se publica en Firebase como `meta_llm`.
- **Etiqueta de depuración:** en `kDebugMode`, el widget `EtiquetaOrigenIa` muestra el origen como insignia: `GROQ · 120B · 680ms`, `OPENROUTER · …` o `BANCO LOCAL`.

---

## 3. Estructura del proyecto

```text
absurd_app/
├── analysis_options.yaml
├── CLAUDE.md
├── database.rules.json
├── env.example.json
├── env.json                    # local, ignorado por Git
├── firebase.json
├── pubspec.lock
├── pubspec.yaml
├── README.md
├── android/
│   └── app/google-services.json   # local, ignorado por Git
├── ios/  linux/  macos/  web/  windows/
├── assets/
│   └── images/
│       ├── logo_app.png           # solo para flutter_launcher_icons
│       ├── pensadores/            # 14 retratos
│       └── personajes/            # 16 cartas de arquetipo
├── docs/
│   ├── 01_especificacion_pantallas.md
│   ├── 02_esquema_firebase_fsm.md
│   ├── 03_prompts_game_master.md
│   └── 04_justificacion_hci.md
├── lib/
│   ├── main.dart
│   ├── firebase_options.dart
│   ├── core/
│   │   ├── constants/
│   │   ├── theme/
│   │   └── widgets/
│   ├── features/
│   │   ├── game_router/   (+ data/)
│   │   ├── lobby/         (+ data/, widgets/)
│   │   ├── debate/        (+ widgets/)
│   │   ├── senalados/
│   │   ├── shared_round/
│   │   └── diagnosis/     (+ data/, widgets/)
│   └── services/
└── test/
    ├── support/backend_en_memoria.dart
    ├── debate_flow_test.dart
    ├── diagnosis_flow_test.dart
    ├── firebase_multijugador_test.dart
    ├── llm_game_master_service_test.dart
    ├── partida_grande_test.dart
    ├── senalados_flow_test.dart
    └── widget_test.dart
```

---

## 4. Descripción específica de archivos, carpetas y contenido

### `/docs`

Los documentos de diseño son la especificación del proyecto y se mantienen sincronizados con el código. Conviene leerlos antes de modificar un área.

| Documento                                                               | Contenido                                                                                                                                                                                            |
| :---------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| [`01_especificacion_pantallas.md`](docs/01_especificacion_pantallas.md) | Cada pantalla, funcional y visualmente: lobby, roles, debate, votación, careo, resultados y diagnóstico. Incluye el árbol del proyecto, el catálogo de widgets y las reglas de _layout_ a 360 × 640. |
| [`02_esquema_firebase_fsm.md`](docs/02_esquema_firebase_fsm.md)         | Árbol JSON de Realtime Database, quién escribe cada nodo, la máquina de estados (fases y transiciones), la rotación de roles 1 vs. 1 / 2 vs. 2 y las reglas de `database.rules.json`.                |
| [`03_prompts_game_master.md`](docs/03_prompts_game_master.md)           | Los tres _system prompts_ (copia literal del código), los contratos JSON, las temáticas, la validación, el filtro `_teoria`, la cascada de modelos y el banco local.                                 |
| [`04_justificacion_hci.md`](docs/04_justificacion_hci.md)               | Fundamentos de Interacción Humano-Computadora: _phubbing_, tecnología convivencial, voto ciego, interfaz efímera y decisiones de diseño ético.                                                       |

### `/lib`

#### `lib/core/`

Piezas compartidas por todas las pantallas.

- **`constants/`**
  - `app_colors.dart`: la paleta única. `lavender #BCBDF0`, `obsidian #1D1D1F` y `cream #FAF5F0`.
  - `game_categories.dart`: las **6 categorías** temáticas y su pensador vinculado.
  - `thinker_avatars.dart`: los **14 pensadores oficiales** con sus retratos.
  - `diagnosis_catalog.dart`: `DiagnosisCatalog`, el catálogo cerrado de **16 arquetipos** del diagnóstico final.
  - `player_avatar_colors.dart`: los 8 colores de avatar de jugador, reutilizados de forma cíclica a partir del noveno jugador.
  - `app_info_content.dart`: los textos de ayuda.
- **`theme/app_theme.dart`:** el tema Material neobrutalista (bordes gruesos y sombras sólidas desplazadas, sin degradados ni desenfoques).
- **`widgets/`:** componentes reutilizables.
  - `BrutalistCard` y `BrutalistButton`.
  - `PensadorRotativo`: medallón que rota entre retratos, opcionalmente en reversa.
  - `HoldToRevealCard`: postura secreta que solo se ve al mantener pulsado.
  - `EtiquetaOrigenIa`: origen del LLM, visible solo en _debug_.
  - `CargaGameMasterScreen` (`carga_game_master.dart`), `DilemaCard`, `SegmentedRoundBar`, `PlayersLobbyCard`, `PlayerAvatarIcon`, `EsperandoVotosCard`, `SelloSeleccionado`, `ExitConfirmDialog`, entre otros.

#### `lib/features/`

Módulos organizados por flujo.

| Módulo          | Contenido                                                                                                                                                                                                                                                                                                          |
| :-------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `lobby/`        | `home_screen`, `host_setup_screen` (nombre, categorías, modos y tiempo), `host_waiting_room_screen` y `player_waiting_room_screen` para salas de 3 a 11, y `player_join_screen` (PIN y alias). En `data/`: la interfaz `LobbyController` y sus implementaciones `FirebaseLobbyController` y `MockLobbyController`. |
| `game_router/`  | `room_state_router` (navegación reactiva y `PopScope` único durante la partida). En `data/`: `PartidaController` (motor de la máquina de estados compartido), `FirebasePartidaController` y `MockPartidaController`.                                                                                               |
| `debate/`       | Flujo _Debate Absurdo_ 1 vs. 1 o 2 vs. 2: `debate_role_screen`, `debate_timer_screen` ("TELÉFONOS ABAJO.") y `debate_decision_screen`.                                                                                                                                                                             |
| `senalados/`    | Flujo _Señalados_: `senalados_voting_screen` (voto ciego) y `senalados_discussion_screen` (careo).                                                                                                                                                                                                                 |
| `shared_round/` | `round_results_screen`: marcador, ganador y veredicto del Game Master.                                                                                                                                                                                                                                             |
| `diagnosis/`    | `final_diagnosis_screen`, `TradingCardWidget` (carta del protagonista) y `MockDiagnosisController` (métricas y protagonista). Exporta la carta como PNG.                                                                                                                                                           |

#### `lib/services/`

- `llm_game_master_service.dart`: `LlmGameMasterService`. Contiene los tres prompts, las temáticas, el filtro `_teoria`, la cascada Groq → OpenRouter → `_BancoLocal` y `MetaLlm`.
- `firebase_room_service.dart`:
  - `FirebaseRoomService`: crea y une salas, aplica el cupo de 3 a 11, publica y elimina salas y registra `onDisconnect`.
  - `BackendSala`: abstracción del acceso a la base de datos que permite sustituir Firebase por un backend en memoria en las pruebas.
- `share_card_service.dart`: `ShareCardService`. Captura un widget como PNG (`pixelRatio` 3.0) y lo comparte con `share_plus`.

#### `lib/firebase_options.dart`

`DefaultFirebaseOptions`, generado con **FlutterFire CLI**. Tiene configuración para Android, iOS y Web. En macOS, Windows y Linux lanza `UnsupportedError`, lo que activa el modo simulación.

#### `lib/main.dart`

Punto de entrada. Inicializa Firebase con `DefaultFirebaseOptions.currentPlatform` y usa `FirebaseLobbyController`. Si la inicialización falla (plataforma sin configuración o error de red o servicio), registra el motivo con `debugPrint` y arranca con `MockLobbyController` (modo simulación).

### `/test`

| Archivo                             | Cobertura                                                                                                                                                                                                           |
| :---------------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `support/backend_en_memoria.dart`   | `ArbolEnMemoria` y `ClienteEnMemoria`: un `BackendSala` en memoria para probar flujos de Firebase sin red.                                                                                                          |
| `debate_flow_test.dart`             | Flujo completo de _Debate Absurdo_: roles, temporizador, Hold-to-Reveal, votación, resultados, `HomeScreen` y _layouts_ en varios tamaños.                                                                          |
| `diagnosis_flow_test.dart`          | Protagonista, desempates, carta y comentarios secundarios del diagnóstico final.                                                                                                                                    |
| `firebase_multijugador_test.dart`   | Varios "teléfonos" sobre el árbol en memoria: PIN, cupo de 11 (rechazo del jugador 12), partida completa en la que los invitados solo escriben sus hojas y nunca llaman al LLM, y ronda 2 vs. 2 con 7 dispositivos. |
| `llm_game_master_service_test.dart` | Cascada de modelos, contratos JSON, validaciones, filtro `_teoria`, banco local y sincronía entre catálogo, perfiles y assets.                                                                                      |
| `partida_grande_test.dart`          | Mesas de 3 a 11: plan 1 vs. 1 / 2 vs. 2, rotación, victoria por dupla y _layouts_ a 360 × 640 con 11 jugadores.                                                                                                     |
| `senalados_flow_test.dart`          | Flujo de _Señalados_: voto ciego, careo y resultados.                                                                                                                                                               |
| `widget_test.dart`                  | Prueba de humo de arranque (`AbsurdApp smoke test`).                                                                                                                                                                |

### Archivos de configuración y raíz

| Archivo                 | Propósito                                                                                                                                                                                                                                                                                                                                                                                                     |
| :---------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `analysis_options.yaml` | Incluye `package:flutter_lints/flutter.yaml` y excluye del análisis `build/` y las carpetas de plataforma (`android/`, `ios/`, `web/`, `windows/`, `macos/`, `linux/`).                                                                                                                                                                                                                                       |
| `CLAUDE.md`             | Guía del repositorio para asistentes de código: comandos, estado actual, arquitectura y convenciones del equipo.                                                                                                                                                                                                                                                                                              |
| `database.rules.json`   | Reglas de seguridad y validación de Realtime Database. Permiten PIN `1000`–`9999`; solo se crea una sala en fase `lobby` con su host; solo se dan de alta jugadores durante el `lobby`; alias de 1 a 20 caracteres; `avatar_color_index` entre 0 y 7; votos de una sola escritura durante `votacion`; `listos` durante `careo`. El cupo de 11 lo aplica el cliente, porque las reglas no pueden contar hijos. |
| `env.example.json`      | Plantilla de claves: `GROQ_API_KEY` y `OPENROUTER_API_KEY`. Opcionalmente admite `GROQ_MODEL`.                                                                                                                                                                                                                                                                                                                |
| `env.json`              | **Archivo local, ignorado por Git.** Contiene las claves reales y se pasa con `--dart-define-from-file=env.json`.                                                                                                                                                                                                                                                                                             |
| `firebase.json`         | Configuración de Firebase CLI. Apunta las reglas de la base de datos a `database.rules.json`.                                                                                                                                                                                                                                                                                                                 |
| `pubspec.yaml`          | Metadatos (`version: 1.0.0+1`), SDK, dependencias, assets y configuración de `flutter_launcher_icons`.                                                                                                                                                                                                                                                                                                        |
| `pubspec.lock`          | Versiones exactas resueltas de las dependencias.                                                                                                                                                                                                                                                                                                                                                              |
| `README.md`             | Este documento.                                                                                                                                                                                                                                                                                                                                                                                               |

Además:

- **`/assets`:** imágenes de la app; ver la §6.
- **`android/app/google-services.json`:** configuración de Firebase para Android. **Archivo local, ignorado por Git.** El plugin `com.google.gms.google-services` lo exige para compilar en Android.

---

## 5. Dependencias, requisitos y ejecución local

### Dependencias y requisitos del entorno

| Requisito | Versión                                                                   |
| :-------- | :------------------------------------------------------------------------ |
| Dart SDK  | `^3.13.1` (restricción de `environment.sdk` en `pubspec.yaml`)            |
| Flutter   | Canal _stable_ con Dart 3.13.1 o superior (verificado con Flutter 3.47.1) |

Dependencias principales (`pubspec.yaml`):

| Paquete                                             | Uso                               |
| :-------------------------------------------------- | :-------------------------------- |
| `firebase_core ^5.2.0`, `firebase_database ^13.1.0` | Salas en tiempo real              |
| `http ^1.6.0`                                       | Llamadas a Groq y OpenRouter      |
| `share_plus ^13.3.1`, `path_provider ^2.1.6`        | Exportar y compartir la carta PNG |
| `flutter_lints ^6.0.0` (dev)                        | Reglas de análisis                |
| `flutter_launcher_icons ^0.14.4` (dev)              | Generar el ícono de la app        |

- **Android:** Android SDK (con `compileSdk` y `targetSdk` heredados de Flutter), `minSdk` 23 (`maxOf(flutter.minSdkVersion, 23)`), `applicationId` `com.absurdapp.absurd_app` y un dispositivo con depuración USB activa o un emulador.
- **Linux (escritorio):** la cadena de herramientas de escritorio de Flutter: `clang`, `cmake`, `ninja-build`, `pkg-config` y `libgtk-3-dev`. Sin configuración de Firebase para Linux, la app corre en modo simulación.

Para comprobar el entorno:

```bash
flutter doctor
```

### Instalación

```bash
# 1. Clonar el repositorio
git clone <URL_DEL_REPOSITORIO> absurd_app
cd absurd_app

# 2. Instalar dependencias
flutter pub get

# 3. Crear el archivo local de claves a partir de la plantilla
cp env.example.json env.json
#    y editar env.json con las claves reales de Groq y OpenRouter
```

Para configurar Firebase:

```bash
# Opción A: regenerar la configuración con FlutterFire CLI
dart pub global activate flutterfire_cli
flutterfire configure        # actualiza lib/firebase_options.dart

# Opción B: copiar manualmente el archivo de Android desde la consola de Firebase
#   → android/app/google-services.json  (no se versiona)

# Publicar las reglas de Realtime Database (requiere Firebase CLI)
firebase deploy --only database
```

### Ejecución y despliegues

**Modo debug sin credenciales.** El Game Master responde desde `_BancoLocal` y la insignia de depuración muestra `BANCO LOCAL`.

```bash
flutter run
```

**Modo debug con credenciales.** Activa la cascada Groq → OpenRouter y la insignia muestra, por ejemplo, `GROQ · 120B · 680ms`.

```bash
flutter run --dart-define-from-file=env.json
```

**Dispositivo físico conectado por USB:**

```bash
flutter devices                                            # obtener el DEVICE_ID
flutter run -d <DEVICE_ID>                                 # sin credenciales
flutter run -d <DEVICE_ID> --dart-define-from-file=env.json   # con credenciales
```

**Generación del `.apk`:**

```bash
flutter build apk --release --dart-define-from-file=env.json
# Resultado: build/app/outputs/flutter-apk/app-release.apk
```

> Las claves de `env.json` quedan compiladas dentro del APK. Distribúyelo solo a personas de confianza.

**Regenerar el ícono de la app** a partir de `assets/images/logo_app.png`:

```bash
dart run flutter_launcher_icons
# v0.14.4 corrompe el proyecto de Xcode: revertir ese archivo después
git checkout -- ios/Runner.xcodeproj/project.pbxproj
```

### Modo simulación

`main.dart` cambia automáticamente a `MockLobbyController` cuando `Firebase.initializeApp` falla. Esto ocurre en dos casos:

- **Escritorio sin configuración** (Linux, Windows, macOS): `DefaultFirebaseOptions` lanza `UnsupportedError`. Por ejemplo:

  ```bash
  flutter run -d linux
  ```

- **Error en la inicialización de Firebase** en cualquier plataforma.

> En Android, la falta de `google-services.json` no activa el modo simulación: impide compilar, porque el plugin de Gradle lo requiere.

En modo simulación:

- Todo ocurre en un solo dispositivo y la partida (`MockPartidaController`) replica la misma máquina de estados en memoria.
- El botón **"Simular entrada de jugador"** del lobby agrega jugadores simulados hasta llenar la sala (**11 jugadores**).
- Los bots votan solos, con un retardo aleatorio, así que se puede jugar una partida completa en solitario.
- El Game Master funciona igual: sin claves usa `_BancoLocal`, y con `--dart-define-from-file=env.json` consume la API real de Groq u OpenRouter.

```bash
flutter run -d linux --dart-define-from-file=env.json
```

---

## 6. Reglas de assets

Las carpetas `pensadores/` y `personajes/` se declaran en `pubspec.yaml` y se empaquetan con la app. Todas las imágenes son PNG con nombres en `snake_case` y sin acentos.

| Ruta                         | Contenido                                                                                                                                                                                                                                                                                                                                                                                                     | Uso                                                                                                                                                                                                |
| :--------------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | :------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `assets/images/pensadores/`  | **14 retratos** de los pensadores oficiales: `bandura`, `bauman`, `beauvoir`, `camus`, `foucault`, `greene`, `haidt`, `kant`, `kohlberg`, `marx`, `mill`, `nietzsche`, `sartre`, `schopenhauer` (`.png`).                                                                                                                                                                                                     | `ThinkerAvatars` y `GameCategories`. Medallones circulares (`IllustrationMedallion`), carruseles `PensadorRotativo` (carga del Game Master, espera y "TELÉFONOS ABAJO.") y collage de inicio.      |
| `assets/images/personajes/`  | **16 cartas de arquetipo**, una por `personaje_id`: `abogado_diablo`, `amante_liquido`, `arquitecto_coartadas`, `calculadora_humana`, `cinico_barril`, `detective_excusas`, `martillo_sin_piedad`, `nino_estrellitas`, `operador_tranvias`, `pesimista_profesional`, `policia_moral`, `principe_sombras`, `rebelde_absurdo`, `sindicalista_caos`, `tribalista_incondicional`, `vigilante_panoptico` (`.png`). | `DiagnosisCatalog`, en la carta del protagonista del diagnóstico final.                                                                                                                            |
| `assets/images/logo_app.png` | Ícono maestro.                                                                                                                                                                                                                                                                                                                                                                                                | Solo en tiempo de desarrollo, por `flutter_launcher_icons`, para generar los `mipmap-*` de Android y el `AppIcon` de iOS (fondo adaptativo `#BCBDF0`). **No se empaqueta** como asset de interfaz. |

Reglas:

- Agregar un arquetipo exige actualizar a la vez `DiagnosisCatalog`, `LlmGameMasterService.perfilesPersonaje`, el prompt de diagnóstico y `assets/images/personajes/<id>.png`. Una prueba verifica que coincidan.
- Los avatares de jugador no usan imágenes: son vectoriales (`PlayerAvatarIcon`).

---

## 7. Convenciones

- **Idioma:** español en el dominio, los identificadores (`crearSala`, `jugadores`, `modosActivos`), la interfaz, los comentarios y la documentación.
- **Análisis estático:** `flutter_lints` (`flutter.yaml`) sin reglas adicionales. `flutter analyze` debe terminar sin incidencias.
- **Navegación reactiva:** prohibido `Navigator.push` en las pantallas de juego activo (`features/debate/`, `features/senalados/`, `features/shared_round/`). Las fases cambian solo por cambios en `/salas/{pin}/estado`. La navegación imperativa solo se admite en el lobby.
- **Salida segura:** toda pantalla con estado de sala activo usa `PopScope(canPop: false)`, confirma con `exit_confirm_dialog.dart` y limpia Firebase. Durante la partida, un único `PopScope` en `RoomStateRouter` cubre todas las fases.
- **Restricción de color:** solo `AppColors` (lavanda, obsidiana y crema). Sin otros colores, sin degradados y sin sombras difuminadas. La única excepción es `PlayerAvatarColors`, usado únicamente como relleno de `PlayerAvatarIcon`. Hay que reutilizar `BrutalistCard` y `BrutalistButton` en lugar de reestilizar a mano.
- **Diseño responsivo:** cada pantalla se valida desde **360 × 640** sin _overflow_ (incluidas mesas de 11 jugadores), con desplazamiento o `FittedBox` cuando el contenido crece.
- **Recursos con ciclo de vida:** todo `Timer`, `StreamSubscription` y controlador se cancela o libera en `dispose()`.
- **Pruebas:** `flutter test` cubre los flujos completos, Firebase en memoria y el servicio LLM sin red (sin claves, el banco local responde de forma síncrona).
- **Credenciales fuera de Git:** `.gitignore` excluye `env.json` y `android/app/google-services.json`.
- **Flujo de trabajo:** el trabajo se hace en ramas de funcionalidad (`feat/backend-ia`, `feat/lobby-diagnosis`, `feat/gameplay-modes`) y se integra en `main` mediante _pull requests_.

Comandos de verificación:

```bash
flutter analyze
flutter test
flutter test test/partida_grande_test.dart              # un archivo
flutter test --plain-name "AbsurdApp smoke test"        # una prueba por nombre
```

---

## 8. Modos de juego, categorías y diagnóstico

### Modos de juego

Cada partida tiene **5 rondas** y admite **de 3 a 11 jugadores**. El anfitrión elige uno o ambos modos, y el reparto de rondas se planifica al iniciar.

#### Debate Absurdo

El tamaño de los bandos depende de la mesa:

| Jugadores | Formato     | Roles                                          |
| :-------- | :---------- | :--------------------------------------------- |
| 3 a 6     | **1 vs. 1** | 1 Defensor, 1 Detractor y el resto Público     |
| 7 a 11    | **2 vs. 2** | 2 Defensores, 2 Detractores y el resto Público |

- **Rotación:** los bandos rotan en bloques para que todos debatan.
- **Posturas:** cada debatiente recibe una postura secreta y opuesta a la del otro bando, visible solo al mantener pulsada la `HoldToRevealCard`. Los debates se hacen en voz alta.
- **Votación:** el Público vota en secreto por bando.
- **Puntuación:** en 2 vs. 2, **ambos integrantes de la dupla ganadora** suman +1 victoria. En empate no se suma ninguna.

#### Señalados

- El Game Master lanza una pregunta directa al grupo. Debe empezar como `¿Quién…` o `¿A quién…`; el código lo valida con `^¿(a\s+)?qui[eé]n(?!\p{L})` y rechaza las preguntas impersonales.
- Todos participan en una **votación secreta y simultánea** (nadie puede votarse a sí mismo).
- Después hay un **careo** de 13 s antes de revelar el resultado.

### Las 6 categorías temáticas

| Categoría             | Enfoque ético o psicológico                                                                                                                                   | Pensador vinculado                                                  |
| :-------------------- | :------------------------------------------------------------------------------------------------------------------------------------------------------------ | :------------------------------------------------------------------ |
| _Mal Menor_           | Costo humano de decidir en frío: utilidad frente a apego, normas por miedo o por principio y cálculo frío de poder y eficacia ("el fin justifica los medios") | Joshua Greene (enfoque maquiavélico cubierto de forma anónima)      |
| _Doble Moral_         | Incoherencia entre el discurso público y la conducta privada; excepciones cómodas a reglas universales                                                        | Immanuel Kant                                                       |
| _Vínculos Líquidos_   | Fragilidad afectiva y relaciones utilitarias y desechables                                                                                                    | Zygmunt Bauman                                                      |
| _Tribunal Digital_    | Vigilancia mutua, moralismo tribal y juicios viscerales en la vida conectada                                                                                  | Michel Foucault                                                     |
| _Coartadas Perfectas_ | Desconexión moral y autojustificación: eufemismos y "todos lo hacen"                                                                                          | Jean-Paul Sartre                                                    |
| _Caos Cotidiano_      | Absurdo de las convenciones, desprecio de la etiqueta y las apariencias, egoísmo instintivo y evasión de responsabilidad                                      | Albert Camus (enfoque cínico de Diógenes cubierto de forma anónima) |

En las rondas nunca se nombra a un filósofo ni se usan términos académicos: el filtro `_teoria` descarta esas respuestas. La filosofía solo se revela en el diagnóstico final.

### Sistema de diagnóstico final

- **Puntuación:** `puntuacion = victorias + senalamientos`.
- **Protagonista (uno por partida):** el jugador con mayor puntuación. El desempate exacto es `puntuacion` → `debatesJugados` → `coherencia` (`null` cuenta como 0) → azar, para no favorecer al anfitrión. Lo calcula Flutter antes de llamar al LLM.
- **Revelación controlada:** solo la carta del protagonista revela el marco filosófico. Muestra un `personaje_id` elegido por el LLM dentro del **catálogo cerrado de 16 arquetipos** (`DiagnosisCatalog`), con su ilustración de `personajes/`, el diagnóstico y una frase lapidaria.
- **14 pensadores frente a 16 arquetipos:** los 14 pensadores oficiales corresponden a las categorías y a los retratos de ronda. `DiagnosisCatalog` amplía a 16 arquetipos al incluir a **Maquiavelo** (`principe_sombras`) y **Diógenes** (`cinico_barril`), con sus propias ilustraciones de carta. No tienen retrato en `pensadores/` ni aparecen por nombre en ninguna ronda.
- **Jugadores secundarios:** cada uno recibe un comentario satírico breve (máximo 140 caracteres). El LLM puede generar hasta 10 en una mesa de 11.
- **Exportación:** la carta del protagonista se exporta como PNG (`ShareCardService`, `pixelRatio` 3.0) y se comparte con la hoja nativa del sistema.

---

## 9. Flujo de ronda: rutas y ubicación de prompts

### Ubicación en el código

| Elemento                          | Ubicación                                                                                                                                |
| :-------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------- |
| Prompt 1: dilema de ronda         | `LlmGameMasterService.promptRonda` (`lib/services/llm_game_master_service.dart`)                                                         |
| Prompt 2: veredicto de ronda      | `LlmGameMasterService.promptVeredicto`                                                                                                   |
| Prompt 3: diagnóstico final       | `LlmGameMasterService.promptDiagnostico`                                                                                                 |
| Temáticas operativas              | `LlmGameMasterService.tematicas` (claves iguales a `GameCategories`)                                                                     |
| Filtro de teoría académica        | `_teoria` (`_mencionaTeoria` / `_sinTeoria`)                                                                                             |
| Respaldo offline                  | `_BancoLocal`                                                                                                                            |
| Orquestación (máquina de estados) | `PartidaController` (`lib/features/game_router/data/partida_controller.dart`), con `FirebasePartidaController` y `MockPartidaController` |
| Navegación por fase               | `RoomStateRouter` (`lib/features/game_router/room_state_router.dart`)                                                                    |
| Pantallas                         | `lib/features/debate/`, `lib/features/senalados/`, `lib/features/shared_round/` y `lib/features/diagnosis/`                              |

Los prompts de [`docs/03_prompts_game_master.md`](docs/03_prompts_game_master.md) son copias literales del código: se actualizan juntos.

### Flujo de _Debate Absurdo_

1. **Carga del Game Master:** `CargaGameMasterScreen` con `PensadorRotativo`, durante al menos **2.6 s** mientras el host obtiene el dilema (`promptRonda`).
2. **Asignación de roles** (`DebateRoleScreen`):
   - Revela el rol de cada jugador (Defensor, Detractor o Público) y, en 2 vs. 2, el nombre de su compañero.
   - Sortea quién abre el debate con el duelo `SpeakerFocusDuel`.
   - El anfitrión inicia el debate de inmediato, sin cuenta regresiva.
3. **Debate activo** (`DebateTimerScreen`, "TELÉFONOS ABAJO."):
   - `ABRE: <ALIAS>` en lavanda.
   - Carrusel inverso de pensadores (`PensadorRotativo(reverse: true)`).
   - Temporizador calculado localmente a partir de `tiempo_inicio_fase`.
   - `HoldToRevealCard` con la postura secreta y, en 2 vs. 2, la pareja.
4. **Deliberación y votación** (`DebateDecisionScreen`): el Público vota en secreto por un bando y los debatientes esperan viendo el avance de los votos.
5. **Veredicto de ronda** (`RoundResultsScreen`): el host calcula el resultado, suma las victorias a todo el bando ganador y pide el veredicto (`promptVeredicto`). Mientras tanto se precarga el dilema siguiente.

### Flujo de _Señalados_

1. **Carga de ronda:** `CargaGameMasterScreen` mientras el host obtiene la pregunta (`promptRonda`).
2. **Lectura de la pregunta** (`SenaladosVotingScreen`): la pregunta directa al grupo se muestra en la tarjeta del dilema.
3. **Votación secreta simultánea:** todos los participantes eligen a alguien de la cuadrícula de candidatos (todos menos uno mismo).
4. **Careo** (`SenaladosDiscussionScreen`): 13 s de discusión en voz alta sin revelar el resultado, o menos si todos pulsan _Listo para revelar_.
5. **Veredicto de ronda** (`RoundResultsScreen`): el marcador de señalamientos y el veredicto (`promptVeredicto`).
6. **Transición:** a la siguiente ronda o, tras la ronda 5, al **diagnóstico final** (`promptDiagnostico` → `FinalDiagnosisScreen`).
