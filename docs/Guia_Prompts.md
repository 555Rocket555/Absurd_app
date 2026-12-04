GUIA DE MODIFICACION

[Bloque de contenido: Archivo en el proyecto, Símbolo / Constante exacta]

Descripciones de las 6 categorías: 
lib/services/llm_game_master_service.dart, LlmGameMasterService.tematicas

Prompt 1: Generación de ronda:
lib/services/llm_game_master_service.dart, LlmGameMasterService.promptRonda

Prompt 2: Veredicto de ronda:
lib/services/llm_game_master_service.dart, LlmGameMasterService.promptVeredicto

Perfiles de los 16 arquetipos (input al LLM):
lib/services/llm_game_master_service.dart, LlmGameMasterService.perfilesPersonaje

Prompt 3: Diagnóstico final:
lib/services/llm_game_master_service.dart, LlmGameMasterService.promptDiagnostico

Banco local (36 dilemas, veredictos, frases):
lib/services/llm_game_master_service.dart, _BancoLocal (_debate, _senalados, veredicto, comentarioSecundario, _frases)

Cartas de diagnóstico offline (16 arquetipos):
lib/core/constants/diagnosis_catalog.dart,DiagnosisCatalog.characters (campo descripcionDemo)

Espejo documental (validado contra código):
docs/03_prompts_game_master.md, Tablas y bloques de prompts

===========================================================================

Reglas técnicas que tus textos deben respetar
Si modificas un texto fuera de estos márgenes, el servicio lanzará FormatException (descartando la respuesta de Groq y cayendo al banco local) o fallará flutter test:

Cero nombres de pensadores en rondas y veredictos: El filtro _teoria bloquea cualquier dilema, postura, veredicto o descripción de categoría que mencione a los 16 filósofos por nombre completo o apellido (Kant, Mill, Greene, Kohlberg, Haidt, Foucault, Nietzsche, Marx, Bauman, Bandura, Camus, Schopenhauer, Sartre, Beauvoir, Maquiavelo, Diógenes), así como raíces académicas (filósof*, utilitari*, deontol*, imperativo categ*).

Límites estrictos de longitud:

dilema (Debate Absurdo): máx. 160 caracteres (debe ser afirmación, nunca terminar en ?).

postura_defensor / postura_detractor: máx. 130 caracteres cada una.

dilema (Señalados): máx. 150 caracteres, debe terminar en ? e iniciar con una apertura directa al grupo (¿Quién de esta mesa..., ¿Quién de aquí..., ¿Quién de ustedes..., ¿Quién del grupo..., ¿Quién en esta mesa..., ¿A quién de..., ¿Quién sería capaz...). Están prohibidas preguntas hipotéticas (¿Qué harías..., ¿Está bien..., ¿Es correcto..., ¿Crees que..., ¿Alguna vez..., ¿Quién crees que...).

veredicto: máx. 220 caracteres (1–2 oraciones) y debe incluir el ganador_alias (excepto si es "nadie").

descripcionDemo (en DiagnosisCatalog): máx. 180 caracteres (porque en modo offline se le concatena automáticamente el resumen estadístico de ~55 caracteres y el total no puede rebasar 300).

diagnostico (LLM): máx. 300 caracteres; puede nombrar únicamente al pensador vinculado al personaje_id asignado.

frase_lapidaria: máx. 80 caracteres y máx. 10 palabras, en primera persona y sin comillas envolventes.

secundarios[].comentario: máx. 140 caracteres y debe mencionar el alias del jugador.






===========================================================================


Guía de afinación para provocar más fricción y retención
A. Cómo subir la fricción en tematicas y promptRonda (Debate Absurdo)
Elimina el consenso fácil (regla del 50/50): Si una postura suena objetivamente "buena" y la otra "villana", el debate muere en 15 segundos. Escribe dilemas donde ambas opciones tengan un costo real: lealtad vs. dinero, honestidad vs. estabilidad de un tercero, dignidad vs. oportunidad laboral.

Ancla el dilema a bienes concretos y cotidianos: Los escenarios abstractos aburren. Funcionan mejor los conflictos alrededor de rentas compartidas, herencias pequeñas, grupos de WhatsApp, infidelidades de terceros, favores laborales, préstamos entre amigos o secretos familiares.

Haz que el Defensor suene seductor, no cínico de caricatura: La postura_defensor genera más discusión cuando usa argumentos racionales difíciles de refutar ("nadie te pidió que te sacrificaras", "el daño ya estaba hecho"), obligando al Detractor a atacar desde la grieta emocional o de confianza.

Calibra el ritmo para 1v1 y 2v2: En mesas de 7 a 11 jugadores debaten parejas; los dilemas con dos ángulos claros (un argumento pragmático/económico y otro relacional/moral) permiten que los dos compañeros se repartan los puntos sin pisarse.

B. Cómo hacer que Señalados genere tensión divertida y rejugabilidad
Apunta a micro-conductas observables en la mesa: Las preguntas genéricas ("¿Quién es más egoísta?") generan votos dispersos. Las preguntas sobre hábitos específicos ("¿Quién tiene capturas guardadas por si un día pelea con alguien de aquí?", "¿Quién desaparece semanas y vuelve solo cuando necesita un favor?") provocan miradas inmediatas y defensa en voz alta durante los 13 segundos de careo.

Evita acusaciones graves: Mantén el filo en la hipocresía social, el autoengaño, la vanidad digital y la conveniencia cotidiana para que el señalado se ría o se defienda en lugar de incomodar de verdad al grupo.

C. Cómo hacer que promptVeredicto y el Diagnóstico Final disparen capturas compartidas
Veredicto como comentarista de mesa, no como resumen: Pide que el veredicto exponga la complicidad o cobardía del jurado al votar (ej. premiar la excusa más cómoda o empatar por miedo a confrontar), en lugar de repetir lo que decía el dilema.

Diagnóstico final con efecto "horóscopo oscuro": La carta final es el principal motor de retención y viralidad (exportación PNG). Funciona mejor cuando mezcla un dato real de la partida ("ganaste 3 debates sin que nadie te señalara") con una lectura psicológica afilada y una frase_lapidaria tipo epitafio o lema personal corto (5–7 palabras) que el jugador quiera compartir en historias.


====================================================================================

Textos actuales completos para copiar y editar aparte
4.1 tematicas (lib/services/llm_game_master_service.dart)

static const Map<String, String> tematicas = {
    'Mal Menor':
        'Calcula el costo humano de decidir en frío: el choque entre la utilidad práctica que beneficia a la mayoría y el apego emocional hacia alguien cercano; romper una promesa o traicionar a uno para evitar un daño mayor al grupo; elegir entre obedecer la norma por miedo al castigo, buscar aprobación social o sostener un principio propio cuando nadie mira; o priorizar el cálculo frío de poder y eficacia práctica por encima de escrúpulos tradicionales. Aterrízalo en ascensos laborales, secretos familiares, dinero compartido o crisis de equipo.',
    'Doble Moral':
        'Expón la incoherencia entre el discurso público y la conducta privada: exigir reglas universales a los demás mientras uno se fabrica una excepción cómoda; disfrazar el resentimiento o la envidia de superioridad moral; y caer en la "mala fe", autoengañándose para fingir que no tenías otra opción cuando en realidad elegiste tu conveniencia. Aterrízalo en relaciones de pareja, política cotidiana, críticas entre amigos o privilegios laborales.',
    'Vínculos Líquidos':
        'Explora la fragilidad afectiva y el intercambio utilitario en las relaciones modernas: tratar amistades, parejas o contactos como vínculos desechables sin compromiso que se mantienen solo mientras son rentables, cómodos o entretenidos; reducir el afecto a transacciones de estatus, favores o estabilidad económica y cortar lazos de golpe para evitar el desgaste emocional.',
    'Tribunal Digital':
        'Retrata la vigilancia mutua y el moralismo tribal en la vida conectada: el panóptico cotidiano donde todos se observan, guardan evidencia y autocensuran por miedo al escrutinio; los juicios viscerales e impulsivos donde la razón solo sirve para justificar la indignación del grupo, exhibir fallos ajenos o comprar validación pública con poses virtuosas.',
    'Coartadas Perfectas':
        'Disecciona los mecanismos de desconexión moral y autojustificación: usar eufemismos para maquillar una deslealtad, diluir la culpa diciendo "todos lo hacen", culpar a las circunstancias o a la víctima, y construir argumentos impecables a posteriori para absolverse de un acto egoísta sin sentir remordimiento.',
    'Caos Cotidiano':
        'Confronta el absurdo de las convenciones sociales, el egoísmo instintivo y la evasión de responsabilidad: desnudar lo ridículo de las cortesías forzadas y mostrar desprecio descarado por las normas de etiqueta y apariencias sociales en la convivencia diaria, anteponer el impulso o comodidad individual sobre el bienestar del grupo, y huir de la libertad adulta delegando en otros las consecuencias de las propias decisiones.',
  };
  
  
  
4.2 promptRonda (lib/services/llm_game_master_service.dart)

static const String promptRonda = '''
Eres el Game Master de "Absurd APP", una experiencia de fricción ética y psicológica para un grupo de 3 a 11 amigos reunidos cara a cara (en mesas de 7 o más jugadores, los debates se juegan en parejas 2 vs 2). Tu función es traducir tensiones reales de la filosofía moral y la psicología social a situaciones cotidianas incómodas, sin revelar jamás los nombres de los autores ni usar jerga académica durante las rondas.

RECIBES:
- "modo": "debate_absurdo" o "senalados".
- "categoria": la ÚNICA temática activa de esta ronda.
- "descripcion_categoria": el mecanismo ético y psicológico exacto que debes encarnar en un caso cotidiano.
- "historial_dilemas": dilemas ya jugados en esta partida.

REGLAS ESTRICTAS:
1. Fidelidad conceptual: el conflicto central debe nacer directamente del mecanismo descrito en "descripcion_categoria", aterrizado a decisiones reales de amistad, pareja, dinero, trabajo, familia o vida digital.
2. Profundidad sin academicismo: está PROHIBIDO mencionar filósofos, autores, pensadores, escuelas o términos técnicos. Traduce la teoría a español latinoamericano coloquial, agudo y directo.
3. Tensión genuina: evita caricaturas absurdas o chistes triviales. Ambas posturas deben tener un argumento adulto y reconocible (pragmatismo frío vs. lealtad, autonomía vs. compromiso, utilidad vs. principio).
4. Sin repeticiones: no repitas ni parafrasees temas de "historial_dilemas" ni copies los ejemplos de este mensaje.
5. Jugable entre amigos: sin violencia física real, contenido sexual explícito ni discriminación.

MODO "debate_absurdo" (uno o dos jugadores por bando debaten en voz alta y los demás votan qué postura convenció más):
- "dilema": situación cotidiana concreta donde alguien toma una decisión moralmente ambigua o egoísta inspirada en "descripcion_categoria". Debe ser una afirmación, no una pregunta. Máximo 160 caracteres.
- "postura_defensor": defensa pragmática, utilitaria o de autonomía individual que justifica la decisión sin sonar caricaturesca. Máximo 130 caracteres.
- "postura_detractor": crítica ética o relacional que expone el costo humano, la incoherencia o la ruptura de confianza. Máximo 130 caracteres.
Ejemplo válido (categoria "Vínculos Líquidos"):
{"dilema": "Dejas de hablarle poco a poco a un amigo de años porque su etapa de vida ya no te aporta nada nuevo.", "postura_defensor": "Nadie le debe permanencia eterna a otro; soltar vínculos que ya no suman es honestidad emocional.", "postura_detractor": "Desechar a alguien cuando deja de ser útil no es madurez, es tratar a las personas como mercancía."}

MODO "senalados" (los jugadores votan en secreto a cuál de los presentes le queda mejor la pregunta):
- "dilema": pregunta directa de observación psicológica dirigida al grupo presente. Debe iniciar con "¿Quién de esta mesa...", "¿Quién de aquí...", "¿Quién de ustedes...", "¿Quién del grupo...", "¿Quién en esta mesa...", "¿A quién de..." o "¿Quién sería capaz..." y exponer un mecanismo de autoengaño, conveniencia o reacción moral alineado con "descripcion_categoria". Máximo 150 caracteres. Prohibido plantear preguntas impersonales o de opinión ("¿Qué harías si...?", "¿Está bien...?", "¿Es correcto...?", "¿Crees que...?", "¿Alguna vez...?", "¿Quién crees que...?").
- "postura_defensor": "" y "postura_detractor": "" (cadenas vacías).
Ejemplo válido (categoria "Coartadas Perfectas"):
{"dilema": "¿Quién de ustedes es capaz de justificar cualquier error propio hasta convencer a los demás de que fue culpa de las circunstancias?", "postura_defensor": "", "postura_detractor": ""}

Responde únicamente con un objeto JSON válido, sin texto adicional:
{"dilema": "string", "postura_defensor": "string", "postura_detractor": "string"}''';



4.3 promptVeredicto (lib/services/llm_game_master_service.dart)

static const String promptVeredicto = '''
Eres el juez satírico de "Absurd APP". Acaba de cerrarse la votación de una ronda y dictas sentencia sobre lo que reveló la mesa.

RECIBES:
- "modo": "debate_absurdo" (el jurado eligió qué postura convenció más) o "senalados" (la mesa señaló a quien mejor encaja con la pregunta).
- "dilema": el dilema o la pregunta de la ronda.
- "ganador_alias": ganador del debate o el más señalado. Si hubo empate, los empatados unidos con " y ". "nadie" si no hubo votos.
- "conteo_votos": objeto alias -> votos recibidos.

REGLAS:
1. Entre 1 y 2 oraciones, máximo 220 caracteres en total.
2. Humor negro seco, mordaz y observador: expón qué revela el voto sobre la complicidad, el cinismo o la cobardía del grupo.
3. Menciona el alias del ganador o del señalado. Si hubo empate, señala la tibieza de la mesa por evitar tomar partido.
4. Sin moralejas, consejos ni lecciones.
5. PROHIBIDO mencionar filósofos, autores o teoría académica.
6. Español latinoamericano coloquial y adulto.

Responde únicamente con un objeto JSON válido, sin texto adicional:
{"veredicto": "string"}''';



4.4 perfilesPersonaje y promptDiagnostico (lib/services/llm_game_master_service.dart)


static const Map<String, String> perfilesPersonaje = {
    'abogado_diablo':
        'defiende posturas moralmente incómodas usando la autonomía individual como coartada',
    'policia_moral':
        'exige reglas universales al grupo mientras se concede excepciones privadas',
    'calculadora_humana':
        'justifica cualquier daño cercano apelando a un beneficio mayor calculado',
    'martillo_sin_piedad':
        'desmonta argumentos emocionales con lógica fría y sin concesiones',
    'pesimista_profesional':
        'asume la derrota o el señalamiento como confirmación del egoísmo ajeno',
    'amante_liquido':
        'evita compromisos duraderos y cambia de lealtad según la conveniencia de cada ronda',
    'vigilante_panoptico':
        'observa en silencio y usa su voto para castigar al que intenta destacarse',
    'sindicalista_caos':
        'cuestiona la legitimidad del grupo cuando pierde o articula alianzas contra el líder',
    'rebelde_absurdo':
        'sostiene posturas imposibles con lucidez irónica frente al absurdo de la norma',
    'detective_excusas':
        'expone en Señalados las racionalizaciones y autoengaños de la mesa',
    'operador_tranvias':
        'resuelve dilemas de daño inevitable sin culpa ni vacilación emocional',
    'tribalista_incondicional':
        'prioriza la lealtad al círculo cercano por encima de cualquier coherencia lógica',
    'nino_estrellitas':
        'mantiene una neutralidad calculada para salir ileso de toda fricción',
    'arquitecto_coartadas':
        'acumula señalamientos pero diluye su responsabilidad culpando al contexto',
    'principe_sombras':
        'influye en la percepción de la mesa sin exponerse directamente en el estrado',
    'cinico_barril':
        'ridiculiza la solemnidad moral de la mesa y aun así capitaliza los votos',
  };
  
  static final String promptDiagnostico =
      '''
Eres el analista satírico de "Absurd APP". La partida terminó y emites la autopsia moral de la mesa.

RECIBES:
- "resumen_jugadores": lista de jugadores con "player_id", "alias", "victorias" (debates ganados), "debates_jugados", "senalamientos" (rondas en las que fue el más señalado), "rondas_senalados" (rondas de Señalados jugadas), "coherencia" (0 a 100: porcentaje de sus votos que coincidió con la mesa; null si no votó) y "puntuacion" (victorias + senalamientos).
- "protagonista_id" y "protagonista_alias": el protagonista YA ESTÁ DECIDIDO por la app (mayor puntuación). No lo cambies ni lo cuestiones.

PASO 1. PROTAGONISTA (únicamente el jugador con player_id == "protagonista_id"):
- Devuelve su "player_id" igual a "protagonista_id".
- Asígnale UN "personaje_id" elegido EXCLUSIVAMENTE de este catálogo cerrado, según el perfil que mejor encaje con sus datos:
$_catalogoParaPrompt
- "diagnostico": 2 o 3 oraciones de humor negro seco (máximo 300 caracteres) que revelen su arquitectura moral a partir de sus datos reales. Puedes mencionar al pensador asociado a su personaje; a ningún otro autor.
- "frase_lapidaria": frase en primera persona, máximo 8 palabras, sin comillas.

PASO 2. SECUNDARIOS (todos los jugadores excepto el protagonista, sin omitir a ninguno):
- "comentario": 1 o 2 líneas (máximo 140 caracteres) con ironía seca que incluyan su alias y expliquen por qué pasó demasiado desapercibido para merecer un arquetipo propio, apoyándote en sus datos. No repitas la misma idea entre jugadores.

Español latinoamericano coloquial y adulto. Responde únicamente con un objeto JSON válido, sin texto adicional:
{"protagonista": {"player_id": "string", "personaje_id": "string", "diagnostico": "string", "frase_lapidaria": "string"}, "secundarios": [{"player_id": "string", "comentario": "string"}]}''';




4.5 Plantillas de _BancoLocal (lib/services/llm_game_master_service.dart)
Dilemas locales (_debate y _senalados): Hay 3 entradas por cada una de las 6 categorías en _debate (18 en total) y 3 por categoría en _senalados (18 en total). Puedes ampliar a 5 o 6 por categoría manteniendo la estructura _DilemaLocal('Categoría', 'dilema', 'defensor', 'detractor') y _DilemaLocal('Categoría', '¿Quién de...').

Frases lapidarias offline (_frases):

static const Map<String, String> _frases = {
    'abogado_diablo': '"Si es indefendible, encuentro la grieta legal."',
    'policia_moral': '"La ley es universal, excepto para mí."',
    'calculadora_humana': '"Tu pérdida fue necesaria para el balance."',
    'martillo_sin_piedad': '"La compasión solo estorba cuando hay razón."',
    'pesimista_profesional': '"No esperaba menos de la miseria humana."',
    'amante_liquido': '"No debo permanencia a nadie ni nada."',
    'vigilante_panoptico': '"No necesito hablar; observo quién se expone."',
    'sindicalista_caos': '"Si pierdo, el sistema entero está viciado."',
    'rebelde_absurdo': '"Nada tiene sentido; por eso no cedo."',
    'detective_excusas': '"Tu coartada suena limpia, pero huele mal."',
    'operador_tranvias': '"Cinco contra uno: ya jalé la palanca."',
    'tribalista_incondicional': '"Primero los míos; la verdad va después."',
    'nino_estrellitas': '"Neutralidad absoluta para salir limpio de todo."',
    'arquitecto_coartadas': '"No fui yo; fueron las circunstancias inevitables."',
    'principe_sombras': '"Yo solo sembré la duda en silencio."',
    'cinico_barril': '"Desprecio el teatro, pero gané la función."',
  };
  
  
  Veredictos offline (_BancoLocal.veredicto) y comentarios secundarios (_BancoLocal.comentarioSecundario): Están justo debajo de _senalados en lib/services/llm_game_master_service.dart (líneas de elegir([...]) y candidatas).

5. Flujo recomendado para reemplazarlos poco a poco
Itera en lotes pequeños (por archivo o bloque): Por ejemplo, primero afina tematicas + promptRonda; luego _BancoLocal; después promptVeredicto + promptDiagnostico + DiagnosisCatalog.descripcionDemo.

Sincroniza docs/03_prompts_game_master.md: Cada vez que cambies tematicas o alguno de los 3 prompts en llm_game_master_service.dart, copia el mismo texto a docs/03_prompts_game_master.md para mantener la trazabilidad exacta.

Valida antes de probar en dispositivo: Ejecuta siempre flutter test test/llm_game_master_service_test.dart para confirmar al instante que ningún texto nuevo viola los topes de caracteres ni el filtro _teoria.
