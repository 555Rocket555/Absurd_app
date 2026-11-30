# 02. Esquema de Datos en Firebase y Máquina de Estados (FSM) — Absurd APP

**Versión:** 1.1  
**Base de Datos:** Firebase Realtime Database (NoSQL JSON Tree)  
**Sincronización:** `StreamBuilder` reactivo por sala (`/salas/{pin}`)

---

## 1. Arquitectura de Datos en Tiempo Real

**Absurd APP** prescinde de un servidor backend tradicional. La coordinación entre dispositivos Android/iOS se resuelve mediante **Firebase Realtime Database**, utilizando una arquitectura orientada a eventos donde cada sala opera como un árbol JSON aislado identificado por un PIN numérico de 4 dígitos.

### 1.1. Principios de Diseño NoSQL Aplicados

- **Acceso directo en tiempo $O(1)$:** El nodo raíz `/salas` utiliza el PIN de 4 dígitos como llave primaria. Al unirse un invitado, la app consulta directamente `/salas/{pin}` sin ejecutar búsquedas ni filtros costosos.
- **Plan de sesión + dilema por ronda:** Cuando el anfitrión presiona _Comenzar_, la app planifica las 5 rondas de forma determinista (modo, roles, turnos y categoría; ver 3.3) y pide al LLM solo el dilema de la ronda 1 (Prompt 1, `docs/03`). El dilema de cada ronda siguiente se precarga en segundo plano mientras se muestra `resultados`, enviando el historial de dilemas ya jugados para no repetir temas; así el salto de ronda normalmente no espera a la API. Si la respuesta aún no llegó, todos ven una pantalla de carga breve.
- **Sincronización de reloj por Marca de Tiempo (Timestamp):** Para evitar saturar Firebase escribiendo cada segundo, el anfitrión registra únicamente la hora exacta de inicio (`tiempo_inicio_fase` en milisegundos Unix). Cada teléfono calcula su cuenta regresiva localmente:
  $$\text{Segundos Restantes} = \text{tiempo\_debate\_seg} - \left\lfloor \frac{\text{Timestamp Actual} - \text{tiempo\_inicio\_fase}}{1000} \right\rfloor$$
- **Avatares desacoplados del diagnóstico:** `jugadores/{uid}/avatar_color_index` guarda el índice (0..7) del color de `PlayerAvatarColors` que dibuja `PlayerAvatarIcon` (vectorial, sin imagen). Al entrar, cada jugador recibe el primer índice libre, así que es único por sala. No tiene relación con `diagnosticos/{uid}/personaje_id`, que es el único que apunta a `assets/images/personajes/`.
- **Aislamiento de escritura en votación ciega:** Cada jugador escribe su voto exclusivamente dentro de `/rondas/{ronda}/votos/{su_propio_uid}`, evitando condiciones de carrera (_race conditions_) cuando todos confirman al mismo instante.

---

## 2. Esquema JSON Completo (`/salas/{pin}`)

```json
{
  "salas": {
    "4827": {
      "config": {
        "nombre_sala": "Noche de Viernes",
        "host_id": "uid_lucia_01",
        "creada_en": 1795577040000,
        "categorias": ["Mal Menor", "Tribunal Digital"],
        "modos_activos": ["debate_absurdo", "senalados"],
        "tiempo_debate_seg": 120
      },
      "estado": {
        "fase_actual": "debate",
        "ronda_actual": 2,
        "modo_ronda_actual": "debate_absurdo",
        "tiempo_inicio_fase": 1795577180000
      },
      "jugadores": {
        "uid_lucia_01": {
          "alias": "Lucía",
          "es_host": true,
          "avatar_color_index": 0,
          "conectado": true,
          "listo_ronda": true,
          "victorias": 1,
          "senalamientos": 0
        },
        "uid_mateo_02": {
          "alias": "Mateo",
          "es_host": false,
          "avatar_color_index": 1,
          "conectado": true,
          "listo_ronda": true,
          "victorias": 0,
          "senalamientos": 1
        },
        "uid_sofi_03": {
          "alias": "Sofi",
          "es_host": false,
          "avatar_color_index": 2,
          "conectado": true,
          "listo_ronda": true,
          "victorias": 0,
          "senalamientos": 0
        }
      },
      "rondas": {
        "1": {
          "modo": "senalados",
          "categoria": "Tribunal Digital",
          "dilema": "¿Quién de este grupo vendería los datos privados de sus amigos por un descuento del 15% en una app de comida?",
          "postura_a": null,
          "postura_b": null,
          "primer_orador_id": null,
          "primer_comentador_id": "uid_sofi_03",
          "roles": {
            "uid_lucia_01": "participante",
            "uid_mateo_02": "participante",
            "uid_sofi_03": "participante"
          },
          "votos": {
            "uid_lucia_01": "uid_mateo_02",
            "uid_mateo_02": "uid_sofi_03",
            "uid_sofi_03": "uid_mateo_02"
          },
          "listos": {
            "uid_lucia_01": true,
            "uid_sofi_03": true
          },
          "resultado": {
            "ganador_id": "uid_mateo_02",
            "conteo": {
              "uid_lucia_01": 0,
              "uid_mateo_02": 2,
              "uid_sofi_03": 1
            },
            "veredicto_ia": "Mateo fue entregado al algoritmo sin piedad. Su historial de aceptar términos y condiciones sin leer lo condenó."
          }
        },
        "2": {
          "modo": "debate_absurdo",
          "categoria": "Coartadas Perfectas",
          "dilema": "Mentirle a tu mejor amigo sobre su terrible corte de cabello antes de una cita importante.",
          "postura_a": "La mentira piadosa es un deber moral: destruir su autoestima cinco minutos antes de su cita es crueldad innecesaria.",
          "postura_b": "La verdad radical es obligatoria: dejar que salga en ridículo te convierte en cómplice de su humillación pública.",
          "primer_orador_id": "uid_lucia_01",
          "primer_comentador_id": null,
          "roles": {
            "uid_lucia_01": "defensor",
            "uid_mateo_02": "detractor",
            "uid_sofi_03": "publico"
          },
          "votos": {},
          "resultado": null
        }
      },
      "diagnosticos": {
        "protagonista_id": "uid_lucia_01",
        "uid_lucia_01": {
          "numero_carta": "042",
          "rareza": "RARO",
          "personaje_id": "abogado_diablo",
          "titulo": "EL ABOGADO DEL DIABLO",
          "filosofo": "SARTRE",
          "analisis": "Sartre diría que estás condenado a ser libre y usaste esa libertad para defender lo indefendible. Kant ya presentó una queja formal contra tu flexibilidad moral.",
          "frase": "Si es indefendible, es mío."
        },
        "uid_mateo_02": {
          "veredicto_secundario": "Mateo jugó con el perfil de un mueble elegante: presente, correcto e invisible. La próxima, ensúciate."
        },
        "uid_sofi_03": {
          "veredicto_secundario": "Sofi ganó 1 debate sin que nadie lo notara. Lo eficiente no vende cartas."
        }
      }
    }
  }
}
```

---

## 3. Máquina de Estados Finitos (FSM) de la Partida

El nodo `/salas/{pin}/estado` es la **única fuente de verdad de la navegación**. `RoomStateRouter` (`lib/features/game_router/room_state_router.dart`) escucha este nodo y monta la pantalla que corresponde a `fase_actual`; ninguna pantalla de juego ejecuta `Navigator.push`. **Solo el dispositivo anfitrión escribe en `/estado`**; los invitados únicamente escriben su voto.

### 3.1. Valores de `fase_actual`

La pantalla depende del par **(`modo_ronda_actual`, `fase_actual`)**. Cada modo tiene su propia secuencia de fases y ambos comparten `resultados` y `diagnostico`. La primera fase de una ronda depende de su modo: `roles` en `debate_absurdo` y `votacion` en `senalados`.

#### Modo `debate_absurdo`

| `fase_actual` | Pantalla montada | Quién la abandona | Transición |
| :------------ | :--------------- | :---------------- | :--------- |
| `lobby` | `HostWaitingRoomScreen` / `PlayerWaitingRoomScreen` | Anfitrión: *Comenzar Partida* | Plan de 5 rondas a `/rondas` + dilema de la ronda 1 (Prompt 1) → primera fase de la ronda 1, `ronda_actual = 1` |
| `roles` | `DebateRoleScreen` | Anfitrión: *Iniciar debate* | → `debate` y escribe `tiempo_inicio_fase = now` |
| `debate` | `DebateTimerScreen` | Anfitrión: al agotarse `tiempo_debate_seg` (+1.5 s de gracia) o *Cerrar debate y votar* | → `votacion` |
| `votacion` | `DebateDecisionScreen` | Automática: cuando `count(votos) == count(roles == "publico")` | Calcula `resultado`, suma `victorias` del ganador, pide el veredicto (Prompt 2) → `resultados` |
| `resultados` | `RoundResultsScreen` | Anfitrión: *Siguiente ronda* / *Ver diagnóstico final* / *Terminar partida* (rondas 3 y 4) | Ronda < 5 → primera fase de la ronda `ronda_actual + 1`; ronda 5 o terminar → `diagnostico` |
| `diagnostico` | `FinalDiagnosisScreen` | Cualquier jugador sale al inicio (con confirmación) | Limpieza de la sala |

#### Modo `senalados`

| `fase_actual` | Pantalla montada | Quién la abandona | Transición |
| :------------ | :--------------- | :---------------- | :--------- |
| `votacion` | `SenaladosVotingScreen` | Automática: cuando `count(votos) == count(jugadores)` | Calcula `resultado`, suma `senalamientos`, pide el veredicto (Prompt 2) → `discusion` y escribe `tiempo_inicio_fase = now` |
| `discusion` | `SenaladosDiscussionScreen` (careo sin spoiler) | Automática: cuando `count(listos) == count(jugadores)` (consenso *Listo para revelar*) **o** al agotarse el careo de **13 s** (+0.5 s de gracia) | → `resultados` (recién ahí se muestra al más señalado) |
| `resultados` | `RoundResultsScreen` | Igual que en debate | Igual que en debate |

Cada escritura de fase también actualiza `tiempo_inicio_fase` (Unix ms), de modo que cualquier pantalla puede derivar su tiempo transcurrido sin escrituras periódicas.

```text
                ┌─ debate_absurdo: roles ──Iniciar──▶ debate ──00:00/Cerrar──▶ votacion ──público votó──┐
lobby ─Comenzar─┤                                                                                      ├─▶ resultados
                └─ senalados:      votacion ──todos votaron──▶ discusion ──13 s / todos Listo─────────┘       │
                        ▲                                                                                      │
                        └──────────── Siguiente ronda (ronda_actual < 5): primera fase según su modo ──────────┘
                                                                                                               │
                                             Ver diagnóstico (ronda 5) / Terminar partida (rondas 3 y 4) ──────▶ diagnostico
```

### 3.2. Resolución de una ronda de `debate_absurdo`

- `resultado.conteo` = votos recibidos por `defensor` y `detractor`.
- `resultado.ganador_id` = el de mayor conteo; **`null` en empate** (no se suma ninguna victoria).
- `jugadores/{ganador_id}/victorias += 1`.
- `resultado.veredicto_ia` = respuesta del Prompt 2 (`docs/03`).

### 3.2.b. Resolución de una ronda de `senalados`

- **Voto ciego sin autovoto:** cada jugador escribe `/votos/{uid_propio} = uid_señalado`, con `uid_señalado ≠ uid_propio`. Vota toda la mesa, anfitrión incluido.
- `resultado.conteo` = votos recibidos por **cada** jugador (0 incluidos).
- Más señalados = jugadores con el conteo máximo. `resultado.ganador_id` = el más señalado si es único; **`null` en empate**.
- `jugadores/{uid}/senalamientos += 1` para **cada** más señalado (en un empate suman todos). Es decir, `senalamientos` cuenta las rondas en que el jugador fue el más señalado, no los votos totales recibidos.
- `resultado.veredicto_ia` = Prompt 2 con `modo: "senalados"`. Se calcula al cerrar la votación, antes de la discusión, para que ya esté listo en `resultados`.
- **Careo sin spoiler (`discusion`):** el `resultado` ya existe pero la UI no lo muestra. El reloj dura `13 s` (constante de cliente, no `tiempo_debate_seg`): `13 − ⌊(ahora − tiempo_inicio_fase)/1000⌋`. Cada jugador escribe solo `/rondas/{n}/listos/{uid_propio} = true` al pulsar *Listo para revelar* (mismo aislamiento que los votos). El anfitrión pasa a `resultados` cuando `listos` tiene a toda la mesa o cuando el reloj llega a 0.

### 3.3. Plan de modos y rotación de roles (fallback local)

Modo, roles y turnos de las 5 rondas no los decide el LLM: se generan de forma determinista con `n` jugadores en orden de entrada. El LLM solo aporta el contenido (dilema y posturas). La categoría de la ronda `r` es `categorias[(r − 1) mod len]`; el banco local puede sustituirla por otra si ya agotó los dilemas de esa categoría.

**Plan de modos:** con un solo modo activo, las 5 rondas usan ese modo. Con ambos activos se alterna empezando por debate: `D, S, D, S, D` (3 de debate + 2 de Señalados, como pide el Prompt 1).

**Debate** (`k` = índice de la ronda de debate, 1..3; no el número de ronda):
- `defensor(k) = jugadores[(k − 1) mod n]`
- `detractor(k) = jugadores[(k − 2 + n) mod n]` (el defensor del debate anterior)
- `primer_orador_id` = defensor si `k` es impar y detractor si es par.
- Así el anfitrión vive los tres roles en sus tres primeros debates.

**Señalados** (`s` = índice de la ronda de Señalados):
- Todos los roles son `participante`. `postura_a`, `postura_b` y `primer_orador_id` valen `null`.
- `primer_comentador_id(s) = jugadores[(n − s mod n) mod n]`: recorre la mesa desde el último en entrar hacia atrás y no se repite mientras queden jugadores.

### 3.4. Implementación Mock-First

`MockPartidaController` (`lib/features/game_router/data/mock_partida_controller.dart`) replica esta FSM en memoria para ambos modos:
- `faseActual`, `rondaActual`, `modoRondaActual` y `tiempoInicioFase` reflejan `/estado`.
- `rondas` refleja `/rondas/{1..5}`.
- `victorias` y `senalamientos` reflejan `/jugadores/{uid}`.
- `MockRonda.listos` refleja `/rondas/{n}/listos`; `marcarListo()` escribe el del jugador local y `simularListosRestantes()` (solo mock) completa el resto de la mesa.

`RoomStateRouter` llama a `iniciarPartida()` (`lobby` → primera fase de la ronda 1). Los votos de los demás jugadores los simulan bots con un retardo aleatorio de 0.9 a 3.1 s; en Señalados los bots tampoco se votan a sí mismos.

El contenido lo genera `LlmGameMasterService` (`docs/03`):
- **Dilema (Prompt 1):** al entrar en la ronda 1 y, para las siguientes, precargado al mostrar `resultados`. `MockRonda.dilemaListo` indica si `dilema`/`postura_a`/`postura_b` ya llegaron.
- **Veredicto (Prompt 2):** en debate se pide al cerrar la votación y se pasa a `resultados` cuando llega. En Señalados se pide al cerrar la votación y se genera durante el careo de 13 s; `cerrarDiscusion()` solo espera si aún no llegó.
- Mientras se espera, `cargandoIa` es `true` y `mensajeCarga` contiene el texto de la pantalla de carga. Sin API keys, el servicio responde de forma síncrona desde su banco local y no hay carga.
- `terminarPartida()` invalida las respuestas en vuelo.

Al entrar en `diagnostico`, el router crea **una sola vez** `MockDiagnosisController.desdePartida(partida)` (`lib/features/diagnosis/data/mock_diagnosis_controller.dart`), que lanza el Prompt 3 con `LlmGameMasterService.generarDiagnosticoFinal` (equivale a escuchar `/diagnosticos`; la pantalla de carga dura como mínimo 1.2 s):
- Solo cuenta las rondas con `resultado` (si el anfitrión terminó en la ronda 3, el diagnóstico usa 3 rondas).
- Por jugador arma el `resumen_jugadores` del Prompt 3: `victorias`, `senalamientos`, debates jugados como Defensor/Detractor y sus votos emitidos.
- **1 solo protagonista por partida:** el jugador con mayor `victorias + senalamientos` (desempate: más debates jugados; luego orden de entrada) recibe la carta con `personaje_id`. Lo elige el LLM dentro del catálogo cerrado; en el banco local se sortea entre los 3 arquetipos que mejor encajan con su perfil (invicto → `martillo_sin_piedad`; ganó y fue señalado → `cinico_barril`; señalado en ≥ 2 rondas → `arquitecto_coartadas`; debatió sin ganar → `rebelde_absurdo`; vota siempre con la mesa → `tribalista_incondicional`; etc.). Así no se gasta el catálogo de 16 en una sola partida.
- **El resto** recibe solo un `veredicto_secundario` (1–2 líneas satíricas, sin personaje), mostrado como `SIN ARQUETIPO • PERFIL BAJO`.
- `rareza` (solo protagonista) sigue la regla del Prompt 3 (`LEGENDARIO` si invicto en ≥ 2 debates o señalado en todas las rondas de Señalados).
- El **índice de coherencia moral** no lo genera el LLM: Flutter lo calcula como el % de votos del jugador que coincidieron con el más votado de cada ronda.
