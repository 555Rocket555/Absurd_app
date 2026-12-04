# 04. Justificación Teórica y Fundamentos de Interacción Humano-Computadora (HCI) — Absurd APP

**Versión:** 1.2  
**Área:** Interacción Humano-Computadora (HCI), Diseño Ético y Psicología Social  
**Aplicación:** Absurd APP (Arquitectura Flutter + Firebase + LLM)

---

## 1. Planteamiento del Problema: El _Phubbing_ y la Captura de Atención

En entornos sociales presenciales, los dispositivos móviles operan frecuentemente como agentes de aislamiento mediante el fenómeno conocido como **_phubbing_** (_phone snubbing_): el acto de ignorar a los interlocutores físicos para atender estímulos en pantalla (Chotpitayasunondh & Douglas, 2016).

La mayoría de los videojuegos móviles multijugador replican modelos de interfaz diseñados para maximizar el tiempo de retención visual (_screen time_), exigiendo atención continua sobre animaciones, controles virtuales complejos y bucles de recompensa infinitos. Como consecuencia, incluso cuando un grupo de personas comparte el mismo espacio físico, la interacción se fragmenta en experiencias individuales mediadas por la pantalla, reduciendo el contacto visual, la lectura del lenguaje no verbal y la conversación espontánea.

**Tesis de diseño de Absurd APP:** Invertir el rol tradicional del teléfono inteligente en reuniones sociales, transformándolo de un sumidero de atención visual en un **catalizador efímero de interacción cara a cara**.

---

## 2. Paradigma Central: Tecnología Convivencial

El diseño de interacción de **Absurd APP** se fundamenta en el concepto de **herramientas convivenciales** propuesto por Ivan Illich (1973), quien distingue entre tecnologías industriales que monopolizan la agencia del usuario y herramientas convivenciales que amplían la autonomía, la creatividad y la relación directa entre personas sin subordinarlas al dispositivo.

En el flujo de **Absurd APP**, el teléfono móvil cumple exclusivamente tres funciones instrumentales de baja fricción:

1. **Distribución de información asimétrica:** Entrega secreta de posturas opuestas (_Defensor_ vs. _Detractor_) o dilemas grupales mediante sincronización en tiempo real.
2. **Arbitraje imparcial de turnos y tiempos:** Selección automatizada de quién inicia el argumento o comentario, junto con cronómetros compartidos que ordenan el debate sin intervención de un moderador humano.
3. **Escrutinio secreto (Voto Ciego):** Recolección privada de juicios individuales para evitar la presión de grupo antes de revelar los resultados.

El procesamiento central del juego —argumentar, persuadir, detectar contradicciones, reír y negociar— ocurre **fuera de la pantalla**, en el espacio físico entre los participantes.

---

## 3. Gestión de Carga Cognitiva y Diseño Neobrutalista

De acuerdo con la **Teoría de la Carga Cognitiva** de John Sweller (1988), la memoria de trabajo humana posee una capacidad limitada; si una interfaz exige esfuerzo para descifrar jerarquías visuales, menús profundos o efectos decorativos, se incrementa la _carga cognitiva extrínseca_ en detrimento de la tarea principal.

### 3.1. Minimalismo Neobrutalista y Paleta Cromática Estricta

La interfaz utiliza un sistema visual **neobrutalista editorial** basado únicamente en tres tokens cromáticos: **Lavender** (`#BCBDF0`), **Obsidian** (`#1D1D1F`) y **Cream** (`#FAF5F0`):

- **Alto contraste tipográfico:** Garantiza legibilidad inmediata a distancia sobre una mesa, permitiendo que los jugadores comprendan un dilema en menos de 3 segundos.
- **Eliminación de ruido visual:** La ausencia de degradados, sombras difusas y micro-animaciones ornamentales reduce la fatiga visual y evita que la pantalla compita por la atención durante el debate.

### 3.2. Divulgación Progresiva y Eliminación de Fricción de Entrada

- **Configuración por reconocimiento, no por recuerdo (`HostSetupScreen` — "Arma la Mesa"):** En lugar de exigir que los usuarios redacten temas manualmente (alta carga de generación), el anfitrión elige entre 6 **mini-cards ilustradas** de categorías (*Mal Menor*, *Doble Moral*, *Vínculos Líquidos*, *Tribunal Digital*, *Coartadas Perfectas* y *Caos Cotidiano*; cada una con el retrato de su pensador y solo el nombre de la categoría) y 2 **tarjetas de modo** compactas y solo tipográficas (título, descripción de una línea y estado `ON/OFF` explícito). Las pruebas en dispositivo mostraron que el apellido del pensador, las insignias y las imágenes de las tarjetas de modo competían con el dato que importa (el nombre de la categoría o el modo), así que se eliminaron. La ilustración funciona como ancla visual que permite reconocer la categoría sin leer, y el contador `N elegidas` junto a la mezcla de rondas resultante (`5 RONDAS MIXTAS`, etc.) da retroalimentación inmediata del sistema. Junto con un PIN de 4 dígitos, la partida puede iniciarse en menos de 30 segundos.
- **Eliminación de controles redundantes:** La pantalla de configuración prescinde del botón superior de regreso; la salida se delega al gesto/botón nativo del sistema, interceptado con `PopScope` para evitar pérdidas accidentales (ver sección 5). Esto libera la cabecera para el titular editorial y reduce los elementos que compiten por la atención.
- **Sustitución de pantallas introductorias por ayuda contextual (`?` de `SegmentedRoundBar`):** Para evitar interrupciones pasivas entre rondas, las reglas de cada modo se encapsulan en el botón compacto `?` de la barra superior de progreso, que abre una ficha de 3 reglas sin abandonar la ronda. La misma barra muestra en todo momento la ronda actual (5 bloques segmentados) y el modo activo, reforzando la finitud de la sesión.

### 3.3. Oclusión Táctil e Inversión Cromática (`Hold-to-Reveal`)

En `DebateTimerScreen`, la interfaz aplica una **inversión cromática total** hacia **Obsidian** (`#1D1D1F`) acompañada de la instrucción explícita _"Teléfonos abajo. Debate en curso."_ Para proteger la privacidad de los roles sin obligar al usuario a bloquear su teléfono, la postura secreta queda cubierta por una capa oscura (`HoldToRevealCard`) que solo se retira mientras el usuario mantiene presionada físicamente la pantalla. Al soltar el dedo, la información vuelve a ocultarse, reforzando conductualmente el gesto de dejar el dispositivo sobre la mesa.

Decisiones de implementación con impacto en la experiencia:

- **Revelación casi inmediata:** un `GestureDetector` revela en `onTapDown` (~100 ms, `kPressTimeout`) y mantiene el revelado con `onLongPressStart` mientras el dedo siga apoyado, sin esperar los ~500 ms de la pulsación larga, que el usuario percibiría como un fallo. Al cambiar de tap a pulsación larga no hay parpadeo.
- **Cierre seguro:** la capa se cierra al soltar el dedo y también si el sistema cancela el gesto.
- **Privacidad real:** el texto secreto no se construye en el árbol de widgets mientras está oculto, y una vibración ligera (`selectionClick`) confirma la revelación sin necesidad de mirar.
- **Oclusión solo cuando hay riesgo real:** la capa existe únicamente en `DebateTimerScreen`, cuando el teléfono está sobre la mesa a la vista de todos. Por eso la postura secreta ya no aparece en `DebateRoleScreen`: vive solo bajo el Hold-to-Reveal, el único momento en que hace falta recordarla (Norman: la restricción debe corresponder a una amenaza percibida).
- **Superficie idéntica y máxima:** todos los teléfonos muestran el mismo candado `Lavender` y la misma instrucción (*"MANTÉN PARA REVELAR TU POSTURA"*), así que desde fuera no se distingue quién debate y quién es público. La capa ocupa todo el alto entre el cronómetro y el botón inferior, sin borde ni sombra, de modo que el jugador puede apoyar el dedo sin apuntar (ley de Fitts) y la pantalla sigue siendo casi negra durante el debate. Revelada, la tarjeta `Cream` llena ese mismo bloque para leerse sin desplazarse, incluso en pantallas de 640 px.
- **Bloque superior compacto:** la tarjeta `Lavender` del cronómetro contiene solo los dígitos, y el recordatorio de quién abre (`ABRE: <ALIAS>`) sube al encabezado con el estilo del titular en `Lavender`. Menos elementos dentro del reloj significa menos tiempo para leerlo de un vistazo, y el alto liberado se cede a la tarjeta revelada.
- **Ancla visual en movimiento lento:** sobre el cronómetro, un medallón de pensadores (`PensadorRotativo`) cambia de retrato cada 1.3 s en orden inverso. Es la única animación de la pantalla y es periférica: señala que la partida sigue viva sin exigir lectura.

### 3.4. Contraste de Ilustraciones

Las caricaturas son trazos en tinta negra sobre fondo transparente. Para conservar el contraste mínimo de lectura, sobre superficies `Obsidian` siempre se montan dentro de un medallón `Lavender` (`IllustrationMedallion`). Además se separan los dos repertorios visuales: los **retratos de pensadores** (`assets/images/pensadores/`) ilustran las categorías, los roles, el fondo del Home y las esperas durante toda la partida (los jugadores se identifican con avatares vectoriales de color, `PlayerAvatarIcon`), y las **16 cartas de personajes** (`assets/images/personajes/`) aparecen por primera vez en el diagnóstico final. Así la carta conserva su efecto de revelación y no se gasta antes como avatar decorativo. Por último, las sombras geométricas se dibujan como formas sólidas desplazadas (nunca `BoxShadow`, que genera halos difusos que se funden con el fondo oscuro).

---

## 4. Diseño Conductual (Modelo de Fogg) y Psicología de Grupos

El flujo de las 5 rondas aplica los tres componentes del **Modelo Conductual de Fogg ($B = MAP$)** (Fogg, 2009) para detonar la participación oral sin incomodidad social:

- **Motivación (_Motivation_):** Se activa mediante dilemas morales cotidianos con alta carga humorística y curiosidad social (_"¿Quién del grupo encaja mejor en esta conducta?"_).
- **Habilidad / Simplicidad (_Ability_):** En reuniones grupales suele existir una barrera inicial de indecisión sobre quién debe hablar primero. **Absurd APP** elimina esa fricción mediante dos mecanismos visuales:
  1. `SpeakerFocusDuel` en _Debate Absurdo_ (alternancia visual de foco que designa automáticamente si inicia el _Defensor_ o el _Detractor_). El foco salta 8 veces entre ambas tarjetas con retardos crecientes (efecto ruleta, ~0.9 s) y se detiene con una vibración media: la breve anticipación genera expectación compartida en la mesa y la decisión queda en manos de un árbitro neutral, no de la negociación social.
  2. **Careo de 13 s en _Señalados_** (`SenaladosDiscussionScreen`): tras el voto ciego, la app plantea una pregunta directa (*"¿Quieren justificar su voto? ¿Alguien quiere justificar su inocencia?"*) y un reloj corto y visible (*"Tienen 13s"*). El plazo breve crea urgencia y baja el costo de hablar primero: no hay que sostener una exposición larga. Como el más señalado aún no se revela, todos hablan desde la misma incertidumbre. El consenso *Listo para revelar* permite cortar el careo si no hay nada que discutir.
- **Detonantes (_Prompts_):**
  - **Señales hápticas no intrusivas:** Al expirar el tiempo de debate (`00:00`), el teléfono emite una vibración intensa (`HapticFeedback.heavyImpact()`), notificando el cambio de fase sin exigir que los jugadores miren constantemente el reloj.
  - **Votación ciega previa a la discusión en _Señalados_:** Al invertir el flujo tradicional (votar primero por instinto en `SenaladosVotingScreen` y debatir después en `SenaladosDiscussionScreen`), se neutraliza el _sesgo de conformidad_ (Asch, 1951), evitando que los jugadores copien el voto de la mayoría antes de expresar su propio criterio.
  - **Privacidad del voto y del revelado:** en _Señalados_ nadie puede votarse a sí mismo, lo que evita la salida fácil de autoinculparse para no comprometerse. La app revela solo el conteo agregado (quién fue el más señalado y cuántos votos recibió), nunca quién votó a quién. Así el riesgo social de "delatar" queda en manos de cada jugador, que decide si explica su voto en la discusión.
  - **Suspenso antes del revelado:** el careo de _Señalados_ no muestra al más señalado; el resultado solo aparece en `RoundResultsScreen` cuando toda la mesa pulsa *Listo* o se agotan los 13 s. Así nadie se defiende "ya condenado" y la revelación conjunta vuelve a ser un momento compartido.

---

## 5. Ética de Diseño y Ausencia de Patrones Oscuros (_Anti-Dark Patterns_)

A diferencia de las aplicaciones orientadas a la economía de la atención, **Absurd APP** incorpora principios explícitos de diseño ético (Gray et al., 2018):

1. **Sesiones acotadas (Finitud deliberada):** Toda partida consta estrictamente de **5 rondas** (aproximadamente 10 a 15 minutos), ofreciendo un arco narrativo completo con inicio, clímax y cierre, sin mecánicas de desplazamiento infinito (_infinite scroll_) ni penalizaciones por abandono.
2. **Transparencia y control de salida (`PopScope`):** Todas las pantallas de configuración, espera y juego interceptan el gesto/botón de retroceso del sistema operativo mediante diálogos claros sobre el impacto en la sala (p. ej. el anfitrión es advertido de que salir cierra la sala para todos). Durante la partida, un único `PopScope` en `RoomStateRouter` cubre todas las fases. Asimismo, en `RoundResultsScreen` de las rondas 3 y 4 se habilita al anfitrión la opción explícita **`Terminar partida`** con confirmación transparente.
3. **Privacidad por diseño y efimeridad:** No requiere registro de cuentas personales, correos electrónicos ni permisos invasivos. Los nodos de sala en Firebase Realtime Database son efímeros y se destruyen al concluir o cerrar la sesión.

---

## 6. Gamificación Reflexiva: De la Intuición Moral al Marco Filosófico

El diseño pedagógico y narrativo del juego se apoya en el **Modelo Intuicionista Social** de Jonathan Haidt (2001) y en la teoría de **proceso dual de la moralidad** de Joshua Greene (2013), quienes demuestran que las personas toman juicios morales rápidos basados en intuiciones emocionales o pragmáticas y posteriormente construyen justificaciones racionales _post hoc_.

- **Durante las Rondas 1 a 5 (Inmersión natural):** El sistema prohíbe explícitamente términos académicos o nombres de autores. Esto evita intimidar al usuario y permite que cada jugador argumente o señale con espontaneidad.
- **En el Cierre (`FinalDiagnosisScreen` — Metacognición lúdica):** Al concluir la quinta ronda, el motor de IA sintetiza el historial de victorias, derrotas y señalamientos de la mesa y lo traduce en **una** de las **16 cartas coleccionables** para el protagonista de la partida (los demás reciben un veredicto breve) asociadas a pensadores reales (Sartre, Kant, Mill, Nietzsche, Schopenhauer, Bauman, Foucault, Marx, Camus, Simone de Beauvoir, Greene, Haidt, Kohlberg, Bandura, Maquiavelo y Diógenes). De este modo, el diagnóstico funciona como un espejo satírico que transforma conductas cotidianas en aprendizaje reflexivo y conversación posterior al cierre de la app.

**Decisiones de la pantalla final:**
- **Una sola carta, ganada.** Solo el jugador que más destacó (debates ganados + señalamientos) recibe personaje. La escasez le da valor a la carta, evita agotar el catálogo de 16 en una partida y, junto con los veredictos breves de *"EL RESTO DE LA MESA"* (*"SIN ARQUETIPO • PERFIL BAJO"*), funciona como invitación a jugar otra vez para conseguir la propia. Todo cabe en un único scroll vertical: no hay que deslizar entre cartas.
- **Métricas verificables, no inventadas.** Debates ganados, señalamientos y coherencia se calculan con los votos reales de la partida. El LLM aporta la sátira; los números los puede comprobar la mesa, lo que hace el diagnóstico creíble y discutible.
- **Exportación como objeto social.** La carta tiene un tamaño de diseño fijo y se exporta como PNG con fondo y sombra propios, para que circule fuera de la app con el mismo aspecto en cualquier teléfono. Compartir es opcional y nunca bloquea la salida.
- **Salida protegida.** Un gesto de retroceso accidental no destruye las cartas: `PopScope` pide confirmación y recuerda compartirlas antes de cerrar la sala.

---

## 7. Matriz de Trazabilidad: Teoría HCI $\rightarrow$ Implementación en Absurd APP

| Principio / Marco Teórico                                 | Problema que Resuelve                                          | Decisión de Diseño en Absurd APP                                                                                  |
| :-------------------------------------------------------- | :------------------------------------------------------------- | :---------------------------------------------------------------------------------------------------------------- |
| **Tecnología Convivencial** (Illich, 1973)                | Aislamiento social por uso de pantallas en grupo (_phubbing_). | Teléfono usado solo para roles secretos y votos; debate 100% oral y presencial.                                   |
| **Carga Cognitiva** (Sweller, 1988)                       | Distracción y fatiga visual por interfaces sobrecargadas.      | Paleta estricta de 3 colores (`#BCBDF0`, `#1D1D1F`, `#FAF5F0`), bordes limpios y ayuda bajo demanda (`?`).        |
| **Oclusión Táctil y Affordance** (Norman, 2013)           | Miradas constantes al teléfono durante la conversación.        | Lienzo oscuro **Obsidian** en `DebateTimerScreen` con mecánica _Hold-to-Reveal_ y vibración háptica al finalizar. |
| **Modelo Conductual B=MAP** (Fogg, 2009)                  | Silencios incómodos al iniciar turnos de palabra.              | Animación `SpeakerFocusDuel` y careo de 13 s sin spoiler para detonar la discusión.                      |
| **Sesgo de Conformidad** (Asch, 1951)                     | Influencia grupal que distorsiona la votación inicial.         | Votación ciega obligatoria antes de abrir la discusión en el modo _Señalados_.                                    |
| **Intuicionismo Social** (Haidt, 2001)                    | Barrera académica si se presenta teoría antes de jugar.        | Lenguaje coloquial en rondas 1–5; revelación filosófica satírica únicamente en las cartas de cierre.              |
| **Metacognición lúdica** (Haidt, 2001; Greene, 2013)      | El diagnóstico se percibe arbitrario si no se apoya en hechos. | `TradingCardWidget` imprime métricas calculadas con los votos reales; 1 carta protagonista exportable en PNG.   |
| **Diseño Ético / Anti-Dark Patterns** (Gray et al., 2018) | Retención compulsiva y retención opaca de datos.               | Partidas finitas de 5 rondas, cierre anticipado tras ronda 3 y eliminación inmediata de salas en Firebase.        |

---

## 8. Referencias Bibliográficas (APA 7)

- Asch, S. E. (1951). Effects of group pressure upon the modification and distortion of judgments. En H. Guetzkow (Ed.), _Groups, leadership and men_ (pp. 177–190). Carnegie Press.
- Chotpitayasunondh, V., & Douglas, K. M. (2016). How "phubbing" becomes the norm: The antecedents and consequences of snubbing via smartphone. _Computers in Human Behavior_, 63, 9–18. https://doi.org/10.1016/j.chb.2016.05.018
- Fogg, B. J. (2009). A behavior model for persuasive design. _Proceedings of the 4th International Conference on Persuasive Technology_, 1–7. https://doi.org/10.1145/1541948.1541999
- Gray, C. M., Kou, Y., Battles, B., Hoggatt, J., & Toombs, A. L. (2018). The dark (patterns) side of UX design. _Proceedings of the 2018 CHI Conference on Human Factors in Computing Systems_, 1–14. https://doi.org/10.1145/3173574.3174108
- Greene, J. D. (2013). _Moral tribes: Emotion, reason, and the gap between us and them_. Penguin Press.
- Haidt, J. (2001). The emotional dog and its rational tail: A social intuitionist approach to moral judgment. _Psychological Review_, 108(4), 814–834. https://doi.org/10.1037/0033-295X.108.4.814
- Illich, I. (1973). _Tools for conviviality_. Harper & Row.
- Norman, D. A. (2013). _The design of everyday things_ (Revised and expanded ed.). Basic Books.
- Sweller, J. (1988). Cognitive load during problem solving: Effects on learning. _Cognitive Science_, 12(2), 257–285. https://doi.org/10.1207/s15516709cog1202_4
