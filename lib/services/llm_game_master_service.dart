import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/constants/diagnosis_catalog.dart';

/// Proveedor que produjo una respuesta del Game Master.
enum FuenteGameMaster { groq, openRouter, bancoLocal }

/// Salida de [LlmGameMasterService.generarRonda].
class RondaGenerada {
  /// Categoría del dilema. En respuestas remotas es la primera de las
  /// categorías pedidas; en el banco local, la categoría real del dilema.
  final String categoria;
  final String dilema;

  /// Cadena vacía en `senalados`.
  final String posturaDefensor;

  /// Cadena vacía en `senalados`.
  final String posturaDetractor;
  final FuenteGameMaster fuente;

  const RondaGenerada({
    required this.categoria,
    required this.dilema,
    required this.posturaDefensor,
    required this.posturaDetractor,
    required this.fuente,
  });
}

/// Elemento de `secundarios` en [DiagnosticoGenerado].
class ComentarioSecundario {
  final String playerId;
  final String comentario;

  const ComentarioSecundario({
    required this.playerId,
    required this.comentario,
  });
}

/// Salida de [LlmGameMasterService.generarDiagnosticoFinal].
class DiagnosticoGenerado {
  /// `player_id` del único jugador con carta.
  final String protagonistaId;

  /// Siempre uno de los 16 IDs de [DiagnosisCatalog].
  final String personajeId;

  /// 2–3 oraciones satíricas (texto de análisis de la carta).
  final String diagnostico;

  /// Frase en primera persona, ya entre comillas.
  final String fraseLapidaria;

  /// Un comentario por cada jugador que no es protagonista, en el orden de
  /// `resumenJugadores`.
  final List<ComentarioSecundario> secundarios;
  final FuenteGameMaster fuente;

  const DiagnosticoGenerado({
    required this.protagonistaId,
    required this.personajeId,
    required this.diagnostico,
    required this.fraseLapidaria,
    required this.secundarios,
    required this.fuente,
  });
}

/// Claves de cada mapa de `resumenJugadores` (contrato de entrada del
/// Prompt 3). Las métricas se calculan en Flutter, nunca las inventa el LLM.
class ResumenJugadorKeys {
  ResumenJugadorKeys._();

  static const String playerId = 'player_id';
  static const String alias = 'alias';

  /// Debates ganados.
  static const String victorias = 'victorias';

  /// Debates en los que fue Defensor o Detractor.
  static const String debatesJugados = 'debates_jugados';

  /// Rondas de Señalados en las que fue el más señalado (empates incluidos).
  static const String senalamientos = 'senalamientos';

  /// Rondas de Señalados jugadas en la partida.
  static const String rondasSenalados = 'rondas_senalados';

  /// 0–100: porcentaje de sus votos que coincidieron con la mesa. `null` si
  /// no emitió votos.
  static const String coherencia = 'coherencia';

  /// `victorias + senalamientos` (criterio del protagonista).
  static const String puntuacion = 'puntuacion';
}

class _Proveedor {
  final String nombre;
  final FuenteGameMaster fuente;
  final String url;
  final String modelo;

  /// Modelo para un único reintento ante `429` o `5xx` (solo Groq).
  final String? modeloRespaldo;
  final String apiKey;

  const _Proveedor({
    required this.nombre,
    required this.fuente,
    required this.url,
    required this.modelo,
    required this.apiKey,
    this.modeloRespaldo,
  });
}

/// Respuesta HTTP distinta de 200 (el cuerpo ya se registró con `debugPrint`).
class _ErrorHttp implements Exception {
  final int status;
  final String cuerpo;

  const _ErrorHttp(this.status, this.cuerpo);

  /// Límite de tasa o error temporal del servidor: vale la pena reintentar
  /// con el modelo de respaldo.
  bool get reintentable => status == 429 || status >= 500;

  @override
  String toString() => 'HTTP $status: $cuerpo';
}

class _RespuestaRemota {
  final Map<String, dynamic> json;
  final FuenteGameMaster fuente;

  const _RespuestaRemota(this.json, this.fuente);
}

/// Game Master de Absurd APP (docs/03).
///
/// Tres llamadas: dilema por ronda (Prompt 1), veredicto de ronda (Prompt 2)
/// y diagnóstico final (Prompt 3). Jerarquía de respaldo:
/// Groq → OpenRouter → banco local estático. Ningún método lanza
/// excepciones: la partida nunca se bloquea por la API.
///
/// Sin API keys configuradas, los métodos devuelven un [SynchronousFuture]
/// con la respuesta del banco local (útil en pruebas y modo offline: quien
/// encadene con `.then` recibe el resultado en el mismo frame).
class LlmGameMasterService {
  static const String _groqApiKey = String.fromEnvironment('GROQ_API_KEY');
  static const String _openRouterApiKey = String.fromEnvironment(
    'OPENROUTER_API_KEY',
  );

  static const String _groqUrl =
      'https://api.groq.com/openai/v1/chat/completions';

  /// Modelo principal de Groq, configurable con `GROQ_MODEL` en `env.json`.
  static const String _groqModel = String.fromEnvironment(
    'GROQ_MODEL',
    defaultValue: _groqModeloPorDefecto,
  );
  static const String _groqModeloPorDefecto = 'openai/gpt-oss-120b';

  /// Reintento único en Groq ante `429` o `5xx` del modelo principal.
  static const String _groqModeloRespaldo = 'openai/gpt-oss-20b';
  static const String _openRouterUrl =
      'https://openrouter.ai/api/v1/chat/completions';
  static const String _openRouterModelo =
      'meta-llama/llama-3.3-70b-instruct:free';

  static const double temperatura = 0.75;
  static const Duration timeout = Duration(seconds: 10);

  /// Tope de tokens de salida. Los modelos `gpt-oss` razonan antes de
  /// responder y ese razonamiento consume del mismo presupuesto: con menos de
  /// 1024 el JSON final puede quedar truncado.
  static const int maxTokens = 2048;

  static const String modoDebate = 'debate_absurdo';
  static const String modoSenalados = 'senalados';

  /// `personaje_id` de respaldo si el modelo devuelve uno fuera de catálogo.
  static const String personajePorDefecto = 'rebelde_absurdo';

  // Límites de longitud del contrato (caracteres). Se tolera hasta un 25 %
  // de exceso antes de descartar la respuesta.
  static const int maxDilema = 160;
  static const int maxDilemaSenalados = 150;
  static const int maxPostura = 130;
  static const int maxVeredicto = 220;
  static const int maxDiagnostico = 300;
  static const int maxComentario = 140;
  static const int maxPalabrasFrase = 8;

  final http.Client _cliente;
  final bool _clientePropio;
  final Random _random;
  final List<_Proveedor> _proveedores;

  static bool _avisoSinClaves = false;

  LlmGameMasterService({
    http.Client? cliente,
    Random? random,
    String? groqApiKey,
    String? openRouterApiKey,
    String? groqModel,
  }) : _cliente = cliente ?? http.Client(),
       _clientePropio = cliente == null,
       _random = random ?? Random(),
       _proveedores = [
         if ((groqApiKey ?? _groqApiKey).isNotEmpty)
           _Proveedor(
             nombre: 'Groq',
             fuente: FuenteGameMaster.groq,
             url: _groqUrl,
             modelo: (groqModel ?? _groqModel).trim().isEmpty
                 ? _groqModeloPorDefecto
                 : (groqModel ?? _groqModel).trim(),
             modeloRespaldo: _groqModeloRespaldo,
             apiKey: groqApiKey ?? _groqApiKey,
           ),
         if ((openRouterApiKey ?? _openRouterApiKey).isNotEmpty)
           _Proveedor(
             nombre: 'OpenRouter',
             fuente: FuenteGameMaster.openRouter,
             url: _openRouterUrl,
             modelo: _openRouterModelo,
             apiKey: openRouterApiKey ?? _openRouterApiKey,
           ),
       ];

  /// `true` si hay al menos una API key (Groq u OpenRouter).
  bool get tieneProveedorRemoto => _proveedores.isNotEmpty;

  void cerrar() {
    if (_clientePropio) _cliente.close();
  }

  // ---------------------------------------------------------------------------
  // Prompt 1: dilema de ronda
  // ---------------------------------------------------------------------------

  /// Genera el dilema de UNA ronda con UNA temática. [categorias] debería
  /// traer solo la categoría asignada a la ronda (`MockPartidaController` la
  /// rota entre las elegidas por el anfitrión); si trae varias, se usa la
  /// primera. Vacía → la primera de [tematicas].
  Future<RondaGenerada> generarRonda({
    required String modo,
    required List<String> categorias,
    required List<String> historialDilemas,
  }) {
    final senalados = modo == modoSenalados;
    final categoria = categorias.isNotEmpty
        ? categorias.first
        : tematicas.keys.first;

    RondaGenerada local() => _BancoLocal.ronda(
      modo: modo,
      categoria: categoria,
      historial: historialDilemas,
    );
    if (!tieneProveedorRemoto) return _sinClaves(local());

    final historial = historialDilemas.map(_normalizar).toSet();
    return _conRespaldo(
      operacion: 'generarRonda',
      system: promptRonda,
      user: {
        'modo': senalados ? modoSenalados : modoDebate,
        'categoria': categoria,
        'descripcion_categoria':
            tematicas[categoria] ??
            'Conflicto moral cotidiano relacionado con "$categoria".',
        'historial_dilemas': historialDilemas,
      },
      parsear: (json, fuente) {
        final ronda = validarRonda(
          modo: modo,
          categoria: categoria,
          json: json,
          fuente: fuente,
        );
        if (historial.contains(_normalizar(ronda.dilema))) {
          throw const FormatException('Dilema repetido del historial');
        }
        return ronda;
      },
      local: local,
    );
  }

  /// Reglas de formato del Prompt 1 (lanza [FormatException] si no se
  /// cumplen). También se aplican al banco local en las pruebas.
  @visibleForTesting
  static RondaGenerada validarRonda({
    required String modo,
    required String categoria,
    required Map<String, dynamic> json,
    FuenteGameMaster fuente = FuenteGameMaster.bancoLocal,
  }) {
    final senalados = modo == modoSenalados;
    final dilema = _texto(
      json,
      'dilema',
      senalados ? maxDilemaSenalados : maxDilema,
    );
    _sinTeoria(dilema);

    if (senalados) {
      if (!_inicioSenalamiento.hasMatch(dilema) || !dilema.endsWith('?')) {
        throw const FormatException(
          'Señalados exige "¿Quién de esta mesa...?" o "¿Quién de aquí...?"',
        );
      }
      return RondaGenerada(
        categoria: categoria,
        dilema: dilema,
        posturaDefensor: '',
        posturaDetractor: '',
        fuente: fuente,
      );
    }

    if (dilema.startsWith('¿')) {
      throw const FormatException('El dilema de debate no es una pregunta');
    }
    final defensor = _texto(json, 'postura_defensor', maxPostura);
    final detractor = _texto(json, 'postura_detractor', maxPostura);
    _sinTeoria(defensor);
    _sinTeoria(detractor);
    if (_normalizar(defensor) == _normalizar(detractor)) {
      throw const FormatException('Posturas idénticas');
    }
    return RondaGenerada(
      categoria: categoria,
      dilema: dilema,
      posturaDefensor: defensor,
      posturaDetractor: detractor,
      fuente: fuente,
    );
  }

  static final RegExp _inicioSenalamiento = RegExp(
    r'^¿Quién de (esta mesa|aqu[ií])(?!\p{L})',
    caseSensitive: false,
    unicode: true,
  );

  static String _normalizar(String t) => t
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();

  /// Dilemas del banco local (para pruebas de formato y cobertura).
  @visibleForTesting
  static List<RondaGenerada> bancoLocalRondas(String modo) =>
      _BancoLocal.todas(modo);

  // ---------------------------------------------------------------------------
  // Prompt 2: veredicto de ronda
  // ---------------------------------------------------------------------------

  /// [ganadorAlias]: ganador del debate o más señalado; en empate, los
  /// empatados unidos con " y "; `"nadie"` si no hubo votos.
  /// [conteoVotos]: alias → votos recibidos.
  Future<String> generarVeredictoRonda({
    required String modo,
    required String dilema,
    required String ganadorAlias,
    required Map<String, int> conteoVotos,
  }) {
    String local() => _BancoLocal.veredicto(
      random: _random,
      modo: modo,
      ganadorAlias: ganadorAlias,
      conteoVotos: conteoVotos,
    );
    if (!tieneProveedorRemoto) return _sinClaves(local());

    return _conRespaldo(
      operacion: 'generarVeredictoRonda',
      system: promptVeredicto,
      user: {
        'modo': modo,
        'dilema': dilema,
        'ganador_alias': ganadorAlias,
        'conteo_votos': conteoVotos,
      },
      parsear: (json, _) {
        final veredicto = _texto(json, 'veredicto', maxVeredicto);
        _sinTeoria(veredicto);
        return veredicto;
      },
      local: local,
    );
  }

  // ---------------------------------------------------------------------------
  // Prompt 3: diagnóstico final
  // ---------------------------------------------------------------------------

  /// Cada mapa usa las claves de [ResumenJugadorKeys].
  Future<DiagnosticoGenerado> generarDiagnosticoFinal({
    required List<Map<String, dynamic>> resumenJugadores,
  }) {
    final jugadores = [
      for (final m in resumenJugadores) _ResumenNormalizado.desdeMapa(m),
    ];
    // El protagonista lo decide Flutter (mayor puntuación; desempate por
    // intensidad y orden de sala). El modelo solo lo describe.
    final protagonista = _BancoLocal.protagonistaPorPuntuacion(jugadores);
    final protaId = protagonista.playerId;

    DiagnosticoGenerado local() =>
        _BancoLocal.diagnostico(random: _random, jugadores: jugadores);
    if (jugadores.isEmpty || !tieneProveedorRemoto) {
      return _sinClaves(local());
    }

    return _conRespaldo(
      operacion: 'generarDiagnosticoFinal',
      system: promptDiagnostico,
      user: {
        'protagonista_id': protaId,
        'protagonista_alias': protagonista.alias,
        'resumen_jugadores': [for (final j in jugadores) j.aMapa()],
      },
      parsear: (json, fuente) {
        final p = json['protagonista'];
        if (p is! Map) throw const FormatException('Falta "protagonista"');
        final prota = Map<String, dynamic>.from(p);

        // `player_id` es informativo: si el modelo lo cambia, se registra y
        // se conserva el protagonista calculado en Flutter.
        final devuelto = prota['player_id'];
        if (devuelto != null && devuelto != protaId) {
          debugPrint(
            '[LlmGameMaster] generarDiagnosticoFinal: el modelo devolvió '
            'player_id "$devuelto"; se conserva "$protaId".',
          );
        }

        final diagnostico = _texto(prota, 'diagnostico', maxDiagnostico);
        final frase = _texto(prota, 'frase_lapidaria', 120);
        if (frase.split(RegExp(r'\s+')).length > maxPalabrasFrase + 4) {
          throw const FormatException('frase_lapidaria demasiado larga');
        }

        // Comentarios válidos del modelo, indexados por jugador.
        final remotos = <String, String>{};
        final lista = json['secundarios'];
        if (lista is List) {
          for (final item in lista) {
            if (item is! Map) continue;
            final id = item['player_id'];
            final c = item['comentario'];
            if (id is! String || c is! String) continue;
            final limpio = c.trim();
            if (id == protaId || limpio.isEmpty) continue;
            if (limpio.length > maxComentario * 1.25) continue;
            if (_mencionaTeoria(limpio)) continue;
            remotos.putIfAbsent(id, () => limpio);
          }
        }
        // Quien quede sin comentario recibe uno del banco local.
        final usadas = <String>{};
        final secundarios = [
          for (final j in jugadores)
            if (j.playerId != protaId)
              ComentarioSecundario(
                playerId: j.playerId,
                comentario:
                    remotos[j.playerId] ??
                    _BancoLocal.comentarioSecundario(_random, j, usadas),
              ),
        ];

        return DiagnosticoGenerado(
          protagonistaId: protaId,
          personajeId: validarPersonajeId(prota['personaje_id']),
          diagnostico: diagnostico,
          fraseLapidaria: _entreComillas(frase),
          secundarios: secundarios,
          fuente: fuente,
        );
      },
      local: local,
    );
  }

  /// Devuelve [id] si pertenece a [DiagnosisCatalog]; si no,
  /// [personajePorDefecto].
  static String validarPersonajeId(Object? id) {
    if (id is String) {
      final limpio = id.trim().toLowerCase();
      if (DiagnosisCatalog.characters.containsKey(limpio)) return limpio;
    }
    debugPrint(
      '[LlmGameMaster] personaje_id fuera de catálogo ($id); '
      'se asigna "$personajePorDefecto".',
    );
    return personajePorDefecto;
  }

  // ---------------------------------------------------------------------------
  // Transporte y validación
  // ---------------------------------------------------------------------------

  Future<T> _sinClaves<T>(T valor) {
    if (!_avisoSinClaves) {
      _avisoSinClaves = true;
      debugPrint(
        '[LlmGameMaster] Sin GROQ_API_KEY ni OPENROUTER_API_KEY '
        '(--dart-define-from-file=env.json): se usa el banco local.',
      );
    }
    return SynchronousFuture<T>(valor);
  }

  /// Intenta cada proveedor en orden (Groq → OpenRouter). Un timeout, un
  /// error HTTP, JSON inválido o una respuesta que no cumple el contrato pasan
  /// al siguiente; si todos fallan, devuelve [local].
  Future<T> _conRespaldo<T>({
    required String operacion,
    required String system,
    required Map<String, dynamic> user,
    required T Function(Map<String, dynamic> json, FuenteGameMaster fuente)
    parsear,
    required T Function() local,
  }) async {
    for (final proveedor in _proveedores) {
      final modelos = [proveedor.modelo, ?proveedor.modeloRespaldo];
      for (var i = 0; i < modelos.length; i++) {
        final modelo = modelos[i];
        try {
          final r = await _llamar(proveedor, modelo, system, user);
          return parsear(r.json, r.fuente);
        } catch (e) {
          debugPrint(
            '[LlmGameMaster] $operacion vía ${proveedor.nombre} ($modelo): $e',
          );
          // Solo 429/5xx justifican el reintento con el modelo de respaldo;
          // cualquier otro fallo pasa directo al siguiente proveedor.
          final reintentar = e is _ErrorHttp && e.reintentable;
          if (!reintentar) break;
        }
      }
    }
    debugPrint('[LlmGameMaster] $operacion: se usa el banco local.');
    try {
      return local();
    } catch (e) {
      // El banco local es estático; esto solo cubriría un error de programación.
      debugPrint('[LlmGameMaster] $operacion: fallo del banco local: $e');
      rethrow;
    }
  }

  Future<_RespuestaRemota> _llamar(
    _Proveedor p,
    String modelo,
    String system,
    Map<String, dynamic> user,
  ) async {
    final respuesta = await _cliente
        .post(
          Uri.parse(p.url),
          headers: {
            'Authorization': 'Bearer ${p.apiKey}',
            'Content-Type': 'application/json',
            if (p.fuente == FuenteGameMaster.openRouter)
              'X-Title': 'Absurd APP',
          },
          body: jsonEncode({
            'model': modelo,
            'temperature': temperatura,
            // Groq usa `max_completion_tokens`; OpenRouter, `max_tokens`.
            if (p.fuente == FuenteGameMaster.groq)
              'max_completion_tokens': maxTokens
            else
              'max_tokens': maxTokens,
            // Razonamiento breve en gpt-oss: menos latencia frente al timeout.
            if (modelo.startsWith('openai/gpt-oss')) 'reasoning_effort': 'low',
            'response_format': {'type': 'json_object'},
            'messages': [
              {'role': 'system', 'content': system},
              {'role': 'user', 'content': jsonEncode(user)},
            ],
          }),
        )
        .timeout(timeout);

    if (respuesta.statusCode != 200) {
      final cuerpo = utf8.decode(respuesta.bodyBytes, allowMalformed: true);
      debugPrint(
        '[LlmGameMaster] ${p.nombre} ($modelo) '
        'HTTP ${respuesta.statusCode}: $cuerpo',
      );
      throw _ErrorHttp(respuesta.statusCode, cuerpo);
    }
    final cuerpo = jsonDecode(utf8.decode(respuesta.bodyBytes));
    Object? contenido;
    if (cuerpo is Map && cuerpo['choices'] is List) {
      final choices = cuerpo['choices'] as List;
      final primero = choices.isEmpty ? null : choices.first;
      final mensaje = primero is Map ? primero['message'] : null;
      contenido = mensaje is Map ? mensaje['content'] : null;
    }
    if (contenido is! String) {
      throw const FormatException('Respuesta sin choices[0].message.content');
    }
    return _RespuestaRemota(extraerJson(contenido), p.fuente);
  }

  /// Quita cercas ```json y texto alrededor del primer objeto JSON.
  @visibleForTesting
  static Map<String, dynamic> extraerJson(String contenido) {
    var texto = contenido.trim();
    texto = texto.replaceAll(RegExp(r'```(?:json)?', caseSensitive: false), '');
    final inicio = texto.indexOf('{');
    final fin = texto.lastIndexOf('}');
    if (inicio < 0 || fin <= inicio) {
      throw const FormatException('El contenido no contiene un objeto JSON');
    }
    final decodificado = jsonDecode(texto.substring(inicio, fin + 1));
    if (decodificado is! Map) {
      throw const FormatException('El JSON no es un objeto');
    }
    return Map<String, dynamic>.from(decodificado);
  }

  static String _texto(Map<String, dynamic> json, String clave, int maximo) {
    final v = json[clave];
    if (v is! String || v.trim().isEmpty) {
      throw FormatException('"$clave" ausente o vacío');
    }
    final t = v.trim();
    if (t.length > maximo * 1.25) {
      throw FormatException('"$clave" excede $maximo caracteres');
    }
    return t;
  }

  static final List<RegExp> _teoria = [
    for (final nombre in {
      ...DiagnosisCatalog.characters.values.map((c) => c.filosofo),
      'Aristóteles',
      'Platón',
      'Sócrates',
      'Hobbes',
      'Rousseau',
      'Locke',
      'Hume',
      'Bentham',
      'Rawls',
      'Freud',
      'Beauvoir',
      'Kohlberg',
    })
      RegExp(
        '(?<!\\p{L})${RegExp.escape(nombre)}(?!\\p{L})',
        caseSensitive: false,
        unicode: true,
      ),
    RegExp(r'fil[oó]sof', caseSensitive: false),
    RegExp(r'utilitari|deontol|imperativo categ', caseSensitive: false),
  ];

  static bool _mencionaTeoria(String texto) =>
      _teoria.any((r) => r.hasMatch(texto));

  static void _sinTeoria(String texto) {
    if (_mencionaTeoria(texto)) {
      throw const FormatException('Menciona filósofos o teoría académica');
    }
  }

  static String _entreComillas(String frase) {
    final limpia = frase.replaceAll(RegExp(r'^["“”«»\s]+|["“”«»\s]+$'), '');
    return '"$limpia"';
  }

  // ---------------------------------------------------------------------------
  // System prompts (copia literal en docs/03)
  // ---------------------------------------------------------------------------

  /// Tipo exacto de conflicto que exige cada temática. Las claves coinciden
  /// con `GameCategories` (lo verifica una prueba). Se envía la descripción
  /// de la temática de la ronda en `descripcion_categoria`.
  static const Map<String, String> tematicas = {
    'Mal Menor': 'Elegir entre dos daños, pérdidas o traiciones inevitables donde nadie sale limpio.',
    'Doble Moral': 'Contradicciones flagrantes entre lo que una persona presume en público y lo que hace en privado.',
    'Vínculos Líquidos': 'Amistades por conveniencia, ghosting, lealtad condicional y relaciones desechables cuando dejan de ser útiles.',
    'Tribunal Digital': 'Escarnio en redes sociales, capturas filtradas, cancelación pública y búsqueda de validación en internet.',
    'Coartadas Perfectas': 'Mentiras elaboradas, excusas cínicas y encubrimientos entre amigos o parejas para evadir consecuencias.',
    'Caos Cotidiano': 'Egoísmo diario, abuso de confianza en grupo, dinero, favores no devueltos y fricciones de convivencia.',
  };

  static String get _tematicasParaPrompt =>
      [for (final e in tematicas.entries) '  * ${e.key}: ${e.value}']
          .join('\n');

  static final String promptRonda =
      '''
Eres el Game Master de "Absurd APP", un juego de fiesta para amigos reunidos en la misma sala. En cada ronda lanzas UN dilema que provoque fricción moral, risas y discusión.

RECIBES:
- "modo": "debate_absurdo" o "senalados".
- "categoria": la ÚNICA temática de esta ronda.
- "descripcion_categoria": el tipo exacto de conflicto que exige esa temática.
- "historial_dilemas": dilemas ya jugados en esta partida.

TEMÁTICAS (referencia):
$_tematicasParaPrompt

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
{"dilema": "string", "postura_defensor": "string", "postura_detractor": "string"}''';

  static const String promptVeredicto = '''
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
{"veredicto": "string"}''';

  /// Perfil de conducta de referencia de cada `personaje_id` (mismo orden y
  /// claves que [DiagnosisCatalog.characters]).
  static const Map<String, String> perfilesPersonaje = {
    'abogado_diablo':
        'defiende posturas indefendibles usando su libertad como excusa',
    'policia_moral':
        'juzga con reglas absolutas pero busca tecnicismos cuando le conviene',
    'calculadora_humana': 'justifica cualquier traición diciendo que es por el bien de la mayoría',
    'martillo_sin_piedad':
        'gana debates aplastando argumentos emocionales sin empatía',
    'pesimista_profesional':
        'pierde o es señalado con resignación ante la miseria humana',
    'amante_liquido': 'cambia de lealtad y de postura en cada ronda sin comprometerse con nadie',
    'vigilante_panoptico':
        'observa en silencio y vota para castigar al que intenta liderar',
    'sindicalista_caos': 'organiza al grupo contra el que va ganando o culpa al sistema al perder',
    'rebelde_absurdo':
        'argumenta las posturas más ridículas con humor y calma absoluta',
    'detective_excusas':
        'destaca en Señalados desmantelando las fachadas de sus amigos',
    'operador_tranvias':
        'resuelve dilemas extremos en segundos con frialdad pragmática',
    'tribalista_incondicional':
        'vota por lealtad emocional a sus amigos ignorando la lógica',
    'nino_estrellitas':
        'evita conflictos para quedar bien con todos y salir sin señalamientos',
    'arquitecto_coartadas':
        'muy señalado, pero siempre se justifica culpando a las circunstancias',
    'principe_sombras':
        'manipula la conversación para desviar votos hacia otros',
    'cinico_barril': 'se burla de la solemnidad del debate con sarcasmo brutal y aun así gana',
  };

  static String get _catalogoParaPrompt => [
    for (final c in DiagnosisCatalog.characters.values)
      '  - ${c.id} (${c.titulo}; pensador asociado: ${c.filosofo}): '
          '${perfilesPersonaje[c.id] ?? ''}.',
  ].join('\n');

  static final String promptDiagnostico =
      '''
Eres el analista satírico de "Absurd APP". La partida terminó y emites el diagnóstico final de la mesa.

RECIBES:
- "resumen_jugadores": lista de jugadores con "player_id", "alias", "victorias" (debates ganados), "debates_jugados", "senalamientos" (rondas en las que fue el más señalado), "rondas_senalados" (rondas de Señalados jugadas), "coherencia" (0 a 100: porcentaje de sus votos que coincidió con la mesa; null si no votó) y "puntuacion" (victorias + senalamientos).
- "protagonista_id" y "protagonista_alias": el protagonista YA ESTÁ DECIDIDO por la app (mayor puntuación). No lo cambies ni lo cuestiones.

PASO 1. PROTAGONISTA (únicamente el jugador con player_id == "protagonista_id"):
- Devuelve su "player_id" igual a "protagonista_id".
- Asígnale UN "personaje_id" elegido EXCLUSIVAMENTE de este catálogo cerrado, según el perfil que mejor encaje con sus datos:
$_catalogoParaPrompt
- "diagnostico": 2 o 3 oraciones satíricas (máximo 300 caracteres) que revelen su arquitectura moral a partir de sus datos reales. Puedes mencionar al pensador asociado a su personaje; a nadie más.
- "frase_lapidaria": frase en primera persona, máximo 8 palabras, sin comillas.

PASO 2. SECUNDARIOS (todos los jugadores excepto el protagonista, sin omitir a ninguno):
- "comentario": 1 o 2 líneas (máximo 140 caracteres) con humor seco que incluyan su alias y expliquen por qué pasó demasiado desapercibido para merecer un arquetipo propio, apoyándote en sus datos. Sin filósofos ni teoría académica. No repitas la misma idea entre jugadores.

Español latinoamericano coloquial. Responde únicamente con un objeto JSON válido, sin texto adicional:
{"protagonista": {"player_id": "string", "personaje_id": "string", "diagnostico": "string", "frase_lapidaria": "string"}, "secundarios": [{"player_id": "string", "comentario": "string"}]}''';
}

/// Entrada normalizada del Prompt 3 (tolera mapas con claves ausentes).
class _ResumenNormalizado {
  final String playerId;
  final String alias;
  final int victorias;
  final int debatesJugados;
  final int senalamientos;
  final int rondasSenalados;
  final int? coherencia;

  const _ResumenNormalizado({
    required this.playerId,
    required this.alias,
    required this.victorias,
    required this.debatesJugados,
    required this.senalamientos,
    required this.rondasSenalados,
    required this.coherencia,
  });

  factory _ResumenNormalizado.desdeMapa(Map<String, dynamic> m) {
    int entero(String k) => (m[k] as num?)?.toInt() ?? 0;
    return _ResumenNormalizado(
      playerId: '${m[ResumenJugadorKeys.playerId]}',
      alias: '${m[ResumenJugadorKeys.alias] ?? m[ResumenJugadorKeys.playerId]}',
      victorias: entero(ResumenJugadorKeys.victorias),
      debatesJugados: entero(ResumenJugadorKeys.debatesJugados),
      senalamientos: entero(ResumenJugadorKeys.senalamientos),
      rondasSenalados: entero(ResumenJugadorKeys.rondasSenalados),
      coherencia: (m[ResumenJugadorKeys.coherencia] as num?)?.toInt(),
    );
  }

  int get puntuacion => victorias + senalamientos;

  /// Desempate: premia haber debatido.
  int get intensidad => victorias * 2 + senalamientos * 2 + debatesJugados;

  Map<String, dynamic> aMapa() => {
    ResumenJugadorKeys.playerId: playerId,
    ResumenJugadorKeys.alias: alias,
    ResumenJugadorKeys.victorias: victorias,
    ResumenJugadorKeys.debatesJugados: debatesJugados,
    ResumenJugadorKeys.senalamientos: senalamientos,
    ResumenJugadorKeys.rondasSenalados: rondasSenalados,
    ResumenJugadorKeys.coherencia: coherencia,
    ResumenJugadorKeys.puntuacion: puntuacion,
  };
}

class _DilemaLocal {
  final String categoria;
  final String dilema;
  final String defensor;
  final String detractor;

  RondaGenerada aRonda() => RondaGenerada(
    categoria: categoria,
    dilema: dilema,
    posturaDefensor: defensor,
    posturaDetractor: detractor,
    fuente: FuenteGameMaster.bancoLocal,
  );

  const _DilemaLocal(
    this.categoria,
    this.dilema, [
    this.defensor = '',
    this.detractor = '',
  ]);
}

/// Banco local estático: último eslabón del respaldo. Respeta los mismos
/// contratos y reglas de tono que los prompts.
class _BancoLocal {
  _BancoLocal._();

  // --- Prompt 1 --------------------------------------------------------------

  /// Primer dilema no usado de [categoria]. Si esa temática se agotó, el
  /// primero no usado de otra (y devuelve esa categoría para que la etiqueta
  /// sea fiel). Si se agotó todo el banco, repite el primero de [categoria].
  static RondaGenerada ronda({
    required String modo,
    required String categoria,
    required List<String> historial,
  }) {
    final pool = modo == LlmGameMasterService.modoSenalados
        ? _senalados
        : _debate;
    final usados = historial.toSet();
    final disponibles = pool.where((d) => !usados.contains(d.dilema));
    final elegido =
        disponibles.where((d) => d.categoria == categoria).firstOrNull ??
        disponibles.firstOrNull ??
        pool.firstWhere(
          (d) => d.categoria == categoria,
          orElse: () => pool.first,
        );
    return elegido.aRonda();
  }

  static List<RondaGenerada> todas(String modo) => [
    for (final d
        in modo == LlmGameMasterService.modoSenalados ? _senalados : _debate)
      d.aRonda(),
  ];

  static const List<_DilemaLocal> _debate = [
    // Mal Menor
    _DilemaLocal(
      'Mal Menor',
      'Delatas a tu compañero que roba material de la oficina para que no despidan a todo el equipo.',
      'Era él o todos: entregar a uno para salvar diez sueldos es simple aritmética.',
      'Vendiste a un compañero para salvarte tú. Eso no es sacrificio, es traición con excusa.',
    ),
    _DilemaLocal(
      'Mal Menor',
      'Cancelas la mudanza de tu mejor amiga para cubrir un turno extra que necesitas para pagar la renta.',
      'La renta no espera y la amistad sí: primero sobrevivir, luego cargar cajas.',
      'Siempre hay otro turno; amigos que te ayudan, no. La dejaste sola por dinero.',
    ),
    _DilemaLocal(
      'Mal Menor',
      'Le niegas a tu hermano el préstamo para su deuda porque ya apartaste ese dinero para tu boda.',
      'Tu boda es tu futuro y su deuda es su mala decisión. No puedes rescatar a todos.',
      'Elegiste flores y pastel antes que a tu propia sangre. Qué fiesta tan bonita vas a tener.',
    ),
    // Doble Moral
    _DilemaLocal(
      'Doble Moral',
      'Tu amiga que predica comer sano y sin azúcar se devora a escondidas una caja de donas en el coche.',
      'Predicar no obliga a ser santa: su ejemplo en público inspira y lo privado es su asunto.',
      'Si vas a dar sermones de salud, come tus donas frente a todos. Lo demás es fraude con filtro.',
    ),
    _DilemaLocal(
      'Doble Moral',
      'Tu jefe exige puntualidad absoluta y llega una hora tarde todos los viernes sin dar explicaciones.',
      'Quien manda pone las reglas y también sus excepciones: así funciona cualquier trabajo.',
      'Exigir lo que no cumples es abuso de poder con reloj ajeno. Que empiece llegando él.',
    ),
    _DilemaLocal(
      'Doble Moral',
      'Tu amigo presume en redes que respeta la privacidad de su pareja y le revisa el celular cada noche.',
      'Una cosa es lo que defiendes y otra tus inseguridades: nadie es coherente las 24 horas.',
      'Respeto en público y espionaje en casa: ese discurso es puro disfraz para likes.',
    ),
    // Vínculos Líquidos
    _DilemaLocal(
      'Vínculos Líquidos',
      'Tu amigo termina una relación de tres años por mensaje y bloquea a su ex en todas las redes.',
      'Un mensaje es directo y ahorra escenas: si ya se acabó, cortar de raíz es lo más sano.',
      'Tres años merecen una conversación cara a cara: terminar por chat es cobardía con emojis.',
    ),
    _DilemaLocal(
      'Vínculos Líquidos',
      'Le haces ghosting a tu amigo de la infancia justo cuando te pide ayuda para conseguir trabajo.',
      'Las amistades caducan como la leche: si ya no comparten nada, alejarse es honestidad.',
      'Desaparecer justo cuando te necesita es cobardía pura. Fue tu amigo mientras te servía.',
    ),
    _DilemaLocal(
      'Vínculos Líquidos',
      'Solo le escribes a tu excompañero de la universidad cuando quieres que te preste su casa en la playa.',
      'Las relaciones son intercambios: él pone la casa y tú la buena plática. Todos ganan.',
      'Eso no es amistad, es un hotel con saludos. Lo usas cada verano y lo desechas en otoño.',
    ),
    // Tribunal Digital
    _DilemaLocal(
      'Tribunal Digital',
      'Publicas la captura del mensaje grosero que te mandó tu ex para que todos tus seguidores lo funen.',
      'Quien escribe groserías debe aguantar que se lean en público: exhibir es justicia rápida.',
      'Exhibirlo es ganar likes con vergüenza ajena. Bloquear y seguir con tu vida bastaba.',
    ),
    _DilemaLocal(
      'Tribunal Digital',
      'Tu prima graba al mesero que se equivocó con su orden y sube el video para hacerlo viral.',
      'El mal servicio merece consecuencias: internet es el único libro de quejas que funciona.',
      'Arruinarle la vida a alguien por una sopa fría es crueldad con wifi. Pide otra y ya.',
    ),
    _DilemaLocal(
      'Tribunal Digital',
      'Tu amigo filtra en el grupo una foto vergonzosa de alguien que lo dejó en visto.',
      'Si te ignoran, tienes derecho a recordarle al mundo quién es. El visto también es agresión.',
      'Filtrar una foto por despecho es venganza cobarde. El único exhibido fuiste tú.',
    ),
    // Coartadas Perfectas
    _DilemaLocal(
      'Coartadas Perfectas',
      'Tu mejor amigo te pide que le mientas a su pareja para cubrir una noche que no quiere explicar.',
      'Cubrirlo es lealtad pura: la amistad va primero y lo que pasó esa noche no es asunto tuyo.',
      'Cubrirlo te vuelve cómplice: si su pareja pregunta, decir la verdad es lo único decente.',
    ),
    _DilemaLocal(
      'Coartadas Perfectas',
      'Inventas que murió tu abuela para faltar a una reunión de trabajo aburrida.',
      'Una mentira inofensiva para salvar tu salud mental vale más que una junta inútil.',
      'Usar a tu abuela de excusa es tan bajo que mereces que te pregunten por el funeral.',
    ),
    _DilemaLocal(
      'Coartadas Perfectas',
      'Le dices a tu pareja que tu celular se quedó sin batería para no explicar dónde estuviste toda la noche.',
      'Una mentira chiquita evita una pelea grande: a veces la paz vale más que la verdad.',
      'Inventar excusas para evadir explicaciones es la antesala de mentiras más grandes.',
    ),
    // Caos Cotidiano
    _DilemaLocal(
      'Caos Cotidiano',
      'Tu amigo pide lo más caro del menú y luego exige dividir la cuenta en partes iguales.',
      'Dividir parejo es lo más práctico: nadie quiere sacar la calculadora en plena cena.',
      'Pedir langosta y pagar como si comieras ensalada es abuso de confianza con servilleta.',
    ),
    _DilemaLocal(
      'Caos Cotidiano',
      'Tu compañero de depa nunca paga su parte del internet, pero es el que más series descarga.',
      'El internet cuesta lo mismo lo use o no: que él lo aproveche no te cuesta nada extra.',
      'Usar sin pagar es vivir a costa de los demás. Que se conecte al wifi del vecino.',
    ),
    _DilemaLocal(
      'Caos Cotidiano',
      'Te prestaron dinero hace un año, no lo has devuelto y ya te fuiste de viaje dos veces.',
      'Las deudas entre amigos no tienen intereses ni prisa: quien presta sabe que hay riesgo.',
      'Si te alcanza para viajar, te alcanza para pagar. Eso no es deuda, es un robo lento.',
    ),
  ];

  static const List<_DilemaLocal> _senalados = [
    // Mal Menor
    _DilemaLocal(
      'Mal Menor',
      '¿Quién de esta mesa sacrificaría a un amigo para salvar a cinco desconocidos y dormiría tranquilo esa noche?',
    ),
    _DilemaLocal(
      'Mal Menor',
      '¿Quién de aquí delataría a un compañero de trabajo con tal de no perder su propio bono?',
    ),
    _DilemaLocal(
      'Mal Menor',
      '¿Quién de esta mesa salvaría primero su celular que la mascota de su roomie en un incendio?',
    ),
    // Doble Moral
    _DilemaLocal(
      'Doble Moral',
      '¿Quién de esta mesa critica a los que viven pegados al celular mientras revisa el suyo cada minuto?',
    ),
    _DilemaLocal(
      'Doble Moral',
      '¿Quién de aquí exige puntualidad a todo el mundo pero siempre llega veinte minutos tarde con una excusa?',
    ),
    _DilemaLocal(
      'Doble Moral',
      '¿Quién de esta mesa presume vida sana en redes y cena papas fritas en la cama a escondidas?',
    ),
    // Vínculos Líquidos
    _DilemaLocal(
      'Vínculos Líquidos',
      '¿Quién de aquí terminaría una relación por mensaje y subiría una historia esa misma noche?',
    ),
    _DilemaLocal(
      'Vínculos Líquidos',
      '¿Quién de aquí tiene un ex al que todavía le da like a todas sus fotos "por educación"?',
    ),
    _DilemaLocal(
      'Vínculos Líquidos',
      '¿Quién de esta mesa solo escribe cuando necesita un favor y desaparece cuando se lo pides tú?',
    ),
    // Tribunal Digital
    _DilemaLocal(
      'Tribunal Digital',
      '¿Quién de esta mesa ya tiene guardadas capturas de este grupo "por si acaso"?',
    ),
    _DilemaLocal(
      'Tribunal Digital',
      '¿Quién de aquí sería el primero en funar a un amigo en redes por un chisme sin confirmar?',
    ),
    _DilemaLocal(
      'Tribunal Digital',
      '¿Quién de esta mesa borraría una foto si no llega a 50 likes en la primera hora?',
    ),
    // Coartadas Perfectas
    _DilemaLocal(
      'Coartadas Perfectas',
      '¿Quién de aquí tiene siempre una excusa perfectamente ensayada para no ayudar en una mudanza?',
    ),
    _DilemaLocal(
      'Coartadas Perfectas',
      '¿Quién de esta mesa culparía al perro de cualquier cosa rota en la casa sin pestañear?',
    ),
    _DilemaLocal(
      'Coartadas Perfectas',
      '¿Quién de aquí cubriría a un amigo infiel inventando una noche entera de coartadas?',
    ),
    // Caos Cotidiano
    _DilemaLocal(
      'Caos Cotidiano',
      '¿Quién de esta mesa pide lo más caro y luego propone dividir la cuenta en partes iguales?',
    ),
    _DilemaLocal(
      'Caos Cotidiano',
      '¿Quién de aquí le debe dinero a alguien de esta mesa y finge que ya se le olvidó?',
    ),
    _DilemaLocal(
      'Caos Cotidiano',
      '¿Quién de esta mesa se come la comida ajena del refri y jura que no fue?',
    ),
  ];

  // --- Prompt 2 --------------------------------------------------------------

  static String veredicto({
    required Random random,
    required String modo,
    required String ganadorAlias,
    required Map<String, int> conteoVotos,
  }) {
    final maximo = conteoVotos.isEmpty ? 0 : conteoVotos.values.reduce(max);
    final empatados = conteoVotos.entries
        .where((e) => maximo > 0 && e.value == maximo)
        .length;
    final empate = maximo == 0 || empatados > 1;
    T elegir<T>(List<T> l) => l[random.nextInt(l.length)];

    if (modo == LlmGameMasterService.modoSenalados) {
      if (empate) {
        return 'La mesa no se puso de acuerdo ni para traicionar: empate entre $ganadorAlias. Todos culpables, nadie responsable.';
      }
      final votos = conteoVotos[ganadorAlias] ?? maximo;
      return elegir([
        '$ganadorAlias fue entregado sin juicio previo. $votos amigos acaban de confesar lo que realmente piensan.',
        'Con $votos votos, la mesa ya tenía la respuesta antes de leer la pregunta: $ganadorAlias.',
        'A $ganadorAlias lo señalaron tan rápido que parecía ensayado. Y probablemente lo estaba.',
      ]);
    }

    if (empate) {
      return elegir([
        'Empate perfecto. El público prefirió no comprometerse, igual que en sus relaciones.',
        'Nadie ganó. El jurado votó con la firmeza de un flan en plena licuadora.',
      ]);
    }
    final perdedor = conteoVotos.keys.firstWhere(
      (a) => a != ganadorAlias,
      orElse: () => 'el rival',
    );
    final g = conteoVotos[ganadorAlias] ?? maximo;
    final p = conteoVotos[perdedor] ?? 0;
    return elegir([
      '$ganadorAlias convenció a la mesa de algo indefendible. $perdedor sigue buscando el argumento que dejó en el estacionamiento.',
      '$ganadorAlias ganó $g a $p. A $perdedor le faltó convicción y le sobró sentido común.',
      'El público le compró el cuento a $ganadorAlias. $perdedor acaba de descubrir que tener razón no sirve de nada.',
    ]);
  }

  // --- Prompt 3 --------------------------------------------------------------

  /// Mayor `puntuacion`; desempates: intensidad y orden de sala.
  static _ResumenNormalizado protagonistaPorPuntuacion(
    List<_ResumenNormalizado> jugadores,
  ) {
    if (jugadores.isEmpty) {
      return const _ResumenNormalizado(
        playerId: '',
        alias: '',
        victorias: 0,
        debatesJugados: 0,
        senalamientos: 0,
        rondasSenalados: 0,
        coherencia: null,
      );
    }
    final orden = [...jugadores];
    orden.sort((a, b) {
      final p = b.puntuacion.compareTo(a.puntuacion);
      if (p != 0) return p;
      final i = b.intensidad.compareTo(a.intensidad);
      if (i != 0) return i;
      return jugadores.indexOf(a).compareTo(jugadores.indexOf(b));
    });
    return orden.first;
  }

  static DiagnosticoGenerado diagnostico({
    required Random random,
    required List<_ResumenNormalizado> jugadores,
  }) {
    final e = protagonistaPorPuntuacion(jugadores);
    final id = _elegirPersonaje(random, e);
    final arquetipo = DiagnosisCatalog.getById(id);
    final usadas = <String>{};
    return DiagnosticoGenerado(
      protagonistaId: e.playerId,
      personajeId: id,
      diagnostico: '${arquetipo.descripcionDemo} ${_remate(e)}',
      fraseLapidaria: _frases[id] ?? '"Sin comentarios."',
      secundarios: [
        for (final r in jugadores)
          if (r.playerId != e.playerId)
            ComentarioSecundario(
              playerId: r.playerId,
              comentario: comentarioSecundario(random, r, usadas),
            ),
      ],
      fuente: FuenteGameMaster.bancoLocal,
    );
  }

  /// 1–2 líneas que se burlan de lo poco memorable que fue el jugador. Evita
  /// repetir plantilla dentro de la misma mesa mientras haya opciones.
  static String comentarioSecundario(
    Random random,
    _ResumenNormalizado r,
    Set<String> usadas,
  ) {
    final a = r.alias;
    final candidatas = <String>[
      if (r.debatesJugados == 0 && r.senalamientos == 0)
        '$a pasó la partida en modo avión: ni subió al estrado ni la mesa se acordó de señalarlo.',
      if (r.debatesJugados > 0 && r.victorias == 0)
        '$a debatió ${r.debatesJugados} ${r.debatesJugados == 1 ? 'vez' : 'veces'} y no convenció ni a su reflejo. Ni para arquetipo alcanzó.',
      if (r.victorias > 0)
        '$a ganó ${r.victorias} ${r.victorias == 1 ? 'debate' : 'debates'} sin que nadie lo notara. Lo eficiente no vende cartas.',
      if (r.senalamientos > 0)
        'La mesa señaló a $a, pero ni así logró ser memorable. Otra partida y quizá te ganes un personaje.',
      'Expediente archivado por falta de pruebas: $a fue demasiado normal para esta mesa. Revancha obligatoria.',
      '$a jugó con el perfil de un mueble elegante: presente, correcto e invisible. La próxima, ensúciate.',
      'El Game Master buscó algo que decir sobre $a y se quedó dormido. Vuelve a jugar y dale material.',
    ];
    // Orden aleatorio; se toma la primera plantilla que nadie de la mesa haya
    // recibido (se compara sin el alias).
    candidatas.shuffle(random);
    final elegida = candidatas.firstWhere(
      (t) => !usadas.contains(t.replaceAll(a, '\u0000')),
      orElse: () => candidatas.first,
    );
    usadas.add(elegida.replaceAll(a, '\u0000'));
    return elegida;
  }

  /// Se sortea entre los 3 perfiles que mejor encajan con su partida, para que
  /// el mismo estilo de juego no produzca siempre la misma carta.
  static String _elegirPersonaje(Random random, _ResumenNormalizado e) {
    final preferidos = <String>[];
    final v = e.victorias;
    final s = e.senalamientos;
    final coherenciaAlta = e.coherencia != null && e.coherencia! >= 75;
    final coherenciaBaja = e.coherencia != null && e.coherencia! <= 34;

    if (v >= 2 && s == 0) {
      preferidos.addAll([
        'martillo_sin_piedad',
        'abogado_diablo',
        'operador_tranvias',
      ]);
    }
    if (v >= 1 && s >= 1) {
      preferidos.addAll(['cinico_barril', 'principe_sombras']);
    }
    if (s >= 2) {
      preferidos.addAll(['arquitecto_coartadas', 'pesimista_profesional']);
    }
    if (s == 1 && v == 0) {
      preferidos.addAll(['pesimista_profesional', 'sindicalista_caos']);
    }
    if (e.debatesJugados > 0 && v == 0) {
      preferidos.addAll(['rebelde_absurdo', 'sindicalista_caos']);
    }
    if (v == 1 && s == 0) {
      preferidos.addAll(['abogado_diablo', 'calculadora_humana']);
    }
    if (coherenciaAlta) {
      preferidos.addAll(['tribalista_incondicional', 'nino_estrellitas']);
    }
    if (coherenciaBaja) {
      preferidos.addAll(['vigilante_panoptico', 'amante_liquido']);
    }
    if (s == 0 && v == 0) {
      preferidos.addAll(['nino_estrellitas', 'vigilante_panoptico']);
    }
    preferidos.addAll([
      'detective_excusas',
      'policia_moral',
      'calculadora_humana',
      'operador_tranvias',
      'amante_liquido',
    ]);

    final unicos = <String>[];
    for (final id in preferidos) {
      if (!unicos.contains(id) && DiagnosisCatalog.characters.containsKey(id)) {
        unicos.add(id);
      }
    }
    if (unicos.isEmpty) return LlmGameMasterService.personajePorDefecto;
    final top = unicos.take(3).toList();
    return top[random.nextInt(top.length)];
  }

  static String _remate(_ResumenNormalizado e) {
    final debates = e.debatesJugados == 0
        ? 'Nunca subiste al estrado'
        : 'Ganaste ${e.victorias} de ${e.debatesJugados} '
              '${e.debatesJugados == 1 ? 'debate' : 'debates'}';
    final senal = e.senalamientos == 0
        ? 'la mesa jamás te señaló'
        : 'la mesa te señaló en ${e.senalamientos} '
              '${e.senalamientos == 1 ? 'ronda' : 'rondas'}';
    return '$debates y $senal.';
  }

  static const Map<String, String> _frases = {
    'abogado_diablo': '"Si es indefendible, es mío."',
    'policia_moral': '"Las reglas son sagradas. Salvo las mías."',
    'calculadora_humana': '"Te traicioné, pero por el bien de todos."',
    'martillo_sin_piedad': '"Tu argumento lloraba. Yo no."',
    'pesimista_profesional': '"Ya sabía que me iban a señalar."',
    'amante_liquido': '"Mi postura dura lo que dura la ronda."',
    'vigilante_panoptico': '"No hablé. Pero lo vi todo."',
    'sindicalista_caos': '"Si pierdo yo, perdió el sistema."',
    'rebelde_absurdo': '"Todo es ridículo. Por eso lo defiendo."',
    'detective_excusas': '"Tu coartada tiene agujeros."',
    'operador_tranvias': '"Cinco o uno. Ya jalé la palanca."',
    'tribalista_incondicional': '"Primero mis amigos, después la lógica."',
    'nino_estrellitas': '"Lo importante es que nadie se enoje."',
    'arquitecto_coartadas': '"No fui yo, fueron las circunstancias."',
    'principe_sombras': '"Yo solo hice una pregunta inocente."',
    'cinico_barril': '"Me reí de todos y aun así me votaron."',
  };
}
