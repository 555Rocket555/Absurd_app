# 02. Esquema de Datos en Firebase y Máquina de Estados (FSM) — Absurd APP

**Versión:** 2.2  
**Base de Datos:** Firebase Realtime Database (proyecto `absurd-app-c1357`)  
**Sincronización:** escucha reactiva de `/salas/{pin}` con autoridad del anfitrión

---

## 1. Arquitectura de Datos en Tiempo Real

**Absurd APP** prescinde de un servidor backend. Cada sala es un árbol JSON aislado en `/salas/{pin}`, identificado por un PIN numérico de 4 dígitos (`1000`–`9999`). La sala admite **de 3 a 11 jugadores** (`FirebaseRoomService.minJugadores = 3`, `maxJugadores = 11`; los mismos valores que `PartidaController`, lo verifica una prueba). Con 3 a 6 jugadores *Debate Absurdo* se juega **1 vs. 1**; con 7 a 11, **2 vs. 2** (§3.3).

### 1.1. Principios de diseño

- **Acceso directo por PIN:** `/salas/{pin}` usa el PIN como clave. Al unirse, el invitado lee directamente ese nodo, sin búsquedas. Las reglas no permiten leer `/salas` completo.
- **PIN sin colisiones:** el anfitrión reclama el PIN con una transacción sobre `/salas/{pin}` que solo escribe si el nodo no existe; si está ocupado, sortea otro (hasta 25 intentos).
- **Autoridad del anfitrión:** solo el teléfono anfitrión (`playerId == config/host_id`) avanza la FSM, llama al LLM (`LlmGameMasterService`) y publica `estado`, el contenido de `rondas` y `diagnostico_final`. Los invitados nunca llaman a Groq: leen todo de Firebase.
- **Escritura granular:** cada jugador escribe solo sus propias hojas: `jugadores/{playerId}`, `rondas/{n}/votos/{playerId}` y `rondas/{n}/listos/{playerId}`. Así no hay condiciones de carrera cuando todos votan a la vez. El anfitrión publica con actualizaciones multi-ruta que nunca tocan votos ni *Listo* ajenos.
- **Reloj por marca de tiempo:** el anfitrión escribe solo `tiempo_inicio_fase` (ms Unix, con su reloj corregido por `/.info/serverTimeOffset`). Cada teléfono calcula, con su propio reloj corregido:
  $$\text{Segundos Restantes} = \text{duración} - \left\lfloor \frac{\text{ahora} - \text{tiempo\_inicio\_fase}}{1000} \right\rfloor$$
- **Presencia por `onDisconnect`:** al crear la sala, el anfitrión programa `onDisconnect().remove()` sobre `/salas/{pin}`; cada invitado lo programa sobre su `/jugadores/{playerId}`. Salir con confirmación (`PopScope`) hace la misma limpieza de forma explícita.
- **Identidad de sesión:** `playerId` es un identificador aleatorio (`p_` + 20 caracteres) generado al abrir la app (`FirebaseRoomService.playerId`).
- **Contenido por ronda:** al pulsar *Comenzar*, el anfitrión planifica las 5 rondas de forma determinista (modo, roles, turnos y categoría; ver 3.3) y pide al LLM el dilema de la ronda 1. El dilema de cada ronda siguiente se precarga mientras se muestra `resultados_ronda`; el veredicto de Señalados se genera durante los 13 s del careo.

---

## 2. Esquema JSON (`/salas/{pin}`)

```json
{
  "salas": {
    "4827": {
      "config": {
        "nombre_sala": "Noche de Viernes",
        "host_id": "p_Lucia3kQ9...",
        "creada_en": 1795577040000,
        "categorias": ["Mal Menor", "Tribunal Digital"],
        "modos_activos": ["debate_absurdo", "senalados"],
        "tiempo_debate_seg": 120
      },
      "estado": {
        "fase_actual": "ronda_activa",
        "debate_iniciado": true,
        "ronda_actual": 3,
        "modo_ronda_actual": "debate_absurdo",
        "tiempo_inicio_fase": 1795577180000,
        "cargando_ia": null
      },
      "jugadores": {
        "p_Lucia3kQ9...": {
          "alias": "Lucía",
          "es_host": true,
          "avatar_color_index": 0,
          "unido_en": 1795577040000,
          "victorias": 1,
          "senalamientos": 0,
          "puntaje": 1
        },
        "p_Mateo8xZ2...": {
          "alias": "Mateo",
          "es_host": false,
          "avatar_color_index": 1,
          "unido_en": 1795577061000,
          "victorias": 0,
          "senalamientos": 1,
          "puntaje": 1
        },
        "p_Sofi5mW1...": {
          "alias": "Sofi",
          "es_host": false,
          "avatar_color_index": 2,
          "unido_en": 1795577072000,
          "victorias": 0,
          "senalamientos": 0,
          "puntaje": 0
        }
      },
      "rondas": {
        "1": {
          "modo": "debate_absurdo",
          "categoria": "Mal Menor",
          "dilema": "Delatas a tu compañero que roba material de la oficina para que no despidan a todo el equipo.",
          "postura_a": "Era él o todos: entregar a uno para salvar diez sueldos es simple aritmética.",
          "postura_b": "Vendiste a un compañero para salvarte tú. Eso no es sacrificio, es traición con excusa.",
          "primer_orador_id": "p_Lucia3kQ9...",
          "primer_comentador_id": null,
          "defensor_ids": ["p_Lucia3kQ9..."],
          "detractor_ids": ["p_Sofi5mW1..."],
          "defensor_id": "p_Lucia3kQ9...",
          "detractor_id": "p_Sofi5mW1...",
          "roles": {
            "p_Lucia3kQ9...": "defensor",
            "p_Sofi5mW1...": "detractor",
            "p_Mateo8xZ2...": "publico"
          },
          "dilema_listo": true,
          "meta_llm": { "operacion": "generarRonda", "fuente": "groq", "modelo": "openai/gpt-oss-120b", "latencia_ms": 680, "exito_remoto": true },
          "votos": { "p_Mateo8xZ2...": "p_Lucia3kQ9..." },
          "resultado": {
            "ganador_id": "p_Lucia3kQ9...",
            "conteo": { "p_Lucia3kQ9...": 1, "p_Sofi5mW1...": 0 },
            "veredicto_ia": "Lucía convenció a la mesa de algo indefendible.",
            "meta_llm": { "operacion": "generarVeredictoRonda", "fuente": "bancoLocal", "modelo": "", "latencia_ms": 10412, "exito_remoto": false }
          }
        },
        "2": {
          "modo": "senalados",
          "categoria": "Tribunal Digital",
          "dilema": "¿Quién de esta mesa ya tiene guardadas capturas de este grupo \"por si acaso\"?",
          "primer_comentador_id": "p_Sofi5mW1...",
          "roles": {
            "p_Lucia3kQ9...": "participante",
            "p_Mateo8xZ2...": "participante",
            "p_Sofi5mW1...": "participante"
          },
          "dilema_listo": true,
          "votos": {
            "p_Lucia3kQ9...": "p_Mateo8xZ2...",
            "p_Mateo8xZ2...": "p_Sofi5mW1...",
            "p_Sofi5mW1...": "p_Mateo8xZ2..."
          },
          "listos": { "p_Lucia3kQ9...": true, "p_Sofi5mW1...": true },
          "resultado": {
            "ganador_id": "p_Mateo8xZ2...",
            "conteo": { "p_Lucia3kQ9...": 0, "p_Mateo8xZ2...": 2, "p_Sofi5mW1...": 1 },
            "veredicto_ia": "Con 2 votos, la mesa ya tenía la respuesta antes de leer la pregunta: Mateo."
          }
        }
      },
      "diagnostico_final": {
        "protagonista_id": "p_Lucia3kQ9...",
        "rondas_jugadas": 5,
        "protagonista": {
          "player_id": "p_Lucia3kQ9...",
          "alias": "Lucía",
          "personaje_id": "abogado_diablo",
          "numero_carta": "042",
          "rareza": "ÉPICO",
          "analisis": "Sartre diría que estás condenado a ser libre y usaste esa libertad para defender lo indefendible.",
          "frase": "\"Si es indefendible, es mío.\"",
          "metricas": { "debates_ganados": 2, "debates_jugados": 2, "senalamientos": 1, "coherencia": 50 }
        },
        "secundarios": [
          { "player_id": "p_Mateo8xZ2...", "alias": "Mateo", "avatar_color_index": 1, "comentario": "Mateo jugó con el perfil de un mueble elegante." },
          { "player_id": "p_Sofi5mW1...", "alias": "Sofi", "avatar_color_index": 2, "comentario": "Sofi ganó 1 debate sin que nadie lo notara." }
        ],
        "meta_llm": { "operacion": "generarDiagnosticoFinal", "fuente": "groq", "modelo": "openai/gpt-oss-20b", "latencia_ms": 2310, "exito_remoto": true }
      }
    }
  }
}
```

| Nodo | Quién escribe | Cuándo |
| :--- | :------------ | :----- |
| `config` | Anfitrión | Al crear la sala (transacción) |
| `estado` | Anfitrión | En cada transición de la FSM |
| `jugadores/{playerId}` | Cada jugador, el suyo | Al crear o unirse; se elimina al salir o desconectarse |
| `jugadores/{playerId}/victorias`, `senalamientos`, `puntaje` | Anfitrión | Al resolver cada ronda (`puntaje = victorias + senalamientos`) |
| `rondas/{n}` (salvo `votos` y `listos`) | Anfitrión | Plan al iniciar; dilema, `resultado` y veredicto al llegar |
| `rondas/{n}/defensor_ids`, `detractor_ids` (solo debate) | Anfitrión | Plan al iniciar: integrantes de cada bando (1 en 1 vs. 1, 2 en 2 vs. 2), en orden de plan. `defensor_id` / `detractor_id` repiten el primero de cada lista por compatibilidad; en Señalados valen `null`. Si una ronda llega sin listas, se derivan de `roles`. |
| `rondas/{n}/meta_llm`, `rondas/{n}/resultado/meta_llm`, `diagnostico_final/meta_llm` | Anfitrión | Junto al dilema, el veredicto y el diagnóstico: auditoría del Game Master (`MetaLlm`: `operacion`, `fuente`, `modelo`, `latencia_ms`, `exito_remoto`; ver `docs/03` §5.2) |
| `rondas/{n}/votos/{playerId}` | Cada jugador, el suyo | Una sola vez, en `votacion` |
| `rondas/{n}/listos/{playerId}` | Cada jugador, el suyo | Una sola vez, en `careo` |
| `diagnostico_final` | Anfitrión | Antes de pasar a `diagnostico_final` |

Firebase devuelve como lista los nodos con claves numéricas consecutivas (`rondas/1..5`, `secundarios`); `FirebaseRoomService.hijos()` los normaliza a mapa.

---

## 3. Máquina de Estados Finitos (FSM) de la Partida

`/salas/{pin}/estado` es la **única fuente de verdad de la navegación**. `RoomStateRouter` (`lib/features/game_router/room_state_router.dart`) escucha `PartidaController.cambios` con un `StreamBuilder`: en Firebase, el controlador emite tras aplicar cada instantánea de `/salas/{pin}`, así que todos los dispositivos cambian de pantalla a la vez. Ninguna pantalla de juego ejecuta `Navigator.push`. **Solo el anfitrión escribe en `/estado`.**

### 3.1. Valores de `fase_actual`

La pantalla depende del par **(`modo_ronda_actual`, `fase_actual`)**. La primera fase de una ronda es `ronda_activa` en `debate_absurdo` y `votacion` en `senalados`. `ronda_activa` agrupa los dos momentos del debate y los distingue `debate_iniciado` (`false`: revelado de roles; `true`: reloj del debate).

| `fase_actual` (Firebase) | `debate_iniciado` | Fase del motor (`FaseJuego`) | Pantalla |
| :----------------------- | :---------------- | :--------------------------- | :------- |
| `lobby` | `false` | `lobby` | `HostWaitingRoomScreen` / `PlayerWaitingRoomScreen` |
| `ronda_activa` | `false` | `roles` | `DebateRoleScreen` |
| `ronda_activa` | `true` | `debate` | `DebateTimerScreen` |
| `votacion` | `false` | `votacion` | `DebateDecisionScreen` / `SenaladosVotingScreen` |
| `careo` | `false` | `discusion` (`'careo'`) | `SenaladosDiscussionScreen` |
| `resultados_ronda` | `false` | `resultados` (`'resultados_ronda'`) | `RoundResultsScreen` |
| `diagnostico_final` | `false` | `diagnostico` (`'diagnostico_final'`) | `FinalDiagnosisScreen` |

Si `estado/cargando_ia` tiene texto (el anfitrión espera al LLM: *"EL GAME MASTER PREPARA LA RONDA N..."*, *"EL JURADO DELIBERA..."*, *"EL GAME MASTER REDACTA LOS EXPEDIENTES..."*), todos los dispositivos muestran `CargaGameMasterScreen` en lugar de la fase.

#### Modo `debate_absurdo`

| Fase | Quién la abandona | Transición |
| :--- | :---------------- | :--------- |
| `lobby` | Anfitrión: *Comenzar Partida* (con 3 a 11 jugadores en sala) | Plan de 5 rondas a `/rondas` + dilema de la ronda 1 → `ronda_activa`, `ronda_actual = 1` |
| `ronda_activa` (roles) | Anfitrión: *Iniciar debate* (sin cuenta regresiva: solo al pulsarlo) | → `debate_iniciado = true`, `tiempo_inicio_fase = ahora` |
| `ronda_activa` (debate) | Anfitrión: al agotarse `tiempo_debate_seg` (+1.5 s de gracia) o *Cerrar debate y votar* | → `votacion` |
| `votacion` | Automática: el anfitrión detecta que votó todo el público presente | Calcula `resultado`, suma `victorias`, pide el veredicto → `resultados_ronda` |
| `resultados_ronda` | Anfitrión: *Siguiente ronda* / *Ver diagnóstico final* / *Terminar partida* (rondas 3 y 4) | Ronda < 5 → primera fase de la ronda siguiente; ronda 5 o terminar → genera y publica el diagnóstico → `diagnostico_final` |
| `diagnostico_final` | Cualquier jugador sale al inicio (con confirmación) | El anfitrión elimina la sala; un invitado elimina su nodo |

#### Modo `senalados`

| Fase | Quién la abandona | Transición |
| :--- | :---------------- | :--------- |
| `votacion` | Automática: votaron todos los jugadores presentes | Calcula `resultado`, suma `senalamientos`, pide el veredicto en segundo plano → `careo`, `tiempo_inicio_fase = ahora` |
| `careo` | Automática: todos los presentes pulsaron *Listo para revelar* **o** se agotaron los **13 s** (+0.5 s de gracia) | → `resultados_ronda` (si el veredicto aún no llegó, primero `cargando_ia`) |
| `resultados_ronda` | Igual que en debate | Igual que en debate |

```text
                ┌─ debate_absurdo: ronda_activa(roles) ─Iniciar─▶ ronda_activa(debate) ─00:00/Cerrar─▶ votacion ─público votó─┐
lobby ─Comenzar─┤                                                                                                            ├─▶ resultados_ronda
                └─ senalados:      votacion ─todos votaron─▶ careo ─13 s / todos Listo──────────────────────────────────────┘        │
                        ▲                                                                                                             │
                        └──────────────────── Siguiente ronda (ronda_actual < 5): primera fase según su modo ─────────────────────────┘
                                                                                                                                      │
                                                  Ver diagnóstico (ronda 5) / Terminar partida (rondas 3 y 4) ──────▶ diagnostico_final
```

Si un jugador sale a mitad de partida, el anfitrión deja de esperarlo: las votaciones y el consenso se cierran con los jugadores presentes. Si el que sale es el anfitrión (o pierde la conexión), `onDisconnect` elimina la sala y los invitados ven el aviso *"La sala se cerró"* y vuelven a `HomeScreen`.

### 3.2. Resolución de una ronda de `debate_absurdo`

- **El voto es por bando:** cada miembro del público escribe `/votos/{uid_propio}` con el uid del **representante** del bando elegido (`defensor_id` o `detractor_id`, el primero de cada lista). En 2 vs. 2, votar por el segundo integrante se guarda igualmente como voto al representante.
- `resultado.conteo` = votos recibidos por cada bando, con clave `defensor_id` / `detractor_id`.
- `resultado.ganador_id` = el representante del bando con mayor conteo; **`null` en empate** (no se suma ninguna victoria).
- **Puntuación por dupla:** `victorias += 1` para **todos** los integrantes del bando ganador (1 en 1 vs. 1, 2 en 2 vs. 2), y todos los integrantes de ambos bandos suman un debate jugado en el diagnóstico.
- `resultado.veredicto_ia` = respuesta del Prompt 2 (`docs/03`).

### 3.2.b. Resolución de una ronda de `senalados`

- **Voto ciego sin autovoto:** cada jugador escribe `/votos/{uid_propio} = uid_señalado`, con `uid_señalado ≠ uid_propio`. Vota toda la mesa, anfitrión incluido.
- `resultado.conteo` = votos recibidos por **cada** jugador (0 incluidos).
- Más señalados = jugadores con el conteo máximo. `resultado.ganador_id` = el más señalado si es único; **`null` en empate**.
- `jugadores/{uid}/senalamientos += 1` para **cada** más señalado (en un empate suman todos). Es decir, `senalamientos` cuenta las rondas en que el jugador fue el más señalado, no los votos totales recibidos.
- `resultado.veredicto_ia` = Prompt 2 con `modo: "senalados"`. Se calcula al cerrar la votación, antes del careo, para que ya esté listo en `resultados_ronda`.
- **Careo sin spoiler (`careo`):** el `resultado` ya existe pero la UI no lo muestra. El reloj dura `13 s` (constante de cliente, no `tiempo_debate_seg`): `13 − ⌊(ahora − tiempo_inicio_fase)/1000⌋`. Cada jugador escribe solo `/rondas/{n}/listos/{uid_propio} = true` al pulsar *Listo para revelar* (mismo aislamiento que los votos). El anfitrión pasa a `resultados_ronda` cuando `listos` tiene a toda la mesa o cuando el reloj llega a 0.

### 3.3. Plan de modos y rotación de roles (fallback local)

Modo, roles y turnos de las 5 rondas no los decide el LLM: se generan de forma determinista con `n` jugadores en orden de entrada. El LLM solo aporta el contenido (dilema y posturas). La categoría de la ronda `r` es `categorias[(r − 1) mod len]`; el banco local puede sustituirla por otra si ya agotó los dilemas de esa categoría.

**Plan de modos:** con un solo modo activo, las 5 rondas usan ese modo. Con ambos activos se alterna empezando por debate: `D, S, D, S, D` (3 de debate + 2 de Señalados, como pide el Prompt 1).

**Debate** (`k` = índice de la ronda de debate, 1..5; no el número de ronda). El tamaño de los bandos lo fija `PartidaController.debatientesPorBando(n)`:

- **1 vs. 1 (3 a 6 jugadores):**
  - `defensor_ids(k) = [jugadores[(k − 1) mod n]]`
  - `detractor_ids(k) = [jugadores[(k − 2 + n) mod n]]` (el defensor del debate anterior)
  - Así el anfitrión vive los tres roles en sus tres primeros debates.
- **2 vs. 2 (7 a 11 jugadores, `minJugadoresDosVsDos = 7`):** bloques consecutivos de 4 jugadores que avanzan 4 lugares por ronda. Con `b = 4(k − 1)`:
  - `defensor_ids(k) = [jugadores[b mod n], jugadores[(b + 1) mod n]]`
  - `detractor_ids(k) = [jugadores[(b + 2) mod n], jugadores[(b + 3) mod n]]`
  - Con 3 rondas de debate (modo mixto) hay 12 cupos, así que con hasta 11 jugadores todos debaten al menos una vez.
- El resto de la mesa es `publico` y vota.
- `primer_orador_id` = primer defensor si `k` es impar y primer detractor si es par.

**Señalados** (`s` = índice de la ronda de Señalados):
- Todos los roles son `participante`. `postura_a`, `postura_b` y `primer_orador_id` valen `null`.
- `primer_comentador_id(s) = jugadores[(n − s mod n) mod n]`: recorre la mesa desde el último en entrar hacia atrás y no se repite mientras queden jugadores.

### 3.4. Implementación

| Pieza | Archivo | Rol |
| :---- | :------ | :-- |
| `PartidaController` | `lib/features/game_router/data/partida_controller.dart` | Motor común: FSM, plan de rondas, resolución de votos, Game Master. |
| `MockPartidaController` | `lib/features/game_router/data/mock_partida_controller.dart` | Un solo dispositivo con bots (pruebas y modo sin conexión). |
| `FirebasePartidaController` | `lib/features/game_router/data/firebase_partida_controller.dart` | Anfitrión: ejecuta el motor y publica cada cambio. Invitado: refleja la sala y escribe su voto / *Listo*. |
| `LobbyController` / `MockLobbyController` / `FirebaseLobbyController` | `lib/features/lobby/data/` | Crear o unirse a la sala, lista de jugadores, inicio de partida y cierre de sala. |
| `FirebaseRoomService` | `lib/services/firebase_room_service.dart` | Rutas de `/salas/{pin}`, validaciones de unión, `onDisconnect`, votos y publicación. |
| `BackendSala` | `lib/services/firebase_room_service.dart` | Interfaz mínima sobre la base de datos: `BackendFirebase` en producción y una implementación en memoria en `test/support/`. |

- `main.dart` inicializa Firebase (`DefaultFirebaseOptions.currentPlatform`) y usa `FirebaseLobbyController`. Si la plataforma no tiene configuración (p. ej. `flutter run -d linux`) o la inicialización falla, usa `MockLobbyController` (modo simulación).
- `FirebaseRoomService` acepta `FirebaseDatabase? database` o `BackendSala? backend`: las pruebas usan un árbol en memoria y no necesitan conexión. `test/firebase_multijugador_test.dart` juega una partida completa con 3 dispositivos y verifica que cada invitado solo escriba sus hojas y nunca llame al LLM; también llena una sala hasta 11 (rechaza al jugador 12) y juega una ronda 2 vs. 2 con 7 dispositivos.
- **Publicación del anfitrión:** en cada cambio (agrupado por microtarea) escribe, en este orden: sus propias hojas de voto / *Listo* (una vez por ronda), `estado` + contenido de `rondas` (multi-ruta) y el marcador de los presentes (multi-ruta aparte, para que un jugador que acaba de salir no bloquee la actualización del estado).
- **Controles de simulación** (*Simular entrada de jugador*, *Simular listos restantes*): solo visibles cuando `esSimulacion` es `true` (modo local).
- **Modo local:** `MockPartidaController` replica la FSM en memoria; los votos del resto los simulan bots con un retardo aleatorio de 0.9 a 3.1 s. En debate vota como público todo jugador que no esté en `defensor_ids` ni en `detractor_ids`, y su voto es por bando. *Simular entrada de jugador* llena la sala hasta 11.
- **Game Master:** el dilema se pide al entrar en la ronda 1 y se precarga para la siguiente al mostrar `resultados_ronda`; el veredicto de debate se espera antes de `resultados_ronda`, y el de Señalados se genera durante el careo. Mientras se espera, `cargandoIa` es `true` (en Firebase, `estado/cargando_ia`). `terminarPartida()` invalida las respuestas en vuelo.

Diagnóstico final (`MockDiagnosisController`, `lib/features/diagnosis/data/mock_diagnosis_controller.dart`). En el modo local lo calcula el router con `desdePartida(partida)`; en Firebase lo calcula **solo el anfitrión** antes de pasar a `diagnostico_final`, lo publica con `aMapa()` en `/diagnostico_final` y todos los dispositivos lo leen con `MockDiagnosisController.publicado(...)`. Lanza el Prompt 3 con `LlmGameMasterService.generarDiagnosticoFinal` (la pantalla de carga dura como mínimo 1.2 s):
- Solo cuenta las rondas con `resultado` (si el anfitrión terminó en la ronda 3, el diagnóstico usa 3 rondas).
- Por jugador arma el `resumen_jugadores` del Prompt 3: `victorias`, `senalamientos`, debates jugados como Defensor/Detractor y sus votos emitidos.
- **1 solo protagonista por partida:** el jugador con mayor `puntuacion` (`victorias + senalamientos`). Desempate: `puntuacion` → más `debatesJugados` → mayor `coherencia` (`null` cuenta como 0) → azar, para no favorecer al anfitrión. Lo decide Flutter en `LlmGameMasterService` antes de llamar al LLM; `MockDiagnosisController` aplica la misma regla solo si el servicio devolviera un `protagonista_id` ajeno a la sala. El protagonista recibe la carta con `personaje_id`, que elige el LLM dentro del catálogo cerrado; en el banco local se sortea entre los 3 arquetipos que mejor encajan con su perfil (invicto → `martillo_sin_piedad`; ganó y fue señalado → `cinico_barril`; señalado en ≥ 2 rondas → `arquitecto_coartadas`; debatió sin ganar → `rebelde_absurdo`; vota siempre con la mesa → `tribalista_incondicional`; etc.). Así no se gasta el catálogo de 16 en una sola partida. Los 16 arquetipos incluyen a Maquiavelo y Diógenes además de los 14 pensadores oficiales de las rondas (`docs/03` §1.3).
- **El resto** recibe solo un `veredicto_secundario` (1–2 líneas satíricas, sin personaje), mostrado como `SIN ARQUETIPO • PERFIL BAJO`.
- `rareza` (solo protagonista) sigue la regla del Prompt 3 (`LEGENDARIO` si invicto en ≥ 2 debates o señalado en todas las rondas de Señalados).
- El **índice de coherencia moral** no lo genera el LLM: Flutter lo calcula como el % de votos del jugador que coincidieron con el más votado de cada ronda.


---

## 4. Reglas de Seguridad (`database.rules.json`)

Las reglas están en `database.rules.json` y `firebase.json` las referencia. Se despliegan con `firebase deploy --only database`.

| Ruta | Regla |
| :--- | :---- |
| `/` y `/salas` | Sin lectura ni escritura: no se pueden listar salas. |
| `/salas/{pin}` | `pin` debe cumplir `^[1-9][0-9]{3}$`. Lectura permitida conociendo el PIN. Escritura del nodo completo solo para **crearlo** (no existía, `estado/fase_actual == "lobby"`, `config/host_id` presente y registrado en `jugadores`) o **eliminarlo**. Cualquier otro hijo distinto de `config`, `estado`, `jugadores`, `rondas` y `diagnostico_final` se rechaza. |
| `config` | Estructura validada: nombre de 1 a 40 caracteres, `tiempo_debate_seg` entre 15 y 900, modos válidos. Solo se escribe al crear la sala. |
| `estado` | Escribible si la sala existe. `fase_actual` ∈ {`lobby`, `ronda_activa`, `votacion`, `careo`, `resultados_ronda`, `diagnostico_final`}; `ronda_actual` entre 0 y 5. |
| `jugadores/{playerId}` | Alta solo si `estado/fase_actual == "lobby"`. El tope de 11 jugadores **no** se comprueba aquí (el lenguaje de reglas de Realtime Database no puede contar hijos): lo aplica `FirebaseRoomService.unirseASala` (ver más abajo). Actualizar o eliminar un nodo existente está permitido (marcador del anfitrión, salida, `onDisconnect`). Alias de 1 a 20 caracteres y `avatar_color_index` entre 0 y 7 (la paleta tiene 8 colores: del noveno jugador en adelante se reutilizan de forma cíclica). |
| `rondas/{n}/votos/{playerId}` | `n` de 1 a 5. Solo si `fase_actual == "votacion"`, el votante está en `jugadores`, **no existía un voto previo** (no se puede cambiar), el elegido está en la sala y no es el propio votante. |
| `rondas/{n}/listos/{playerId}` | Solo `true`, una vez, con `fase_actual == "careo"` y el jugador en la sala. |
| `rondas/{n}/*` (resto, incluidos `defensor_ids` y `detractor_ids`) y `diagnostico_final` | Escribibles mientras la sala existe. |

**Tope de 11 jugadores:** como las reglas no pueden contar los hijos de `jugadores`, el cupo lo aplica el cliente en `FirebaseRoomService.unirseASala`: rechaza la unión si ya hay 11 jugadores (*"La sala está llena: ya hay 11 jugadores."*) y, tras escribir su nodo, vuelve a leer `jugadores`. Si dos invitados entraron a la vez y el propio quedó en una posición mayor que 11 (ordenando por `unido_en`), elimina su nodo y muestra *"La sala se llenó justo antes de entrar."*.

**Límite actual:** sin Firebase Authentication, las reglas validan la forma de los datos, las fases y el cupo, pero no pueden comprobar **quién** escribe: cualquiera que conozca el PIN podría escribir con el `playerId` de otro o eliminar la sala. Para cerrarlo, el siguiente paso es usar Firebase Anonymous Auth (`playerId = auth.uid`) y exigir `$playerId === auth.uid` en las hojas propias y `auth.uid === config/host_id` en `estado`, `rondas` y `diagnostico_final`.
