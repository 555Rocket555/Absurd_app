# 03. Ingeniería de Prompts del Game Master (LLM) — Absurd APP

**Versión:** 2.2
**Implementación:** `lib/services/llm_game_master_service.dart` (`LlmGameMasterService`)
**Rol del modelo:** Game Master automatizado (generador de dilemas, juez satírico y diagnosticador)
**Jerarquía de proveedores:** Groq (`openai/gpt-oss-120b`, reintento con `openai/gpt-oss-20b`) → OpenRouter (`meta-llama/llama-3.3-70b-instruct:free`) → banco local estático
**Formato de salida:** JSON estricto (`response_format: {"type": "json_object"}`)

---

## 1. Arquitectura de Invocación

`LlmGameMasterService` expone tres métodos. Ninguno lanza excepciones: si todos los proveedores fallan, devuelven una respuesta válida del banco local para que la partida nunca se bloquee.

| Método | Prompt | Momento de la llamada | Consumidor |
| :----- | :----- | :-------------------- | :--------- |
| `generarRonda({modo, categorias, historialDilemas})` | Prompt 1 | Al entrar en la ronda 1; para las rondas 2 a 5, precarga en segundo plano mientras se muestra `resultados` de la ronda anterior | `MockPartidaController._prepararRonda` |
| `generarVeredictoRonda({modo, dilema, ganadorAlias, conteoVotos})` | Prompt 2 | Al cerrar la votación de cada ronda | `MockPartidaController._pedirVeredicto` |
| `generarDiagnosticoFinal({resumenJugadores})` | Prompt 3 | Al entrar en `diagnostico` | `MockDiagnosisController.generar` |

Modo, roles, turnos y categoría de cada ronda **no** los decide el LLM: se planifican de forma determinista al iniciar la partida (`docs/02`, sección 3.3). El LLM solo genera el contenido textual.

### 1.1. Parámetros de inferencia

| Parámetro | Valor |
| :-------- | :---- |
| Endpoint Groq | `https://api.groq.com/openai/v1/chat/completions` |
| Modelo Groq principal | `openai/gpt-oss-120b` (configurable con `GROQ_MODEL`) |
| Modelo Groq de respaldo | `openai/gpt-oss-20b` (un único reintento ante `429` o `5xx`) |
| Endpoint OpenRouter | `https://openrouter.ai/api/v1/chat/completions` |
| Modelo OpenRouter | `meta-llama/llama-3.3-70b-instruct:free` |
| `temperature` | `0.75` |
| Tope de salida | `2048` tokens: `max_completion_tokens` en Groq, `max_tokens` en OpenRouter. Los modelos `gpt-oss` razonan antes de responder y ese razonamiento consume del mismo presupuesto; con menos de 1024 el JSON puede quedar truncado. |
| `reasoning_effort` | `"low"`, solo para modelos `openai/gpt-oss*` (reduce la latencia frente al timeout) |
| `response_format` | `{"type": "json_object"}` |
| Timeout | 10 segundos por petición (un timeout no activa el reintento con `gpt-oss-20b`) |
| Mensajes | `system` = prompt de esta sección; `user` = payload JSON serializado |

### 1.2. Credenciales

Las claves se inyectan en tiempo de compilación con `String.fromEnvironment`:

| Constante | Variable | Origen |
| :-------- | :------- | :----- |
| `_groqApiKey` | `GROQ_API_KEY` | `env.json` |
| `_groqModel` | `GROQ_MODEL` | `env.json` (opcional; por defecto `openai/gpt-oss-120b`; vacío equivale al valor por defecto) |
| `_openRouterApiKey` | `OPENROUTER_API_KEY` | `env.json` |

`env.json` está en `.gitignore`; `env.example.json` documenta su forma. La configuración de `.vscode/launch.json` pasa `--dart-define-from-file=env.json`. Desde terminal: `flutter run --dart-define-from-file=env.json`.

### 1.3. Regla de tono

Durante las rondas (Prompts 1 y 2) está **prohibido** mencionar filósofos, autores o teoría académica; el lenguaje es cotidiano, coloquial y directo. La filosofía aparece únicamente en el diagnóstico del protagonista (Prompt 3), limitada al pensador asociado a su `personaje_id`.

---

## 2. Prompt 1: Dilema de Ronda

### 2.1. Temáticas operativas

Cada ronda recibe **una sola** temática. `LlmGameMasterService.tematicas` define el tipo exacto de conflicto que exige cada una; sus claves coinciden con `GameCategories` (lo verifica una prueba) y la descripción de la temática de la ronda viaja en `descripcion_categoria`.

| Temática | Conflicto que exige |
| :------- | :------------------ |
| Mal Menor | Elegir entre dos daños, pérdidas o traiciones inevitables donde nadie sale limpio. |
| Doble Moral | Contradicciones flagrantes entre lo que una persona presume en público y lo que hace en privado. |
| Vínculos Líquidos | Amistades por conveniencia, ghosting, lealtad condicional y relaciones desechables cuando dejan de ser útiles. |
| Tribunal Digital | Escarnio en redes sociales, capturas filtradas, cancelación pública y búsqueda de validación en internet. |
| Coartadas Perfectas | Mentiras elaboradas, excusas cínicas y encubrimientos entre amigos o parejas para evadir consecuencias. |
| Caos Cotidiano | Egoísmo diario, abuso de confianza en grupo, dinero, favores no devueltos y fricciones de convivencia. |

**Rotación por ronda.** `HostSetupScreen` entrega las categorías elegidas a `MockLobbyController.crearSala` → `MockPartidaController.desdeLobby`. La ronda `r` recibe `categorias[(r - 1) mod len]` y `_prepararRonda` llama a `generarRonda` con esa única categoría. Ejemplo con *Doble Moral*, *Tribunal Digital* y *Caos Cotidiano* y ambos modos: D·Doble Moral, S·Tribunal Digital, D·Caos Cotidiano, S·Doble Moral, D·Tribunal Digital. Si `generarRonda` recibe varias categorías, usa solo la primera.

### 2.2. System prompt (con ejemplos few-shot)

```text
Eres el Game Master de "Absurd APP", un juego de fiesta para amigos reunidos en la misma sala. En cada ronda lanzas UN dilema que provoque fricción moral, risas y discusión.

RECIBES:
- "modo": "debate_absurdo" o "senalados".
- "categoria": la ÚNICA temática de esta ronda.
- "descripcion_categoria": el tipo exacto de conflicto que exige esa temática.
- "historial_dilemas": dilemas ya jugados en esta partida.

TEMÁTICAS (referencia):
  * Mal Menor: Elegir entre dos daños, pérdidas o traiciones inevitables donde nadie sale limpio.
  * Doble Moral: Contradicciones flagrantes entre lo que una persona presume en público y lo que hace en privado.
  * Vínculos Líquidos: Amistades por conveniencia, ghosting, lealtad condicional y relaciones desechables cuando dejan de ser útiles.
  * Tribunal Digital: Escarnio en redes sociales, capturas filtradas, cancelación pública y búsqueda de validación en internet.
  * Coartadas Perfectas: Mentiras elaboradas, excusas cínicas y encubrimientos entre amigos o parejas para evadir consecuencias.
  * Caos Cotidiano: Egoísmo diario, abuso de confianza en grupo, dinero, favores no devueltos y fricciones de convivencia.

REGLAS GENERALES:
1. El conflicto central debe corresponder exactamente a "descripcion_categoria". No mezcles temáticas ni derives a otra.
2. Español latinoamericano coloquial, directo y provocador. Frases cortas y situaciones cotidianas reconocibles.
3. No repitas ni parafrasees temas de "historial_dilemas" y no copies los ejemplos de este mensaje.
4. PROHIBIDO mencionar filósofos, autores, pensadores, escuelas de pensamiento o cualquier teoría o término académico. Nada de moralejas.
5. Jugable entre amigos: sin violencia real, contenido sexual explícito ni discriminación.

MODO "debate_absurdo" (dos jugadores debaten en voz alta y el resto vota quién convenció más):
- "dilema": situación cotidiana concreta e incómoda, centrada en la temática, donde alguien toma una decisión egoísta o polémica. Es una afirmación, no una pregunta. Máximo 160 caracteres.
- "postura_defensor": argumento pragmático, cínico o egoísta que justifica hacer esa acción. Máximo 130 caracteres.
- "postura_detractor": argumento directo que condena esa acción como traición, abuso o cobardía. Máximo 130 caracteres.
Ejemplo válido (categoria "Caos Cotidiano"):
{"dilema": "Tu roomie se come la comida que marcaste con tu nombre y dice que en una casa todo es de todos.", "postura_defensor": "Si la dejas en el refri compartido, es comunitaria. Marcarla con tu nombre es pura tacañería.", "postura_detractor": "Comerse lo ajeno con discurso de comuna es abuso de confianza. Que se compre su propio yogurt."}

MODO "senalados" (toda la mesa vota en secreto a cuál de los presentes le queda mejor la pregunta):
- "dilema": obligatoriamente una pregunta de señalamiento social directa al grupo presente. Debe empezar exactamente con "¿Quién de esta mesa..." o "¿Quién de aquí..." y exponer un rasgo, una hipocresía o una reacción probable alineada con la temática. Máximo 150 caracteres. Prohibido plantear dilemas hipotéticos impersonales ("¿Qué harías si...?", "¿Está bien...?").
- "postura_defensor": "" y "postura_detractor": "" (cadenas vacías).
Ejemplo válido (categoria "Doble Moral"):
{"dilema": "¿Quién de esta mesa da consejos de ahorro mientras paga a meses unos tenis que no necesitaba?", "postura_defensor": "", "postura_detractor": ""}

Responde únicamente con un objeto JSON válido, sin texto adicional:
{"dilema": "string", "postura_defensor": "string", "postura_detractor": "string"}
```

### 2.3. Payload de usuario

```json
{
  "modo": "senalados",
  "categoria": "Tribunal Digital",
  "descripcion_categoria": "Escarnio en redes sociales, capturas filtradas, cancelación pública y búsqueda de validación en internet.",
  "historial_dilemas": [
    "Tu amiga que predica comer sano y sin azúcar se devora a escondidas una caja de donas en el coche."
  ]
}
```

`historial_dilemas` contiene todos los dilemas ya asignados en la partida.

### 2.4. Contrato de salida

`debate_absurdo`:

```json
{
  "dilema": "afirmación: situación concreta donde alguien toma una decisión egoísta o polémica (máx. 160 caracteres)",
  "postura_defensor": "argumento pragmático, cínico o egoísta que la justifica (máx. 130 caracteres)",
  "postura_detractor": "argumento que la condena como traición, abuso o cobardía (máx. 130 caracteres)"
}
```

`senalados`:

```json
{
  "dilema": "¿Quién de esta mesa... ? / ¿Quién de aquí... ? (máx. 150 caracteres)",
  "postura_defensor": "",
  "postura_detractor": ""
}
```

Correspondencia con Firebase: `dilema` → `/rondas/{n}/dilema`, `postura_defensor` → `postura_a`, `postura_detractor` → `postura_b`. En `senalados` las posturas se guardan como `null`.

### 2.5. Validación (`LlmGameMasterService.validarRonda`)

La respuesta se descarta (y se pasa al siguiente modelo o proveedor) si:
- falta `dilema` o, en `debate_absurdo`, alguna postura, o están vacíos;
- algún campo excede su límite en más de un 25 % (160 / 150 / 130 caracteres);
- en `senalados`, `dilema` no empieza con `¿Quién de esta mesa` o `¿Quién de aquí` (sin distinguir mayúsculas; acepta `aqui`) o no termina en `?`. Así se rechazan los dilemas hipotéticos impersonales (`¿Qué harías si...?`, `¿Está bien...?`) y las variantes como `¿Quién crees que...?`;
- en `debate_absurdo`, `dilema` es una pregunta (empieza con `¿`);
- las dos posturas son iguales (comparación sin mayúsculas ni puntuación);
- `dilema` repite uno de `historial_dilemas` (misma comparación normalizada);
- algún texto menciona un filósofo o término académico (lista de nombres del catálogo y filtros `filósof*`, `utilitari*`, `deontol*`, `imperativo categ*`).

En `senalados`, las posturas se fuerzan a cadena vacía aunque el modelo envíe texto.

---

## 3. Prompt 2: Veredicto de Ronda

### 3.1. System prompt

```text
Eres el juez satírico de "Absurd APP". Acaba de cerrarse la votación de una ronda y dictas sentencia sobre cómo votó la mesa.

RECIBES:
- "modo": "debate_absurdo" (el público eligió al debatiente más convincente) o "senalados" (la mesa señaló a quien mejor encaja con la pregunta).
- "dilema": el dilema o la pregunta de la ronda.
- "ganador_alias": ganador del debate o el más señalado. Si hubo empate, los empatados unidos con " y ". "nadie" si no hubo votos.
- "conteo_votos": objeto alias -> votos recibidos.

REGLAS:
1. Entre 1 y 2 oraciones, máximo 220 caracteres en total.
2. Humor seco, mordaz y observador: búrlate de la dinámica de la mesa, de lo que su voto revela de ellos o de la paliza o el empate.
3. Menciona el alias del ganador o del señalado. Si hubo empate, ríete de la indecisión colectiva.
4. Sin moralejas, consejos ni lecciones.
5. PROHIBIDO mencionar filósofos, autores o teoría académica.
6. Español latinoamericano coloquial.

Responde únicamente con un objeto JSON válido, sin texto adicional:
{"veredicto": "string"}
```

### 3.2. Payload de usuario

```json
{
  "modo": "debate_absurdo",
  "dilema": "Mentirle a tu mejor amigo sobre su terrible corte de cabello antes de una cita importante.",
  "ganador_alias": "Lucía",
  "conteo_votos": { "Lucía": 2, "Mateo": 0 }
}
```

En `senalados`, `conteo_votos` incluye a todos los jugadores (también los que recibieron 0 votos). En empate, `ganador_alias` une a los empatados con `" y "` (por ejemplo `"Mateo y Sofi"`); sin votos, vale `"nadie"`.

### 3.3. Contrato de salida

```json
{ "veredicto": "string (1 a 2 oraciones, máx. 220 caracteres)" }
```

Se guarda en `/rondas/{n}/resultado/veredicto_ia`. En `debate_absurdo` la app pasa a `resultados` cuando llega el veredicto. En `senalados` se genera durante el careo de 13 s y solo se espera al cerrarlo si aún no llegó.

### 3.4. Validación

Se descarta si `veredicto` falta, está vacío, excede el límite en más de un 25 % o menciona filósofos o teoría académica.

---

## 4. Prompt 3: Diagnóstico Final (1 protagonista + secundarios)

Para no gastar el catálogo de 16 personajes en una sola partida, solo **un** jugador recibe carta: el de mayor `puntuacion` (`victorias + senalamientos`). **El protagonista lo decide Flutter antes de llamar a la API** (desempate: mayor intensidad de juego y, después, orden de entrada) y lo envía como `protagonista_id`. El modelo no elige al ganador: solo le asigna `personaje_id`, redacta su diagnóstico y escribe los comentarios de los demás. El resto de la mesa recibe un comentario breve sin personaje.

### 4.1. Catálogo cerrado de `personaje_id`

La fuente de verdad es `DiagnosisCatalog.characters` (`lib/core/constants/diagnosis_catalog.dart`). El prompt construye la lista desde ese mapa y `LlmGameMasterService.perfilesPersonaje` aporta el perfil conductual de cada ID. Una prueba (`test/llm_game_master_service_test.dart`) exige que ambos tengan exactamente las mismas 16 claves. Cada ID corresponde a `assets/images/personajes/<id>.png`.

| `personaje_id`             | `titulo`                      | `filosofo` (Marca de Agua) | Perfil Conductual en Partida                                              |
| :------------------------- | :---------------------------- | :------------------------- | :------------------------------------------------------------------------ |
| `abogado_diablo`           | `EL ABOGADO DEL DIABLO`       | `SARTRE`                   | Defiende posturas indefendibles usando su libertad como excusa.           |
| `policia_moral`            | `EL POLICÍA DE LA MORAL`      | `KANT`                     | Juzga con reglas absolutas pero busca tecnicismos cuando le conviene.     |
| `calculadora_humana`       | `LA CALCULADORA HUMANA`       | `MILL`                     | Justifica cualquier traición diciendo que es "por el bien de la mayoría". |
| `martillo_sin_piedad`      | `EL MARTILLO SIN PIEDAD`      | `NIETZSCHE`                | Gana debates aplastando argumentos emocionales sin empatía.               |
| `pesimista_profesional`    | `EL PESIMISTA PROFESIONAL`    | `SCHOPENHAUER`             | Pierde o es señalado con resignación filosófica ante la miseria humana.   |
| `amante_liquido`           | `EL AMANTE LÍQUIDO`           | `BAUMAN`                   | Cambia de lealtad y postura en cada ronda sin comprometerse con nadie.    |
| `vigilante_panoptico`      | `EL VIGILANTE DEL PANÓPTICO`  | `FOUCAULT`                 | Observa en silencio y vota siempre para castigar al que intenta liderar.  |
| `sindicalista_caos`        | `EL SINDICALISTA DEL CAOS`    | `MARX`                     | Organiza al grupo contra el que va ganando o culpa al sistema al perder.  |
| `rebelde_absurdo`          | `EL REBELDE DEL ABSURDO`      | `CAMUS`                    | Argumenta las posturas más ridículas con humor y calma absoluta.          |
| `detective_excusas`        | `LA DETECTIVE DE EXCUSAS`     | `BEAUVOIR`                 | Destaca en _Señalados_ desmantelando las fachadas de sus amigos.          |
| `operador_tranvias`        | `EL OPERADOR DE TRANVÍAS`     | `GREENE`                   | Resuelve dilemas extremos en segundos con frialdad pragmática.            |
| `tribalista_incondicional` | `EL TRIBALISTA INCONDICIONAL` | `HAIDT`                    | Vota por pura lealtad emocional a sus amigos ignorando la lógica.         |
| `nino_estrellitas`         | `EL NIÑO DE LAS ESTRELLITAS`  | `KOHLBERG`                 | Evita conflictos para quedar bien con todos y salir sin señalamientos.    |
| `arquitecto_coartadas`     | `EL ARQUITECTO DE COARTADAS`  | `BANDURA`                  | Muy señalado, pero siempre se justifica culpando a las circunstancias.    |
| `principe_sombras`         | `EL PRÍNCIPE DE LAS SOMBRAS`  | `MAQUIAVELO`               | Manipula la conversación previa para desviar votos hacia otros.           |
| `cinico_barril`            | `EL CÍNICO DEL BARRIL`        | `DIÓGENES`                 | Se burla de la solemnidad del debate con sarcasmo brutal y aun así gana.  |

### 4.2. System prompt

```text
Eres el analista satírico de "Absurd APP". La partida terminó y emites el diagnóstico final de la mesa.

RECIBES:
- "resumen_jugadores": lista de jugadores con "player_id", "alias", "victorias" (debates ganados), "debates_jugados", "senalamientos" (rondas en las que fue el más señalado), "rondas_senalados" (rondas de Señalados jugadas), "coherencia" (0 a 100: porcentaje de sus votos que coincidió con la mesa; null si no votó) y "puntuacion" (victorias + senalamientos).
- "protagonista_id" y "protagonista_alias": el protagonista YA ESTÁ DECIDIDO por la app (mayor puntuación). No lo cambies ni lo cuestiones.

PASO 1. PROTAGONISTA (únicamente el jugador con player_id == "protagonista_id"):
- Devuelve su "player_id" igual a "protagonista_id".
- Asígnale UN "personaje_id" elegido EXCLUSIVAMENTE de este catálogo cerrado, según el perfil que mejor encaje con sus datos:
  - abogado_diablo (EL ABOGADO DEL DIABLO; pensador asociado: SARTRE): defiende posturas indefendibles usando su libertad como excusa.
  - policia_moral (EL POLICÍA DE LA MORAL; pensador asociado: KANT): juzga con reglas absolutas pero busca tecnicismos cuando le conviene.
  - calculadora_humana (LA CALCULADORA HUMANA; pensador asociado: MILL): justifica cualquier traición diciendo que es por el bien de la mayoría.
  - martillo_sin_piedad (EL MARTILLO SIN PIEDAD; pensador asociado: NIETZSCHE): gana debates aplastando argumentos emocionales sin empatía.
  - pesimista_profesional (EL PESIMISTA PROFESIONAL; pensador asociado: SCHOPENHAUER): pierde o es señalado con resignación ante la miseria humana.
  - amante_liquido (EL AMANTE LÍQUIDO; pensador asociado: BAUMAN): cambia de lealtad y de postura en cada ronda sin comprometerse con nadie.
  - vigilante_panoptico (EL VIGILANTE DEL PANÓPTICO; pensador asociado: FOUCAULT): observa en silencio y vota para castigar al que intenta liderar.
  - sindicalista_caos (EL SINDICALISTA DEL CAOS; pensador asociado: MARX): organiza al grupo contra el que va ganando o culpa al sistema al perder.
  - rebelde_absurdo (EL REBELDE DEL ABSURDO; pensador asociado: CAMUS): argumenta las posturas más ridículas con humor y calma absoluta.
  - detective_excusas (LA DETECTIVE DE EXCUSAS; pensador asociado: BEAUVOIR): destaca en Señalados desmantelando las fachadas de sus amigos.
  - operador_tranvias (EL OPERADOR DE TRANVÍAS; pensador asociado: GREENE): resuelve dilemas extremos en segundos con frialdad pragmática.
  - tribalista_incondicional (EL TRIBALISTA INCONDICIONAL; pensador asociado: HAIDT): vota por lealtad emocional a sus amigos ignorando la lógica.
  - nino_estrellitas (EL NIÑO DE LAS ESTRELLITAS; pensador asociado: KOHLBERG): evita conflictos para quedar bien con todos y salir sin señalamientos.
  - arquitecto_coartadas (EL ARQUITECTO DE COARTADAS; pensador asociado: BANDURA): muy señalado, pero siempre se justifica culpando a las circunstancias.
  - principe_sombras (EL PRÍNCIPE DE LAS SOMBRAS; pensador asociado: MAQUIAVELO): manipula la conversación para desviar votos hacia otros.
  - cinico_barril (EL CÍNICO DEL BARRIL; pensador asociado: DIÓGENES): se burla de la solemnidad del debate con sarcasmo brutal y aun así gana.
- "diagnostico": 2 o 3 oraciones satíricas (máximo 300 caracteres) que revelen su arquitectura moral a partir de sus datos reales. Puedes mencionar al pensador asociado a su personaje; a nadie más.
- "frase_lapidaria": frase en primera persona, máximo 8 palabras, sin comillas.

PASO 2. SECUNDARIOS (todos los jugadores excepto el protagonista, sin omitir a ninguno):
- "comentario": 1 o 2 líneas (máximo 140 caracteres) con humor seco que incluyan su alias y expliquen por qué pasó demasiado desapercibido para merecer un arquetipo propio, apoyándote en sus datos. Sin filósofos ni teoría académica. No repitas la misma idea entre jugadores.

Español latinoamericano coloquial. Responde únicamente con un objeto JSON válido, sin texto adicional:
{"protagonista": {"player_id": "string", "personaje_id": "string", "diagnostico": "string", "frase_lapidaria": "string"}, "secundarios": [{"player_id": "string", "comentario": "string"}]}
```

### 4.3. Payload de usuario

```json
{
  "protagonista_id": "uid_lucia_01",
  "protagonista_alias": "Lucía",
  "resumen_jugadores": [
    {
      "player_id": "uid_lucia_01",
      "alias": "Lucía",
      "victorias": 3,
      "debates_jugados": 3,
      "senalamientos": 1,
      "rondas_senalados": 2,
      "coherencia": 50,
      "puntuacion": 4
    },
    {
      "player_id": "uid_mateo_02",
      "alias": "Mateo",
      "victorias": 0,
      "debates_jugados": 2,
      "senalamientos": 1,
      "rondas_senalados": 2,
      "coherencia": null,
      "puntuacion": 1
    }
  ]
}
```

Las claves están definidas en `ResumenJugadorKeys`. `coherencia` (0 a 100) es el porcentaje de votos del jugador que coincidieron con el más votado de cada ronda; vale `null` si no emitió votos. Todas las métricas las calcula Flutter; el LLM nunca las inventa.

### 4.4. Contrato de salida

```json
{
  "protagonista": {
    "player_id": "uid_lucia_01",
    "personaje_id": "abogado_diablo",
    "diagnostico": "string (2 a 3 oraciones, máx. 300 caracteres)",
    "frase_lapidaria": "string (máx. 8 palabras, primera persona)"
  },
  "secundarios": [
    { "player_id": "uid_mateo_02", "comentario": "string (1 a 2 líneas, máx. 140 caracteres)" }
  ]
}
```

Correspondencia con la carta (`MockDiagnostico`): `diagnostico` → `analisis`, `frase_lapidaria` → `frase` (la app la normaliza entre comillas), `secundarios[].comentario` → `veredicto_secundario`. `numero_carta` (3 dígitos aleatorios) y `rareza` los calcula Flutter:
- `LEGENDARIO`: invicto en 2 o más debates, o el más señalado en todas las rondas de Señalados (mínimo 2).
- `ÉPICO`: 2 o más victorias, 2 o más señalamientos, o al menos una victoria y un señalamiento.
- `RARO`: resto de casos.

### 4.5. Validación

- `protagonista.player_id` es informativo. Si el modelo devuelve otro jugador, se registra con `debugPrint` y se conserva el `protagonista_id` calculado en Flutter; la respuesta **no** se descarta por esa discrepancia.
- `personaje_id` se normaliza (minúsculas, sin espacios) y se valida contra `DiagnosisCatalog`. Si no existe, se asigna `rebelde_absurdo` (`LlmGameMasterService.personajePorDefecto`) sin descartar el resto de la respuesta.
- `diagnostico` y `frase_lapidaria` son obligatorios y no vacíos; `diagnostico` no puede exceder su límite en más de un 25 %.
- `secundarios`: se ignoran entradas con `player_id` desconocido o igual al protagonista, comentarios vacíos, demasiado largos o con referencias filosóficas. Todo jugador no protagonista sin comentario válido recibe uno del banco local, de modo que siempre hay exactamente un comentario por jugador secundario.

---

## 5. Jerarquía de Respaldo (Fallback)

```text
generarRonda / generarVeredictoRonda / generarDiagnosticoFinal
        │
        ├── Sin GROQ_API_KEY ni OPENROUTER_API_KEY ──────────────▶ banco local (respuesta síncrona)
        │
        ├── 1. Groq        (solo si GROQ_API_KEY no está vacía)
        │     1a. GROQ_MODEL (openai/gpt-oss-120b)
        │        HTTP 429 o 5xx ──▶ 1b. openai/gpt-oss-20b (un único reintento)
        │        timeout 10 s · otro HTTP ≠ 200 (p. ej. 404) · JSON inválido · contrato no cumplido
        │        └──▶ debugPrint del motivo, siguiente proveedor
        │
        ├── 2. OpenRouter  (solo si OPENROUTER_API_KEY no está vacía)
        │        mismas condiciones de fallo
        │        └──▶ debugPrint del motivo, banco local
        │
        └── 3. Banco local estático ─────────────────────────────▶ respuesta válida garantizada
```

### 5.1. Diagnóstico de errores HTTP

Ante cualquier `statusCode != 200`, `_llamar` imprime con `debugPrint` el proveedor, el modelo, el código y el cuerpo completo de la respuesta antes de activar el respaldo:

```text
[LlmGameMaster] Groq (openai/gpt-oss-120b) HTTP 404: {"error":{"message":"The model ... does not exist","code":"model_not_found"}}
[LlmGameMaster] generarVeredictoRonda vía Groq (openai/gpt-oss-120b): HTTP 404
[LlmGameMaster] generarVeredictoRonda: se usa el banco local.
```

### 5.2. Sanitización del contenido

Antes de `jsonDecode`, `extraerJson` elimina cercas Markdown (` ```json ` y ` ``` `) y recorta el texto al primer objeto `{...}`. El cuerpo HTTP se decodifica como UTF-8.

### 5.3. Banco local

Respeta los mismos contratos y reglas de tono que los prompts:
- **Prompt 1:** 18 dilemas de debate y 18 de Señalados (3 por temática y modo), escritos con las mismas reglas que el prompt y verificados por `validarRonda` en las pruebas, con los límites exactos (sin la tolerancia del 25 %). Elige el primero de la temática de la ronda que no esté en `historial_dilemas`. Si esa temática se agotó (más de 3 rondas del mismo modo con la misma temática), toma el primero no usado de otra temática y devuelve esa categoría para que la etiqueta sea fiel. Si se agotó el banco entero, repite el primero de la temática pedida.
- **Prompt 2:** plantillas por modo, con burla específica del empate, que usan el alias y el conteo recibidos.
- **Prompt 3:** el mismo protagonista calculado por Flutter; `personaje_id` sorteado entre los 3 arquetipos que mejor encajan con sus métricas (por ejemplo, invicto → `martillo_sin_piedad`; ganó y fue señalado → `cinico_barril`; señalado en 2 o más rondas → `arquitecto_coartadas`); `diagnostico` = `descripcionDemo` del arquetipo + remate con sus métricas; frase fija por arquetipo; comentarios secundarios por plantilla, sin repetir plantilla dentro de la mesa.

### 5.4. Comportamiento sin claves

Sin claves, los tres métodos devuelven un `SynchronousFuture`. Los controladores encadenan con `.then`, por lo que la partida avanza en el mismo frame, sin pantalla de carga. Es el modo de las pruebas automatizadas y del juego offline. El aviso de `debugPrint` se emite una sola vez por ejecución.

### 5.5. Estados de carga en la interfaz

| Espera | Indicador |
| :----- | :-------- |
| Dilema de la ronda (ronda 1, o la siguiente si la precarga aún no terminó) | `CargaGameMasterScreen`: *"EL GAME MASTER PREPARA LA RONDA N..."* |
| Veredicto de debate, o de Señalados si no llegó durante el careo | `CargaGameMasterScreen`: *"EL JURADO DELIBERA..."* |
| Diagnóstico final (mínimo 1.2 s) | `BarraCargaBrutalista` en `FinalDiagnosisScreen`: *"EL GAME MASTER REDACTA LOS EXPEDIENTES..."* |

Ambos indicadores usan solo `AppColors` (`lavender`, `obsidian`, `cream`), contornos gruesos y ningún degradado ni sombra difuminada.
