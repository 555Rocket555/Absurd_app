# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Absurd APP is a Flutter (Dart) party game for people playing in the same room: a 5-round "social lab" where an LLM acts as Game Master. The code, identifiers, UI text and docs are in **Spanish**. Keep new code consistent with that (e.g. `crearSala`, `jugadores`, `modosActivos`).

## Commands

```bash
flutter pub get                          # install dependencies
flutter run                              # run on a connected device/emulator (or `-d linux` for quick UI checks)
flutter analyze                          # lint (flutter_lints; platform dirs excluded in analysis_options.yaml)
flutter test                             # all tests
flutter test test/widget_test.dart       # single file
flutter test --plain-name "AbsurdApp smoke test"   # single test by name
```

## Current state (important)

The repo is a **scaffold built ahead of the implementation**, filled in through mock-first vertical slices. Implemented so far: the lobby (Group 1, `lib/features/lobby/`), Group 2 *Debate Absurdo* (`lib/features/debate/`), Group 3 *Señalados* (`lib/features/senalados/`), Group 4 *Diagnóstico* (`lib/features/diagnosis/`: `final_diagnosis_screen.dart`, `widgets/trading_card_widget.dart`, `data/mock_diagnosis_controller.dart`), `services/share_card_service.dart` (RepaintBoundary → PNG → `share_plus`), `shared_round/round_results_screen.dart`, `game_router/room_state_router.dart` and the shared widgets in `core/widgets/` (incl. `segmented_round_bar.dart`, `hold_to_reveal_card.dart`, `illustration_medallion.dart`, `dilema_card.dart`, `esperando_votos_card.dart`, `sello_seleccionado.dart`, `waiting_host_banner.dart`, `carga_game_master.dart`) and `services/llm_game_master_service.dart` (Groq → OpenRouter → local bank, see below). Still **empty (0 bytes)**: all of `lib/models/` and `lib/services/firebase_room_service.dart`.

- Firebase is **not yet a dependency** in `pubspec.yaml` (added so far: `share_plus` and `path_provider` for the card export, `http` for the LLM client). LLM keys come from `env.json` (git-ignored; template in `env.example.json`) via `--dart-define-from-file=env.json`, already set in `.vscode/launch.json`. Without keys the service answers synchronously from its local bank, which is what the tests rely on. State lives in `ChangeNotifier` mocks whose fields mirror the Firebase schema: `MockLobbyController` (`config`/`jugadores`, created in `main.dart`) and `MockPartidaController` (`lib/features/game_router/data/mock_partida_controller.dart`; `estado`/`rondas`/`victorias`/`senalamientos` for both modes, created by `RoomStateRouter` from the lobby when the host presses *Comenzar Partida*). Mock controllers live in `lib/features/<module>/data/mock_<module>_controller.dart`; screens go directly in `lib/features/<module>/` (no `screens/` subfolder).
- `RoomStateRouter` is currently a `ListenableBuilder` that picks the screen from (`modoRondaActual`, `faseActual`): debate `roles → debate → votacion → resultados`, señalados `votacion → discusion → resultados`, then `diagnostico` (see `docs/02` §3). It holds the single in-game `PopScope`. With both modes active, rounds alternate D, S, D, S, D. `diagnostico` mounts `FinalDiagnosisScreen` with a `MockDiagnosisController.desdePartida(...)` created once by the router; that screen has its own `PopScope`, and the router's handler does nothing in that phase to avoid a double dialog.
- In the mock the local device is always the host; the guest waiting room never receives the game start.
- **Living docs:** whenever screens, flows or data schemas change, update the matching `docs/0*.md` in the same change.

## Target architecture (from `docs/`)

The design docs are the spec. Read them before implementing a new area:
- `docs/01_especificacion_pantallas.md`: the 15 screens, both functionally and visually.
- `docs/02_esquema_firebase_fsm.md`: the Realtime Database JSON tree and the state machine.
- `docs/03_prompts_game_master.md`: LLM prompts and their strict JSON output contracts.
- `docs/04_justificacion_hci.md`: HCI rationale.

Key points:
- **No backend server.** Each room is an isolated Firebase Realtime Database tree at `/salas/{pin}` (4-digit PIN as key), with the nodes `config`, `estado`, `jugadores`, `rondas/{1..5}` and `diagnosticos`.
- **The state machine drives navigation.** `room_state_router.dart` is meant to be a root `StreamBuilder` on `/salas/{pin}/estado` (`fase_actual`, `ronda_actual`, `modo_ronda_actual`, `tiempo_inicio_fase`) that picks which screen to show.
- **Per-round content.** When the host presses *Comenzar*, modes/roles/turns/category of the 5 rounds are planned deterministically (`docs/02` §3.3); the LLM only generates each round's dilemma, on entering round 1 and prefetched for the next round while `resultados` is shown (with the dilemma history to avoid repeats). While waiting, `MockPartidaController.cargandoIa` is true and `RoomStateRouter` shows `CargaGameMasterScreen`.
- **Timers are not written every second.** The host writes only `tiempo_inicio_fase` (Unix ms). Each device computes the time left locally as `tiempo_debate_seg - floor((now - tiempo_inicio_fase)/1000)`.
- **Blind votes.** Each player writes only to `/rondas/{n}/votos/{own_uid}`, which avoids race conditions.
- **LLM (`llm_game_master_service.dart`).** Groq (`openai/gpt-oss-120b`, overridable with `GROQ_MODEL`; one retry with `openai/gpt-oss-20b` on 429/5xx) → OpenRouter (`meta-llama/llama-3.3-70b-instruct:free`, only if its key is set) → static local bank, with `response_format: json_object`, temperature 0.75, 2048 output tokens (gpt-oss reasoning shares that budget) and a 10 s timeout per call. Non-200 responses are logged with their body. In the diagnosis, Flutter fixes the protagonist (`protagonista_id`) and the model only describes it. Methods never throw. There are three calls: `generarRonda`, `generarVeredictoRonda` and `generarDiagnosticoFinal`; the system prompts in code are copied verbatim in `docs/03`, so keep both in sync. The prompts must **not** mention philosophers or academic terms during rounds (responses that do are rejected); philosophy only appears in the protagonist's final diagnosis.
- **Final diagnosis.** Only **one protagonist per game** (highest debates won + señalamientos) gets a trading card, mapped to one of a **closed set of 16 `personaje_id`s**; everyone else gets a short `veredicto_secundario`. The ID set is defined in `lib/core/constants/diagnosis_catalog.dart`. Each ID maps to `assets/images/personajes/<id>.png`. The prompt builds its list from the catalog, `LlmGameMasterService.perfilesPersonaje` must have the same 16 keys (tested), and unknown IDs fall back to `rebelde_absurdo`.
- **Game modes.** `debate_absurdo` assigns the roles defensor/detractor/publico and uses a Hold-to-Reveal privacy overlay. `senalados` assigns the role participante for all players, followed by a blind vote.

## Team conventions (from README)

- **No manual `Navigator.push` in active-game screens** (`features/debate/`, `features/senalados/`, `features/shared_round/`). Phase transitions must happen reactively, from changes to `/salas/{pin}/estado`. Imperative navigation is only acceptable in the lobby, before the game starts.
- **Every screen with active room state must use `PopScope(canPop: false)`.** It intercepts the system back gesture/button, confirms with `exit_confirm_dialog.dart`, and runs the Firebase cleanup. The lobby waiting rooms already follow this pattern.
- **Color restriction.** Use only `AppColors` (`lavender #BCBDF0`, `obsidian #1D1D1F`, `cream #FAF5F0`). No other colors, no gradients and no blurred shadows. The visual style is neobrutalist: thick borders and solid offset shadows. Reuse `BrutalistCard` and `BrutalistButton` rather than restyling by hand; their shadows are a `Stack` + offset `Positioned.fill`, **never `BoxShadow`**.
- **Player avatars** are vector `PlayerAvatarIcon`s (`lib/core/widgets/player_avatar_icon.dart`) colored by `avatarColorIndex` (`/jugadores/{uid}/avatar_color_index`, unique per room). The 8 colors of `PlayerAvatarColors` (`lib/core/constants/player_avatar_colors.dart`) are the only exception to the `AppColors` rule, and only as the avatar's fill.
- **Illustrations** are black-ink PNGs; on `Obsidian` surfaces always mount them in a `Lavender` medallion (`IllustrationMedallion`).
- **Asset folders are strictly separated.** `assets/images/pensadores/` (14 thinker portraits, catalogued in `lib/core/constants/thinker_avatars.dart`) is for categories and every lobby/in-game illustration (no longer player avatars). `assets/images/personajes/` is **only** for the 16 diagnosis cards (`DiagnosisCatalog`, `FinalDiagnosisScreen`, `TradingCardWidget`). A test in `test/debate_flow_test.dart` enforces this.
- Home-screen modal texts ("Acerca de este juego", "Desarrolladores") live in `lib/core/constants/app_info_content.dart`.
- Work happens on feature branches (`feat/backend-ia`, `feat/lobby-diagnosis`, `feat/gameplay-modes`) and is merged into `main` through PRs.
