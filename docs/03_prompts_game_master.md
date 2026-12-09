# 03. Ingeniería de Prompts del Game Master (LLM) — Absurd APP

**Versión:** 2.6
**Implementación:** `lib/services/llm_game_master_service.dart` (`LlmGameMasterService`)
**Rol del modelo:** Game Master automatizado (generador de dilemas, juez satírico y diagnosticador)
**Jerarquía de proveedores:** Groq (`openai/gpt-oss-120b`, reintento con `openai/gpt-oss-20b`) → OpenRouter (`openrouter/free`) → banco local estático
**Formato de salida:** JSON estricto (`response_format: {"type": "json_object"}` en Groq; en OpenRouter se extrae con `extraerJson`)

---

## 1. Arquitectura de Invocación

`LlmGameMasterService` expone tres métodos. Ninguno lanza excepciones: si todos los proveedores fallan, devuelven una respuesta válida del banco local para que la partida nunca se bloquee.

| Método | Prompt | Momento de la llamada | Consumidor |
| :----- | :----- | :-------------------- | :--------- |
| `generarRonda({modo, categorias, historialDilemas})` | Prompt 1 | Al entrar en la ronda 1; para las rondas 2 a 5, precarga en segundo plano mientras se muestra `resultados` de la ronda anterior | `PartidaController._prepararRonda` |
| `generarVeredictoRonda({modo, dilema, ganadorAlias, conteoVotos})` | Prompt 2 | Al cerrar la votación de cada ronda | `PartidaController._pedirVeredicto` |
| `generarDiagnosticoFinal({resumenJugadores})` | Prompt 3 | Al entrar en `diagnostico` | `MockDiagnosisController.generar` |

Modo, roles, turnos y categoría de cada ronda **no** los decide el LLM: se planifican de forma determinista al iniciar la partida (`docs/02`, sección 3.3). El LLM solo genera el contenido textual.

### 1.1. Parámetros de inferencia

| Parámetro | Valor |
| :-------- | :---- |
| Endpoint Groq | `https://api.groq.com/openai/v1/chat/completions` |
| Modelo Groq principal | `openai/gpt-oss-120b` (configurable con `GROQ_MODEL`) |
| Modelo Groq de respaldo | `openai/gpt-oss-20b` (un único reintento ante `429`, `5xx` o `FormatException`: JSON inválido o respuesta fuera de contrato) |
| Endpoint OpenRouter | `https://openrouter.ai/api/v1/chat/completions` |
| Modelo OpenRouter | `openrouter/free`: enrutador que elige automáticamente un modelo `:free` activo. Sustituye a `meta-llama/llama-3.3-70b-instruct:free`, retirado (devolvía `HTTP 404`). |
| `temperature` | `0.75` |
| Tope de salida | `2048` tokens en rondas y veredictos (`maxTokens`) y `3072` en el diagnóstico final (`maxTokensDiagnostico`: con 11 jugadores el JSON lleva 10 comentarios secundarios; mínimo exigido 1600). Se envía como `max_completion_tokens` en Groq y `max_tokens` en OpenRouter. Los modelos `gpt-oss` razonan antes de responder y ese razonamiento consume del mismo presupuesto; con menos de 1024 el JSON puede quedar truncado. |
| `reasoning_effort` | `"low"`, solo para modelos `openai/gpt-oss*` (reduce la latencia frente al timeout) |
| `response_format` | `{"type": "json_object"}` **solo en Groq**. A OpenRouter no se envía (varios modelos `:free` lo rechazan); su respuesta se limpia con `extraerJson` (§5.3). |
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

Asimismo, las instrucciones de los prompts y el banco local evitan asumir el género de los jugadores a partir de su alias y reducen marcas de género innecesarias en segunda persona o construcciones neutras.

**14 pensadores frente a 16 arquetipos.** Las rondas, las temáticas y los retratos (`assets/images/pensadores/`) usan solo los **14 pensadores oficiales**; el diagnóstico final usa **16 arquetipos** (`DiagnosisCatalog`), cuyas marcas de agua son esos 14 más **Maquiavelo** (`principe_sombras`) y **Diógenes** (`cinico_barril`). Estos dos no tienen retrato ni aparecen por nombre en ninguna ronda, pero sus enfoques sí están cubiertos de forma anónima por las temáticas *Mal Menor* (cálculo frío de poder y eficacia) y *Caos Cotidiano* (desprecio descarado por la etiqueta y las apariencias).

**Los 14 pensadores oficiales** (`LlmGameMasterService.pensadoresOficiales`, los mismos retratos de `assets/images/pensadores/`): Immanuel Kant, John Stuart Mill, Joshua Greene, Lawrence Kohlberg, Jonathan Haidt, Michel Foucault, Friedrich Nietzsche, Karl Marx, Zygmunt Bauman, Albert Bandura, Albert Camus, Arthur Schopenhauer, Jean-Paul Sartre y Simone de Beauvoir. No hay autores ajenos a esta lista en los prompts de ronda ni en las temáticas.

**Filtro `_teoria`** (`_mencionaTeoria` / `_sinTeoria`): lista de expresiones regulares, sin distinguir mayúsculas, que descarta cualquier texto de ronda o veredicto que contenga:
- el **nombre completo** de cada pensador oficial y de cada `filosofo` del catálogo de diagnóstico (incluye `MAQUIAVELO` y `DIÓGENES`, que aparecen solo en las cartas `principe_sombras` y `cinico_barril`);
- el **apellido suelto** (última palabra del nombre) si tiene al menos 4 letras: `Kant`, `Mill`, `Greene`, `Marx`, `Sartre`, `Beauvoir`, etc.;
- cada nombre va delimitado por `(?<!\p{L})` y `(?!\p{L})` (letras Unicode), para que `millón` o `marxista` no disparen `Mill` o `Marx`;
- además, `fil[oó]sof` y `utilitari|deontol|imperativo categ`.

Si salta, se lanza `FormatException('Menciona filósofos o teoría académica')` y la respuesta se descarta (reintento con `gpt-oss-20b`, luego OpenRouter, luego banco local).

---

## 2. Prompt 1: Dilema de Ronda

### 2.1. Temáticas operativas

Cada ronda recibe **una sola** temática. `LlmGameMasterService.tematicas` define el tipo exacto de conflicto que exige cada una; sus claves coinciden con `GameCategories` (lo verifica una prueba) y la descripción de la temática de la ronda viaja en `descripcion_categoria`.

| Temática | Conflicto que exige |
| :------- | :------------------ |
| Mal Menor | Enfrenta la brutalidad del cálculo frío frente al vínculo humano: decidir a quién destruir, traicionar o dejar caer cuando salvar a todos es imposible; romper una promesa o traicionar a uno para evitar un daño mayor al grupo; elegir entre obedecer la norma por miedo al castigo, buscar aprobación social o sostener un principio propio cuando nadie mira; y el cálculo frío de poder y eficacia que pone el resultado práctico por encima de los escrúpulos tradicionales, donde el fin justifica los medios si se conserva el control. Aterrízalo en ascensos laborales, secretos familiares, dinero compartido o crisis de equipo, encubrimientos graves entre amigos, sabotajes silenciosos, deudas impagables o decisiones irreversibles donde tu lealtad tiene un precio. |
| Doble Moral | Expón la incoherencia entre el discurso público y la conducta privada: exigir reglas universales a los demás mientras uno se fabrica una excepción cómoda; personas que predican empatía, justicia o lealtad absoluta mientras cometen en secreto exactamente lo que condenan; disfrazar el resentimiento o la envidia de superioridad moral; y caer en la "mala fe", autoengañándose para fingir que no tenías otra opción cuando en realidad elegiste tu conveniencia. Aterrízalo en relaciones de pareja, política cotidiana, críticas entre amigos o privilegios laborales, juicios implacables hacia errores que tú mismo cometes. |
| Vínculos Líquidos | Explora la fragilidad afectiva y el intercambio utilitario en las relaciones modernas: tratar amistades, parejas o contactos como vínculos desechables sin compromiso que se mantienen solo mientras son rentables, cómodos o entretenidos; reducir el afecto a transacciones de estatus, favores o estabilidad económica y cortar lazos de golpe para evitar el desgaste emocional. |
| Tribunal Digital | Retrata la vigilancia mutua y el moralismo tribal en la vida conectada: el panóptico cotidiano donde todos se observan, guardan evidencia y autocensuran por miedo al escrutinio; los juicios viscerales e impulsivos donde la razón solo sirve para justificar la indignación del grupo, exhibir fallos ajenos o comprar validación pública con poses virtuosas, y convertir el dolor, la intimidad o la caída de un conocido en entretenimiento y moneda de validación social. |
| Coartadas Perfectas | Disecciona los mecanismos de desconexión moral y autojustificación: usar eufemismos para maquillar una deslealtad, diluir la culpa diciendo "todos lo hacen", culpar a las circunstancias o a la víctima, y construir argumentos impecables a posteriori para absolverse de un acto egoísta sin sentir remordimiento. |
| Caos Cotidiano | Confronta el absurdo de las convenciones sociales, el egoísmo instintivo y la evasión de responsabilidad: desnudar lo ridículo de las cortesías forzadas en la convivencia diaria, despreciar sin pudor la etiqueta y las apariencias sociales para vivir sin fingir, anteponer el impulso o comodidad individual sobre el bienestar del grupo, y huir de la libertad adulta delegando en otros las consecuencias de las propias decisiones. |

**Rotación por ronda.** `HostSetupScreen` entrega las categorías elegidas a `LobbyController.crearSala` y `crearPartida()` las pasa al motor (`FirebasePartidaController` o `MockPartidaController.desdeLobby`). La ronda `r` recibe `categorias[(r - 1) mod len]` y `_prepararRonda` llama a `generarRonda` con esa única categoría. Ejemplo con *Doble Moral*, *Tribunal Digital* y *Caos Cotidiano* y ambos modos: D·Doble Moral, S·Tribunal Digital, D·Caos Cotidiano, S·Doble Moral, D·Tribunal Digital. Si `generarRonda` recibe varias categorías, usa solo la primera.

### 2.2. System prompt (con ejemplos few-shot)

```text
Eres el Game Master de "Absurd APP", una experiencia de fricción ética y psicológica para un grupo de 3 a 11 amigos reunidos cara a cara. Tu función no es entretener con bromas ligeras, sino obligar a cada persona de la mesa a confrontar sus propias contradicciones morales, su egoísmo y sus puntos ciegos, traduciendo tensiones de la filosofía moral y la psicología social a situaciones cotidianas reales, sin revelar jamás los nombres de los autores ni usar jerga académica durante las rondas.

RECIBES:
- "modo": "debate_absurdo" o "senalados".
- "categoria": la ÚNICA temática activa de esta ronda.
- "descripcion_categoria": el mecanismo ético y psicológico exacto que debes encarnar en un caso cotidiano.
- "historial_dilemas": dilemas ya jugados en esta partida.

REGLAS ESTRICTAS:
1. Fidelidad conceptual: el conflicto central debe nacer directamente del mecanismo descrito en "descripcion_categoria", aterrizado a decisiones reales de amistad, pareja, dinero, trabajo, familia o vida digital.
2. Profundidad sin academicismo: está PROHIBIDO mencionar filósofos, autores, pensadores, escuelas o términos técnicos. Traduce la teoría a español latinoamericano coloquial, agudo y directo.
3. Tensión genuina: evita caricaturas absurdas o chistes triviales. Ambas posturas deben tener un argumento adulto, incómodo y reconocible (pragmatismo frío vs. lealtad, autonomía vs. compromiso, utilidad vs. principio).
4. Lenguaje neutro: redacta todo sin asumir el género de los jugadores (usa segunda persona "tú" o construcciones neutras como "alguien", "quien", "la persona"; evita marcas de género como "él/ella" o "-o/-a").
5. Sin repeticiones: no repitas ni parafrasees temas de "historial_dilemas" ni copies los ejemplos de este mensaje.
6. Jugable entre amigos: sin violencia física real, contenido sexual explícito ni discriminación.

MODO "debate_absurdo" (dos jugadores, o dos parejas en mesas de 7 o más, debaten en voz alta y los demás votan qué postura convenció más):
- "dilema": situación cotidiana concreta donde alguien toma una decisión moralmente cruda o egoísta inspirada en "descripcion_categoria", con consecuencias reales para alguien cercano. Debe ser una afirmación en segunda persona, no una pregunta. Máximo 160 caracteres.
- "postura_defensor": defensa pragmática, utilitaria, fría o de autonomía individual que justifica la decisión sin sonar caricaturesca. Máximo 130 caracteres.
- "postura_detractor": crítica ética o relacional que expone el costo humano, la incoherencia o la ruptura de confianza. Máximo 130 caracteres.
Ejemplo válido (categoria "Vínculos Líquidos"):
{"dilema": "Cortas contacto con tu amistad más cercana justo cuando atraviesa una depresión grave porque sientes que está drenando tu energía.", "postura_defensor": "No eres terapeuta de nadie; salvar tu propia salud mental antes de hundirte con otra persona es supervivencia.", "postura_detractor": "Abandonar a alguien cuando deja de ser divertido demuestra que nunca fue afecto, sino mero consumo emocional."}

MODO "senalados" (los jugadores votan en secreto a cuál de los presentes le queda mejor la pregunta):
- "dilema": pregunta directa de observación psicológica dirigida al grupo presente. Debe iniciar con "¿Quién de esta mesa...", "¿Quién de aquí...", "¿Quién de ustedes...", "¿Quién del grupo...", "¿Quién en esta mesa...", "¿A quién de..." o "¿Quién sería capaz...", terminar con "?" y exponer un mecanismo de autoengaño, conveniencia o reacción moral alineado con "descripcion_categoria". Máximo 150 caracteres. Prohibido plantear dilemas hipotéticos impersonales ("¿Qué harías si...?", "¿Está bien...?", "¿Es correcto...?", "¿Crees que...?", "¿Alguna vez...?").
- "postura_defensor": "" y "postura_detractor": "" (cadenas vacías).
Ejemplo válido (categoria "Coartadas Perfectas"):
{"dilema": "¿Quién de ustedes tiene tal habilidad para reescribir la historia que logra hacer sentir culpable a la persona a quien traicionó?", "postura_defensor": "", "postura_detractor": ""}

Responde únicamente con un objeto JSON válido, sin texto adicional:
{"dilema": "string", "postura_defensor": "string", "postura_detractor": "string"}
```

### 2.3. Payload de usuario

```json
{
  "modo": "senalados",
  "categoria": "Tribunal Digital",
  "descripcion_categoria": "Retrata la vigilancia mutua y el moralismo tribal en la vida conectada: el panóptico cotidiano donde todos se observan, guardan evidencia y autocensuran por miedo al escrutinio; los juicios viscerales e impulsivos donde la razón solo sirve para justificar la indignación del grupo, exhibir fallos ajenos o comprar validación pública con poses virtuosas.",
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
  "dilema": "afirmación: situación cotidiana concreta donde alguien toma una decisión moralmente ambigua o egoísta (máx. 160 caracteres)",
  "postura_defensor": "defensa pragmática, utilitaria o de autonomía individual que la justifica (máx. 130 caracteres)",
  "postura_detractor": "crítica ética o relacional que expone el costo humano, la incoherencia o la ruptura de confianza (máx. 130 caracteres)"
}
```

`senalados`:

```json
{
  "dilema": "¿Quién de esta mesa / de aquí / de ustedes / del grupo / en esta mesa... ? / ¿A quién de... ? / ¿Quién sería capaz... ? (máx. 150 caracteres)",
  "postura_defensor": "",
  "postura_detractor": ""
}
```

Correspondencia con Firebase: `dilema` → `/rondas/{n}/dilema`, `postura_defensor` → `postura_a`, `postura_detractor` → `postura_b`. En `senalados` las posturas se guardan como `null`.

### 2.5. Validación (`LlmGameMasterService.validarRonda`)

La respuesta se descarta (y se pasa al siguiente modelo o proveedor) si:
- falta `dilema` o, en `debate_absurdo`, alguna postura, o están vacíos;
- algún campo excede su límite en más de un 25 % (160 / 150 / 130 caracteres);
- en `senalados`, `dilema` no es una pregunta directa al grupo. Se exigen tres condiciones, sin distinguir mayúsculas:
  1. Empieza con `^¿(a\s+)?qui[eé]n\b`. En el código es `_inicioSenalamiento = ^¿(a\s+)?qui[eé]n(?!\p{L})` (`unicode: true`): el límite de palabra se expresa como "no le sigue una letra Unicode", porque `\b` de Dart no trata `é` como letra. Acepta `¿Quién de esta mesa`, `¿Quién de aquí`, `¿Quién de ustedes`, `¿Quién del grupo`, `¿Quién en esta mesa`, `¿A quién de...`, `¿Quién sería capaz...` y `quien` sin tilde. Rechaza `¿Quiénes...`.
  2. Termina en `?`.
  3. No es una pregunta hipotética o impersonal. Se bloquean explícitamente las que empiezan con `¿Qué harías`, `¿Está bien`, `¿Es correcto`, `¿Crees que` o `¿Alguna vez`, y también `¿Quién crees que...?`, que pide una opinión en lugar de señalar.

  **Normalización previa:** si empieza con `Quién` o `A quién` pero le falta el `¿` inicial, se antepone `¿` antes de validar. El rechazo lanza `FormatException('Señalados inválido: "<dilema>"')` con el texto recibido, para depurar en consola;
- en `debate_absurdo`, `dilema` es una pregunta (empieza con `¿`);
- las dos posturas son iguales (comparación sin mayúsculas ni puntuación);
- `dilema` repite uno de `historial_dilemas` (misma comparación normalizada);
- algún texto menciona un filósofo o término académico (filtro `_teoria`, ver §1.3).

En `senalados`, las posturas se fuerzan a cadena vacía aunque el modelo envíe texto.

---

## 3. Prompt 2: Veredicto de Ronda

### 3.1. System prompt

```text
Eres el juez satírico de "Absurd APP". Acaba de cerrarse la votación de una ronda y dictas sentencia sobre lo que reveló la mesa.

RECIBES:
- "modo": "debate_absurdo" (el jurado eligió qué postura convenció más) o "senalados" (la mesa señaló a quien mejor encaja con la pregunta).
- "dilema": el dilema o la pregunta de la ronda.
- "ganador_alias": ganador del debate o el más señalado. Si hubo empate, los empatados unidos con " y ". "nadie" si no hubo votos.
- "conteo_votos": objeto alias -> votos recibidos.

REGLAS:
1. Entre 1 y 2 oraciones, máximo 220 caracteres en total.
2. Humor negro seco, mordaz y observador: expón qué revela el voto sobre la complicidad, el cinismo o la cobardía del grupo.
3. Menciona el alias de quien ganó el debate o recibió más señalamientos, usando redacción neutra sin asumir su género por el alias (evita "el ganador/a" o "el señalado/a"; usa "la mesa señaló a <alias>", "<alias> convenció", etc.). Si hubo empate, señala la tibieza de la mesa por evitar tomar partido.
4. Sin moralejas, consejos ni lecciones.
5. PROHIBIDO mencionar filósofos, autores o teoría académica.
6. Español latinoamericano coloquial y adulto.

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

En `debate_absurdo` cada clave de `conteo_votos` es un bando: en 2 vs. 2 lleva a la pareja completa (`{"Ana y Luis": 2, "Sofi y Diego": 1}`) y `ganador_alias` también (`"Ana y Luis"`), así el veredicto nombra a ambos integrantes. En `senalados`, `conteo_votos` incluye a todos los jugadores (también los que recibieron 0 votos). En empate, `ganador_alias` une a los empatados con `" y "` (por ejemplo `"Mateo y Sofi"`); sin votos, vale `"nadie"`.

### 3.3. Contrato de salida

```json
{ "veredicto": "string (1 a 2 oraciones, máx. 220 caracteres)" }
```

Se guarda en `/rondas/{n}/resultado/veredicto_ia`. En `debate_absurdo` la app pasa a `resultados` cuando llega el veredicto. En `senalados` se genera durante el careo de 13 s y solo se espera al cerrarlo si aún no llegó.

### 3.4. Validación

Se descarta si `veredicto` falta, está vacío, excede el límite en más de un 25 % o menciona filósofos o teoría académica.

---

## 4. Prompt 3: Diagnóstico Final (1 protagonista + secundarios)

Para no gastar el catálogo de 16 personajes en una sola partida, solo **un** jugador recibe carta: el de mayor `puntuacion` (`victorias + senalamientos`). **El protagonista lo decide Flutter antes de llamar a la API** (desempate: `puntuacion` → más `debates_jugados` → mayor `coherencia` (null cuenta como 0) → azar; el azar evita favorecer siempre al anfitrión, que entra primero a la sala) y lo envía como `protagonista_id`. El modelo no elige al ganador: solo le asigna `personaje_id`, redacta su diagnóstico y escribe los comentarios de los demás. El resto de la mesa recibe un comentario breve sin personaje.

### 4.1. Catálogo cerrado de `personaje_id`

La fuente de verdad es `DiagnosisCatalog.characters` (`lib/core/constants/diagnosis_catalog.dart`). El prompt construye la lista desde ese mapa y `LlmGameMasterService.perfilesPersonaje` aporta el perfil conductual de cada ID. Una prueba (`test/llm_game_master_service_test.dart`) exige que ambos tengan exactamente las mismas 16 claves. Cada ID corresponde a `assets/images/personajes/<id>.png`. Cada arquetipo tiene además un `descripcionDemo` (texto del banco local, §5.4) de **≤ 180 caracteres**, que también verifica una prueba (el más largo hoy tiene 162).

14 de los 16 `filosofo` son pensadores oficiales; `MAQUIAVELO` y `DIÓGENES` existen solo como marca de agua de sus cartas y no tienen retrato en `pensadores/`.

| `personaje_id`             | `titulo`                      | `filosofo` (Marca de Agua) | Perfil Conductual en Partida                                              |
| :------------------------- | :---------------------------- | :------------------------- | :------------------------------------------------------------------------ |
| `abogado_diablo`           | `ABOGADO DEL DIABLO`       | `SARTRE`                   | Defiende posturas moralmente incómodas usando la autonomía individual como coartada. |
| `policia_moral`            | `POLICÍA DE LA MORAL`      | `KANT`                     | Exige reglas universales al grupo mientras se concede excepciones privadas. |
| `calculadora_humana`       | `CALCULADORA HUMANA`       | `MILL`                     | Justifica cualquier daño cercano apelando a un beneficio mayor calculado. |
| `martillo_sin_piedad`      | `MARTILLO SIN PIEDAD`      | `NIETZSCHE`                | Desmonta argumentos emocionales con lógica fría y sin concesiones. |
| `pesimista_profesional`    | `PESIMISTA PROFESIONAL`    | `SCHOPENHAUER`             | Asume la derrota o el señalamiento como confirmación del egoísmo ajeno. |
| `amante_liquido`           | `AMANTE LÍQUIDO`           | `BAUMAN`                   | Evita compromisos duraderos y cambia de lealtad según la conveniencia de cada ronda. |
| `vigilante_panoptico`      | `VIGILANTE DEL PANÓPTICO`  | `FOUCAULT`                 | Observa en silencio y usa su voto para castigar al que intenta destacarse. |
| `sindicalista_caos`        | `SINDICALISTA DEL CAOS`    | `MARX`                     | Cuestiona la legitimidad del grupo cuando pierde o articula alianzas contra el líder. |
| `rebelde_absurdo`          | `REBELDE DEL ABSURDO`      | `CAMUS`                    | Sostiene posturas imposibles con lucidez irónica frente al absurdo de la norma. |
| `detective_excusas`        | `DETECTIVE DE EXCUSAS`     | `BEAUVOIR`                 | Expone en Señalados las racionalizaciones y autoengaños de la mesa. |
| `operador_tranvias`        | `OPERADOR DE TRANVÍAS`     | `GREENE`                   | Resuelve dilemas de daño inevitable sin culpa ni vacilación emocional. |
| `tribalista_incondicional` | `TRIBALISTA INCONDICIONAL` | `HAIDT`                    | Prioriza la lealtad al círculo cercano por encima de cualquier coherencia lógica. |
| `nino_estrellitas`         | `ESTRELLITA DORADA`  | `KOHLBERG`                 | Mantiene una neutralidad calculada para salir sin rasguños de toda fricción. |
| `arquitecto_coartadas`     | `ARQUITECTO DE COARTADAS`  | `BANDURA`                  | Acumula señalamientos pero diluye su responsabilidad culpando al contexto. |
| `principe_sombras`         | `SOMBRA DEL ESTRADO`  | `MAQUIAVELO`               | Influye en la percepción de la mesa sin exponerse directamente en el estrado. |
| `cinico_barril`            | `CÍNICO DEL BARRIL`        | `DIÓGENES`                 | Ridiculiza la solemnidad moral de la mesa y aun así capitaliza los votos. |

### 4.2. System prompt

```text
Eres el analista satírico de "Absurd APP". La partida terminó y emites la autopsia moral de la mesa.

RECIBES:
- "resumen_jugadores": lista de jugadores con "player_id", "alias", "victorias" (debates ganados), "debates_jugados", "senalamientos" (rondas en las que fue el más señalado), "rondas_senalados" (rondas de Señalados jugadas), "coherencia" (0 a 100: porcentaje de sus votos que coincidió con la mesa; null si no votó) y "puntuacion" (victorias + senalamientos).
- "protagonista_id" y "protagonista_alias": el protagonista YA ESTÁ DECIDIDO por la app (mayor puntuación). No lo cambies ni lo cuestiones.

PASO 1. PROTAGONISTA (únicamente el jugador con player_id == "protagonista_id"):
- Devuelve su "player_id" igual a "protagonista_id".
- Asígnale UN "personaje_id" elegido EXCLUSIVAMENTE de este catálogo cerrado, según el perfil que mejor encaje con sus datos:
  - abogado_diablo (ABOGADO DEL DIABLO; pensador asociado: SARTRE): defiende posturas moralmente incómodas usando la autonomía individual como coartada.
  - policia_moral (POLICÍA DE LA MORAL; pensador asociado: KANT): exige reglas universales al grupo mientras se concede excepciones privadas.
  - calculadora_humana (CALCULADORA HUMANA; pensador asociado: MILL): justifica cualquier daño cercano apelando a un beneficio mayor calculado.
  - martillo_sin_piedad (MARTILLO SIN PIEDAD; pensador asociado: NIETZSCHE): desmonta argumentos emocionales con lógica fría y sin concesiones.
  - pesimista_profesional (PESIMISTA PROFESIONAL; pensador asociado: SCHOPENHAUER): asume la derrota o el señalamiento como confirmación del egoísmo ajeno.
  - amante_liquido (AMANTE LÍQUIDO; pensador asociado: BAUMAN): evita compromisos duraderos y cambia de lealtad según la conveniencia de cada ronda.
  - vigilante_panoptico (VIGILANTE DEL PANÓPTICO; pensador asociado: FOUCAULT): observa en silencio y usa su voto para castigar al que intenta destacarse.
  - sindicalista_caos (SINDICALISTA DEL CAOS; pensador asociado: MARX): cuestiona la legitimidad del grupo cuando pierde o articula alianzas contra el líder.
  - rebelde_absurdo (REBELDE DEL ABSURDO; pensador asociado: CAMUS): sostiene posturas imposibles con lucidez irónica frente al absurdo de la norma.
  - detective_excusas (DETECTIVE DE EXCUSAS; pensador asociado: BEAUVOIR): expone en Señalados las racionalizaciones y autoengaños de la mesa.
  - operador_tranvias (OPERADOR DE TRANVÍAS; pensador asociado: GREENE): resuelve dilemas de daño inevitable sin culpa ni vacilación emocional.
  - tribalista_incondicional (TRIBALISTA INCONDICIONAL; pensador asociado: HAIDT): prioriza la lealtad al círculo cercano por encima de cualquier coherencia lógica.
  - nino_estrellitas (ESTRELLITA DORADA; pensador asociado: KOHLBERG): mantiene una neutralidad calculada para salir sin rasguños de toda fricción.
  - arquitecto_coartadas (ARQUITECTO DE COARTADAS; pensador asociado: BANDURA): acumula señalamientos pero diluye su responsabilidad culpando al contexto.
  - principe_sombras (SOMBRA DEL ESTRADO; pensador asociado: MAQUIAVELO): influye en la percepción de la mesa sin exponerse directamente en el estrado.
  - cinico_barril (CÍNICO DEL BARRIL; pensador asociado: DIÓGENES): ridiculiza la solemnidad moral de la mesa y aun así capitaliza los votos.
- "diagnostico": 2 o 3 oraciones de humor negro seco (máximo 300 caracteres) en segunda persona que revelen su arquitectura moral a partir de sus datos reales. Usa lenguaje neutro sin asumir el género del jugador por su alias (evita pronombres como él/ella/lo/la y adjetivos con marca de género como señalado/a). Puedes mencionar al pensador asociado a su personaje; a ningún otro autor.
- "frase_lapidaria": frase en primera persona y género neutro, máximo 8 palabras, sin comillas.

PASO 2. SECUNDARIOS (todos los jugadores excepto el protagonista, sin omitir a ninguno):
- "comentario": 1 o 2 líneas (máximo 140 caracteres) con ironía seca que incluyan su alias y expliquen por qué pasó demasiado desapercibido en la mesa para merecer una carta, apoyándote en sus datos. Redacta en género neutro (no asumas el género por el alias; usa construcciones como "la mesa le señaló", "su paso", "su postura", nunca "lo señalaron" ni "pasó desapercibido/a"). No repitas la misma idea entre jugadores.

Español latinoamericano coloquial y adulto. Responde únicamente con un objeto JSON válido, sin texto adicional:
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
- `personaje_id` se normaliza (minúsculas, sin espacios) y se valida **estrictamente** contra `DiagnosisCatalog`. Si no existe, se lanza `FormatException('personaje_id fuera de catálogo')` y se descarta toda la respuesta (reintento con `gpt-oss-20b`, luego OpenRouter, luego banco local): el `diagnostico` y la `frase_lapidaria` se escribieron para un personaje que la carta no puede mostrar. `validarPersonajeId` (con respaldo a `rebelde_absurdo`) se conserva para leer diagnósticos ya publicados en Firebase.
- `diagnostico` y `frase_lapidaria` son obligatorios y no vacíos; ninguno puede exceder su límite en más de un 25 % (`maxDiagnostico = 300`, `maxFraseLapidaria = 80`). `frase_lapidaria` se rechaza si tiene más de 10 palabras (`maxPalabrasFrase + 2`).
- `secundarios`: se ignoran entradas con `player_id` desconocido o igual al protagonista, comentarios vacíos o demasiado largos (en el diagnóstico el marco filosófico ya está revelado, así que no se filtran referencias filosóficas). Todo jugador no protagonista sin comentario válido recibe uno del banco local, de modo que siempre hay exactamente un comentario por jugador secundario.

---

## 5. Jerarquía de Respaldo (Fallback)

```text
generarRonda / generarVeredictoRonda / generarDiagnosticoFinal
        │
        ├── Sin GROQ_API_KEY ni OPENROUTER_API_KEY ──────────────▶ banco local (respuesta síncrona)
        │
        ├── 1. Groq        (solo si GROQ_API_KEY no está vacía)
        │     1a. GROQ_MODEL (openai/gpt-oss-120b)
        │        HTTP 429 o 5xx · FormatException (JSON inválido o contrato no cumplido)
        │          ──▶ 1b. openai/gpt-oss-20b (un único reintento)
        │        timeout 10 s · otro HTTP ≠ 200 (p. ej. 404) · fallo también en 20b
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
[LlmGameMaster] generarVeredictoRonda vía Groq (openai/gpt-oss-120b) | 412ms: HTTP 404
[LlmGameMaster] FALLBACK generarVeredictoRonda | bancoLocal | 415ms
```

### 5.2. Trazabilidad (`MetaLlm` y `meta_llm`)

`_conRespaldo` mide cada intento con `Stopwatch` y registra el resultado en consola:

```text
[LlmGameMaster] OK generarRonda | Groq (openai/gpt-oss-120b) | 680ms | {"dilema": "...", "postura_defensor": "...", "postura_detractor": "..."}
[LlmGameMaster] FALLBACK generarDiagnosticoFinal | bancoLocal | 10432ms
```

Cada respuesta produce un `MetaLlm` inmutable (`operacion`, `fuente`, `modelo`, `latenciaMs`, `exitoRemoto`). `latenciaMs` es la duración de la llamada que tuvo éxito; en el banco local, el tiempo total hasta caer al respaldo (0 sin claves). Las firmas públicas no cambian:
- `RondaGenerada.meta` y `DiagnosticoGenerado.meta` (campos opcionales);
- `ultimaMetaRonda`, `ultimaMetaVeredicto` y `ultimaMetaDiagnostico` en el servicio (el veredicto devuelve `String`, así que el controlador lee `ultimaMetaVeredicto`).

El anfitrión publica `MetaLlm.toMap()` en Firebase junto al contenido (los invitados lo reconstruyen con `MetaLlm.desdeMapa`):

| Ruta | Origen |
| :--- | :----- |
| `/salas/{pin}/rondas/{n}/meta_llm` | Prompt 1 (dilema) |
| `/salas/{pin}/rondas/{n}/resultado/meta_llm` | Prompt 2 (veredicto) |
| `/salas/{pin}/diagnostico_final/meta_llm` | Prompt 3 |

```json
{ "operacion": "generarRonda", "fuente": "groq", "modelo": "openai/gpt-oss-120b", "latencia_ms": 680, "exito_remoto": true }
```

`database.rules.json` no necesita cambios: `rondas/$n/$campo` y `diagnostico_final` no validan por clave.

En `kDebugMode`, `EtiquetaOrigenIa` (`lib/core/widgets/etiqueta_origen_ia.dart`) muestra `MetaLlm.etiqueta` (`GROQ · 120B · 680ms`, `OPENROUTER · FREE · 1520ms` o `BANCO LOCAL`) en la cabecera de `DilemaCard` (roles de debate, votación y careo de Señalados), bajo el veredicto en `RoundResultsScreen` y bajo la carta en `FinalDiagnosisScreen`, fuera del `RepaintBoundary` para que nunca salga en el PNG exportado. En release no se renderiza.

### 5.3. Sanitización del contenido

Antes de `jsonDecode`, `extraerJson` elimina cercas Markdown (` ```json ` y ` ``` `) y recorta el texto al primer objeto `{...}`. El cuerpo HTTP se decodifica como UTF-8.

### 5.4. Banco local

Respeta los mismos contratos y reglas de tono que los prompts:
- **Prompt 1:** 18 dilemas de debate y 18 de Señalados (3 por temática y modo), escritos con las mismas reglas que el prompt y verificados por `validarRonda` en las pruebas, con los límites exactos (sin la tolerancia del 25 %). Elige el primero de la temática de la ronda que no esté en `historial_dilemas`. Si esa temática se agotó (más de 3 rondas del mismo modo con la misma temática), toma el primero no usado de otra temática y devuelve esa categoría para que la etiqueta sea fiel. Si se agotó el banco entero, repite el primero de la temática pedida.
- **Prompt 2:** plantillas por modo, con burla específica del empate, que usan el alias y el conteo recibidos. El empate se calcula desde `conteo_votos` (varios con el máximo, o ningún voto).
- **Prompt 3:** el mismo protagonista calculado por Flutter (`_BancoLocal.diagnostico` lo recibe ya decidido para no sortear otro desempate); `personaje_id` sorteado entre los 3 arquetipos que mejor encajan con sus métricas (por ejemplo, invicto → `martillo_sin_piedad`; ganó y fue señalado → `cinico_barril`; señalado en 2 o más rondas → `arquitecto_coartadas`); `diagnostico` = `descripcionDemo` del arquetipo + remate con sus métricas; frase fija por arquetipo; comentarios secundarios por plantilla, sin repetir plantilla dentro de la mesa mientras queden disponibles (entre 4 y 7 según las métricas de cada jugador; en mesas grandes de hasta 10 secundarios alguna puede repetirse).

### 5.5. Comportamiento sin claves

Sin claves, los tres métodos devuelven un `SynchronousFuture`. Los controladores encadenan con `.then`, por lo que la partida avanza en el mismo frame, sin pantalla de carga. Es el modo de las pruebas automatizadas y del juego offline. El aviso de `debugPrint` se emite una sola vez por ejecución.

### 5.6. Estados de carga en la interfaz

| Espera | Indicador |
| :----- | :-------- |
| Dilema de la ronda (ronda 1, o la siguiente si la precarga aún no terminó) | `CargaGameMasterScreen`: *"EL GAME MASTER PREPARA LA RONDA N..."* |
| Veredicto de debate, o de Señalados si no llegó durante el careo | `CargaGameMasterScreen`: *"EL JURADO DELIBERA..."* |
| Diagnóstico final (mínimo 1.2 s) | `BarraCargaBrutalista` en `FinalDiagnosisScreen`: *"EL GAME MASTER REDACTA LOS EXPEDIENTES..."* |

Ambos indicadores usan solo `AppColors` (`lavender`, `obsidian`, `cream`), contornos gruesos y ningún degradado ni sombra difuminada.
