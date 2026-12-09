import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/constants/diagnosis_catalog.dart';

/// Proveedor que produjo una respuesta del Game Master.
enum FuenteGameMaster { groq, openRouter, bancoLocal }

/// Metadatos de auditoría de una llamada al Game Master: quién respondió,
/// con qué modelo y cuánto tardó. Se publica en Firebase como `meta_llm`.
@immutable
class MetaLlm {
  /// `generarRonda`, `generarVeredictoRonda` o `generarDiagnosticoFinal`.
  final String operacion;
  final FuenteGameMaster fuente;

  /// Modelo remoto que respondió; cadena vacía en el banco local.
  final String modelo;

  /// Remoto: duración de la llamada que tuvo éxito. Banco local: tiempo total
  /// hasta caer al respaldo (0 sin claves).
  final int latenciaMs;
  final bool exitoRemoto;

  const MetaLlm({
    required this.operacion,
    required this.fuente,
    required this.modelo,
    required this.latenciaMs,
    required this.exitoRemoto,
  });

  Map<String, Object?> toMap() => {
    'operacion': operacion,
    'fuente': fuente.name,
    'modelo': modelo,
    'latencia_ms': latenciaMs,
    'exito_remoto': exitoRemoto,
  };

  /// Inverso de [toMap] (invitados que leen `meta_llm` de Firebase). `null`
  /// si el mapa no trae una `fuente` reconocible.
  static MetaLlm? desdeMapa(Map<String, dynamic>? m) {
    if (m == null) return null;
    final fuente = FuenteGameMaster.values
        .where((f) => f.name == m['fuente'])
        .firstOrNull;
    if (fuente == null) return null;
    return MetaLlm(
      operacion: '${m['operacion'] ?? ''}',
      fuente: fuente,
      modelo: '${m['modelo'] ?? ''}',
      latenciaMs: (m['latencia_ms'] as num?)?.toInt() ?? 0,
      exitoRemoto: m['exito_remoto'] == true,
    );
  }

  /// Texto corto para la etiqueta de depuración, p. ej.
  /// `GROQ · 120B · 680ms` o `BANCO LOCAL`.
  String get etiqueta {
    if (fuente == FuenteGameMaster.bancoLocal) return 'BANCO LOCAL';
    final proveedor = fuente == FuenteGameMaster.groq ? 'GROQ' : 'OPENROUTER';
    final tamano = RegExp(r'(\d+)b', caseSensitive: false).firstMatch(modelo);
    final nombre = tamano != null
        ? '${tamano.group(1)}B'
        : modelo.split('/').last.toUpperCase();
    return '$proveedor · $nombre · ${latenciaMs}ms';
  }

  @override
  String toString() => 'MetaLlm(${toMap()})';
}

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

  /// Auditoría de la llamada que produjo esta ronda.
  final MetaLlm? meta;

  const RondaGenerada({
    required this.categoria,
    required this.dilema,
    required this.posturaDefensor,
    required this.posturaDetractor,
    required this.fuente,
    this.meta,
  });

  RondaGenerada conMeta(MetaLlm meta) => RondaGenerada(
    categoria: categoria,
    dilema: dilema,
    posturaDefensor: posturaDefensor,
    posturaDetractor: posturaDetractor,
    fuente: fuente,
    meta: meta,
  );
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

  /// Auditoría de la llamada que produjo este diagnóstico.
  final MetaLlm? meta;

  const DiagnosticoGenerado({
    required this.protagonistaId,
    required this.personajeId,
    required this.diagnostico,
    required this.fraseLapidaria,
    required this.secundarios,
    required this.fuente,
    this.meta,
  });

  DiagnosticoGenerado conMeta(MetaLlm meta) => DiagnosticoGenerado(
    protagonistaId: protagonistaId,
    personajeId: personajeId,
    diagnostico: diagnostico,
    fraseLapidaria: fraseLapidaria,
    secundarios: secundarios,
    fuente: fuente,
    meta: meta,
  );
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

  /// Modelo para un único reintento ante `429`, `5xx` o una respuesta que no
  /// cumple el contrato (`FormatException`). Solo Groq.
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
  // En web las claves se ignoran siempre: la web solo es cliente invitado
  // (nunca llama al LLM) y `kIsWeb` es constante, así que aunque se compile
  // con `--dart-define-from-file=env.json` las claves no llegan al JS.
  static const String _groqApiKey = kIsWeb
      ? ''
      : String.fromEnvironment('GROQ_API_KEY');
  static const String _openRouterApiKey = kIsWeb
      ? ''
      : String.fromEnvironment('OPENROUTER_API_KEY');

  static const String _groqUrl =
      'https://api.groq.com/openai/v1/chat/completions';

  /// Modelo principal de Groq, configurable con `GROQ_MODEL` en `env.json`.
  static const String _groqModel = String.fromEnvironment(
    'GROQ_MODEL',
    defaultValue: _groqModeloPorDefecto,
  );
  static const String _groqModeloPorDefecto = 'openai/gpt-oss-120b';

  /// Reintento único en Groq ante `429`, `5xx` o `FormatException` del
  /// modelo principal.
  static const String _groqModeloRespaldo = 'openai/gpt-oss-20b';
  static const String _openRouterUrl =
      'https://openrouter.ai/api/v1/chat/completions';

  /// Enrutador de OpenRouter que elige un modelo `:free` activo (el slug
  /// fijo `meta-llama/llama-3.3-70b-instruct:free` fue retirado y daba 404).
  static const String _openRouterModelo = 'openrouter/free';

  static const double temperatura = 0.75;
  static const Duration timeout = Duration(seconds: 10);

  /// Tope de tokens de salida. Los modelos `gpt-oss` razonan antes de
  /// responder y ese razonamiento consume del mismo presupuesto: con menos de
  /// 1024 el JSON final puede quedar truncado.
  static const int maxTokens = 2048;

  /// Tope del diagnóstico final (Prompt 3). Con 11 jugadores el JSON lleva
  /// 10 comentarios en `secundarios` (hasta ~1 400 caracteres) más el
  /// protagonista y el razonamiento de `gpt-oss`: se da más margen que a las
  /// rondas (mínimo exigido: 1 600).
  static const int maxTokensDiagnostico = 3072;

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
  static const int maxFraseLapidaria = 80;

  static const String opRonda = 'generarRonda';
  static const String opVeredicto = 'generarVeredictoRonda';
  static const String opDiagnostico = 'generarDiagnosticoFinal';

  final http.Client _cliente;
  final bool _clientePropio;
  final Random _random;
  final List<_Proveedor> _proveedores;

  static bool _avisoSinClaves = false;

  /// Último [MetaLlm] registrado por operación.
  final Map<String, MetaLlm> _ultimaMeta = {};

  /// Auditoría de la última llamada a [generarRonda].
  MetaLlm? get ultimaMetaRonda => _ultimaMeta[opRonda];

  /// Auditoría de la última llamada a [generarVeredictoRonda].
  MetaLlm? get ultimaMetaVeredicto => _ultimaMeta[opVeredicto];

  /// Auditoría de la última llamada a [generarDiagnosticoFinal].
  MetaLlm? get ultimaMetaDiagnostico => _ultimaMeta[opDiagnostico];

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
    if (!tieneProveedorRemoto) {
      return _sinClaves(opRonda, local(), adjuntar: _metaRonda);
    }

    final historial = historialDilemas.map(_normalizar).toSet();
    return _conRespaldo(
      operacion: opRonda,
      adjuntar: _metaRonda,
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

  static RondaGenerada _metaRonda(RondaGenerada r, MetaLlm m) => r.conMeta(m);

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
    var dilema = _texto(
      json,
      'dilema',
      senalados ? maxDilemaSenalados : maxDilema,
    );
    _sinTeoria(dilema);

    if (senalados) {
      // Tolerancia: "Quién de ustedes...?" / "A quién de...?" sin el signo
      // de apertura.
      if (_inicioSinApertura.hasMatch(dilema)) dilema = '¿$dilema';
      // Pregunta directa al grupo: empieza con "¿Quién" o "¿A quién", termina
      // en "?" y no es una pregunta hipotética o impersonal.
      if (_preguntaImpersonal.hasMatch(dilema) ||
          !_inicioSenalamiento.hasMatch(dilema) ||
          !dilema.endsWith('?')) {
        throw FormatException('Señalados inválido: "$dilema"');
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

  /// Inicio de una pregunta de señalamiento: `¿Quién...` o `¿A quién...`
  /// (sin distinguir mayúsculas; acepta `quien` sin tilde). Cubre "¿Quién de
  /// esta mesa / de aquí / de ustedes / del grupo / en esta mesa...",
  /// "¿A quién de...?" y "¿Quién sería capaz...?".
  static final RegExp _inicioSenalamiento = RegExp(
    r'^¿(a\s+)?qui[eé]n(?!\p{L})',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _inicioSinApertura = RegExp(
    r'^(a\s+)?qui[eé]n(?!\p{L})',
    caseSensitive: false,
    unicode: true,
  );

  /// Preguntas hipotéticas o impersonales que no señalan a nadie de la mesa
  /// ("¿Qué harías si...?", "¿Está bien...?", "¿Es correcto...?",
  /// "¿Crees que...?", "¿Alguna vez...?"), y "¿Quién crees que...?", que pide
  /// una opinión en lugar de señalar.
  static final RegExp _preguntaImpersonal = RegExp(
    r'^¿?\s*(qu[eé]\s+har[ií]as|est[aá]\s+bien|es\s+correcto|crees\s+que'
    r'|alguna\s+vez|(a\s+)?qui[eé]n\s+crees\s+que)(?!\p{L})',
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
    if (!tieneProveedorRemoto) return _sinClaves(opVeredicto, local());

    return _conRespaldo(
      operacion: opVeredicto,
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
    // debates jugados, coherencia y azar). El modelo solo lo describe.
    final protagonista = _BancoLocal.protagonistaPorPuntuacion(
      jugadores,
      random: _random,
    );
    final protaId = protagonista.playerId;

    DiagnosticoGenerado local() => _BancoLocal.diagnostico(
      random: _random,
      jugadores: jugadores,
      protagonista: protagonista,
    );
    if (jugadores.isEmpty || !tieneProveedorRemoto) {
      return _sinClaves(opDiagnostico, local(), adjuntar: _metaDiagnostico);
    }

    return _conRespaldo(
      operacion: opDiagnostico,
      adjuntar: _metaDiagnostico,
      topeTokens: maxTokensDiagnostico,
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

        // Un personaje fuera de catálogo invalida toda la respuesta: el texto
        // se escribió para un personaje que la carta no puede mostrar.
        final personaje = prota['personaje_id'];
        final personajeId = personaje is String
            ? personaje.trim().toLowerCase()
            : '';
        if (!DiagnosisCatalog.characters.containsKey(personajeId)) {
          throw const FormatException('personaje_id fuera de catálogo');
        }

        final diagnostico = _texto(prota, 'diagnostico', maxDiagnostico);
        final frase = _texto(prota, 'frase_lapidaria', maxFraseLapidaria);
        if (frase.split(RegExp(r'\s+')).length > maxPalabrasFrase + 2) {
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
          personajeId: personajeId,
          diagnostico: diagnostico,
          fraseLapidaria: _entreComillas(frase),
          secundarios: secundarios,
          fuente: fuente,
        );
      },
      local: local,
    );
  }

  static DiagnosticoGenerado _metaDiagnostico(
    DiagnosticoGenerado d,
    MetaLlm m,
  ) => d.conMeta(m);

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

  Future<T> _sinClaves<T>(
    String operacion,
    T valor, {
    T Function(T valor, MetaLlm meta)? adjuntar,
  }) {
    if (!_avisoSinClaves) {
      _avisoSinClaves = true;
      debugPrint(
        '[LlmGameMaster] Sin GROQ_API_KEY ni OPENROUTER_API_KEY '
        '(--dart-define-from-file=env.json): se usa el banco local.',
      );
    }
    final meta = MetaLlm(
      operacion: operacion,
      fuente: FuenteGameMaster.bancoLocal,
      modelo: '',
      latenciaMs: 0,
      exitoRemoto: false,
    );
    return SynchronousFuture<T>(_registrar(meta, valor, adjuntar));
  }

  /// Guarda [meta] como la última de su operación y la adjunta al resultado.
  T _registrar<T>(
    MetaLlm meta,
    T valor,
    T Function(T valor, MetaLlm meta)? adjuntar,
  ) {
    _ultimaMeta[meta.operacion] = meta;
    return adjuntar == null ? valor : adjuntar(valor, meta);
  }

  /// Intenta cada proveedor en orden (Groq → OpenRouter). Un timeout, un
  /// error HTTP, JSON inválido o una respuesta que no cumple el contrato pasan
  /// al siguiente; si todos fallan, devuelve [local]. Ante `429`, `5xx` o
  /// [FormatException] del modelo principal se reintenta una vez con
  /// `modeloRespaldo`. Cada intento se mide y se registra en consola, y el
  /// resultado lleva su [MetaLlm] (ver [adjuntar] y `ultimaMeta*`).
  Future<T> _conRespaldo<T>({
    required String operacion,
    required String system,
    required Map<String, dynamic> user,
    required T Function(Map<String, dynamic> json, FuenteGameMaster fuente)
    parsear,
    required T Function() local,
    T Function(T valor, MetaLlm meta)? adjuntar,
    int topeTokens = maxTokens,
  }) async {
    final total = Stopwatch()..start();
    for (final proveedor in _proveedores) {
      final modelos = [proveedor.modelo, ?proveedor.modeloRespaldo];
      for (var i = 0; i < modelos.length; i++) {
        final modelo = modelos[i];
        final reloj = Stopwatch()..start();
        try {
          final r = await _llamar(proveedor, modelo, system, user, topeTokens);
          final valor = parsear(r.json, r.fuente);
          final ms = reloj.elapsedMilliseconds;
          debugPrint(
            '[LlmGameMaster] OK $operacion | ${proveedor.nombre} ($modelo) | '
            '${ms}ms | ${jsonEncode(r.json)}',
          );
          final meta = MetaLlm(
            operacion: operacion,
            fuente: r.fuente,
            modelo: modelo,
            latenciaMs: ms,
            exitoRemoto: true,
          );
          return _registrar<T>(meta, valor, adjuntar);
        } catch (e) {
          debugPrint(
            '[LlmGameMaster] $operacion vía ${proveedor.nombre} ($modelo) | '
            '${reloj.elapsedMilliseconds}ms: $e',
          );
          // 429/5xx o una respuesta fuera de contrato justifican el reintento
          // con el modelo de respaldo; cualquier otro fallo (timeout, red,
          // 4xx) pasa directo al siguiente proveedor.
          final reintentar =
              (e is _ErrorHttp && e.reintentable) || e is FormatException;
          if (!reintentar) break;
        }
      }
    }
    final T valor;
    try {
      valor = local();
    } catch (e) {
      // El banco local es estático; esto solo cubriría un error de programación.
      debugPrint('[LlmGameMaster] $operacion: fallo del banco local: $e');
      rethrow;
    }
    final ms = total.elapsedMilliseconds;
    debugPrint('[LlmGameMaster] FALLBACK $operacion | bancoLocal | ${ms}ms');
    final meta = MetaLlm(
      operacion: operacion,
      fuente: FuenteGameMaster.bancoLocal,
      modelo: '',
      latenciaMs: ms,
      exitoRemoto: false,
    );
    return _registrar<T>(meta, valor, adjuntar);
  }

  Future<_RespuestaRemota> _llamar(
    _Proveedor p,
    String modelo,
    String system,
    Map<String, dynamic> user,
    int topeTokens,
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
              'max_completion_tokens': topeTokens
            else
              'max_tokens': topeTokens,
            // Razonamiento breve en gpt-oss: menos latencia frente al timeout.
            if (modelo.startsWith('openai/gpt-oss')) 'reasoning_effort': 'low',
            // Solo Groq: varios modelos `:free` de OpenRouter rechazan
            // `response_format`; ahí basta con [extraerJson].
            if (p.fuente == FuenteGameMaster.groq)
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

  /// Los 14 pensadores oficiales de Absurd APP. Durante las rondas no puede
  /// aparecer ninguno (ni por nombre completo ni por apellido suelto).
  static const List<String> pensadoresOficiales = [
    'Immanuel Kant',
    'John Stuart Mill',
    'Joshua Greene',
    'Lawrence Kohlberg',
    'Jonathan Haidt',
    'Michel Foucault',
    'Friedrich Nietzsche',
    'Karl Marx',
    'Zygmunt Bauman',
    'Albert Bandura',
    'Albert Camus',
    'Arthur Schopenhauer',
    'Jean-Paul Sartre',
    'Simone de Beauvoir',
  ];

  /// Nombre completo + apellido suelto (si tiene al menos 4 letras) de cada
  /// pensador oficial y de cada `filosofo` del catálogo de diagnóstico.
  static Set<String> get _nombresProhibidos => {
    for (final nombre in [
      ...pensadoresOficiales,
      ...DiagnosisCatalog.characters.values.map((c) => c.filosofo),
    ]) ...[
      nombre.trim(),
      if (nombre.trim().split(RegExp(r'\s+')).last.length >= 4)
        nombre.trim().split(RegExp(r'\s+')).last,
    ],
  };

  static final List<RegExp> _teoria = [
    for (final nombre in _nombresProhibidos)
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
    'Mal Menor': 'Enfrenta la brutalidad del cálculo frío frente al vínculo humano: decidir a quién destruir, traicionar o dejar caer cuando salvar a todos es imposible; romper una promesa o traicionar a uno para evitar un daño mayor al grupo; elegir entre obedecer la norma por miedo al castigo, buscar aprobación social o sostener un principio propio cuando nadie mira; y el cálculo frío de poder y eficacia que pone el resultado práctico por encima de los escrúpulos tradicionales, donde el fin justifica los medios si se conserva el control. Aterrízalo en ascensos laborales, secretos familiares, dinero compartido o crisis de equipo, encubrimientos graves entre amigos, sabotajes silenciosos, deudas impagables o decisiones irreversibles donde tu lealtad tiene un precio.',
    'Doble Moral': 'Expón la incoherencia entre el discurso público y la conducta privada: exigir reglas universales a los demás mientras uno se fabrica una excepción cómoda; personas que predican empatía, justicia o lealtad absoluta mientras cometen en secreto exactamente lo que condenan; disfrazar el resentimiento o la envidia de superioridad moral; y caer en la "mala fe", autoengañándose para fingir que no tenías otra opción cuando en realidad elegiste tu conveniencia. Aterrízalo en relaciones de pareja, política cotidiana, críticas entre amigos o privilegios laborales, juicios implacables hacia errores que tú mismo cometes.',
    'Vínculos Líquidos': 'Explora la fragilidad afectiva y el intercambio utilitario en las relaciones modernas: tratar amistades, parejas o contactos como vínculos desechables sin compromiso que se mantienen solo mientras son rentables, cómodos o entretenidos; reducir el afecto a transacciones de estatus, favores o estabilidad económica y cortar lazos de golpe para evitar el desgaste emocional.',
    'Tribunal Digital': 'Retrata la vigilancia mutua y el moralismo tribal en la vida conectada: el panóptico cotidiano donde todos se observan, guardan evidencia y autocensuran por miedo al escrutinio; los juicios viscerales e impulsivos donde la razón solo sirve para justificar la indignación del grupo, exhibir fallos ajenos o comprar validación pública con poses virtuosas, y convertir el dolor, la intimidad o la caída de un conocido en entretenimiento y moneda de validación social.',
    'Coartadas Perfectas': 'Disecciona los mecanismos de desconexión moral y autojustificación: usar eufemismos para maquillar una deslealtad, diluir la culpa diciendo "todos lo hacen", culpar a las circunstancias o a la víctima, y construir argumentos impecables a posteriori para absolverse de un acto egoísta sin sentir remordimiento.',
    'Caos Cotidiano': 'Confronta el absurdo de las convenciones sociales, el egoísmo instintivo y la evasión de responsabilidad: desnudar lo ridículo de las cortesías forzadas en la convivencia diaria, despreciar sin pudor la etiqueta y las apariencias sociales para vivir sin fingir, anteponer el impulso o comodidad individual sobre el bienestar del grupo, y huir de la libertad adulta delegando en otros las consecuencias de las propias decisiones.',
  };

  static const String promptRonda = '''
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
{"dilema": "string", "postura_defensor": "string", "postura_detractor": "string"}''';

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
3. Menciona el alias de quien ganó el debate o recibió más señalamientos, usando redacción neutra sin asumir su género por el alias (evita "el ganador/a" o "el señalado/a"; usa "la mesa señaló a <alias>", "<alias> convenció", etc.). Si hubo empate, señala la tibieza de la mesa por evitar tomar partido.
4. Sin moralejas, consejos ni lecciones.
5. PROHIBIDO mencionar filósofos, autores o teoría académica.
6. Español latinoamericano coloquial y adulto.

Responde únicamente con un objeto JSON válido, sin texto adicional:
{"veredicto": "string"}''';

  /// Perfil de conducta de referencia de cada `personaje_id` (mismo orden y
  /// claves que [DiagnosisCatalog.characters]).
  static const Map<String, String> perfilesPersonaje = {
    'abogado_diablo': 'defiende posturas moralmente incómodas usando la autonomía individual como coartada',
    'policia_moral': 'exige reglas universales al grupo mientras se concede excepciones privadas',
    'calculadora_humana': 'justifica cualquier daño cercano apelando a un beneficio mayor calculado',
    'martillo_sin_piedad':
        'desmonta argumentos emocionales con lógica fría y sin concesiones',
    'pesimista_profesional': 'asume la derrota o el señalamiento como confirmación del egoísmo ajeno',
    'amante_liquido': 'evita compromisos duraderos y cambia de lealtad según la conveniencia de cada ronda',
    'vigilante_panoptico': 'observa en silencio y usa su voto para castigar al que intenta destacarse',
    'sindicalista_caos': 'cuestiona la legitimidad del grupo cuando pierde o articula alianzas contra el líder',
    'rebelde_absurdo': 'sostiene posturas imposibles con lucidez irónica frente al absurdo de la norma',
    'detective_excusas':
        'expone en Señalados las racionalizaciones y autoengaños de la mesa',
    'operador_tranvias':
        'resuelve dilemas de daño inevitable sin culpa ni vacilación emocional',
    'tribalista_incondicional': 'prioriza la lealtad al círculo cercano por encima de cualquier coherencia lógica',
    'nino_estrellitas':
        'mantiene una neutralidad calculada para salir sin rasguños de toda fricción',
    'arquitecto_coartadas': 'acumula señalamientos pero diluye su responsabilidad culpando al contexto',
    'principe_sombras': 'influye en la percepción de la mesa sin exponerse directamente en el estrado',
    'cinico_barril': 'ridiculiza la solemnidad moral de la mesa y aun así capitaliza los votos',
  };

  static String get _catalogoParaPrompt => [
    for (final c in DiagnosisCatalog.characters.values)
      '  - ${c.id} (${c.titulo}; pensador asociado: ${c.filosofo}): '
          '${perfilesPersonaje[c.id] ?? ''}.',
  ].join('\n');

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
- "diagnostico": 2 o 3 oraciones de humor negro seco (máximo 300 caracteres) en segunda persona que revelen su arquitectura moral a partir de sus datos reales. Usa lenguaje neutro sin asumir el género del jugador por su alias (evita pronombres como él/ella/lo/la y adjetivos con marca de género como señalado/a). Puedes mencionar al pensador asociado a su personaje; a ningún otro autor.
- "frase_lapidaria": frase en primera persona y género neutro, máximo 8 palabras, sin comillas.

PASO 2. SECUNDARIOS (todos los jugadores excepto el protagonista, sin omitir a ninguno):
- "comentario": 1 o 2 líneas (máximo 140 caracteres) con ironía seca que incluyan su alias y expliquen por qué pasó demasiado desapercibido en la mesa para merecer una carta, apoyándote en sus datos. Redacta en género neutro (no asumas el género por el alias; usa construcciones como "la mesa le señaló", "su paso", "su postura", nunca "lo señalaron" ni "pasó desapercibido/a"). No repitas la misma idea entre jugadores.

Español latinoamericano coloquial y adulto. Responde únicamente con un objeto JSON válido, sin texto adicional:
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
/// contratos, marcos teóricos y reglas de tono que los prompts.
class _BancoLocal {
  _BancoLocal._();

  // --- Prompt 1 --------------------------------------------------------------

  static RondaGenerada ronda({
    required String modo,
    required String categoria,
    required List<String> historial,
  }) {
    final pool = modo == LlmGameMasterService.modoSenalados
        ? _senalados
        : _debate;
    final usados = historial.map(LlmGameMasterService._normalizar).toSet();
    final disponibles = pool.where(
      (d) => !usados.contains(LlmGameMasterService._normalizar(d.dilema)),
    );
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
    // Mal Menor (Mill, Greene, Kohlberg)
    _DilemaLocal(
      'Mal Menor',
      'Ocultas que el nuevo socio de tu mejor amigo ya estafó antes, porque esa inversión salva los empleos de diez personas.',
      'Diez familias comiendo pesan más que la ingenuidad de un amigo; a veces hacer lo correcto exige ensuciarse.',
      'Decidir quién merece salir herido no te vuelve sabio, te vuelve cómplice de una traición calculada.',
    ),
    _DilemaLocal(
      'Mal Menor',
      'Descubres que la pareja de tu mejor amistad le engaña y decides callarlo porque destaparlo destruiría la vida estable que tiene.',
      'Destruir la vida estable de alguien solo para quedar con la conciencia limpia por decir la verdad es crueldad innecesaria.',
      'Administrar la verdad ajena como si su destino te perteneciera es tratar a tu amistad como a alguien incapaz de decidir.',
    ),
    _DilemaLocal(
      'Mal Menor',
      'Delatas en anónimo el fraude académico de tu amigo para evitar que anulen el proyecto de graduación de todo el equipo.',
      'Sacrificar a quien hizo trampa para salvar el esfuerzo honesto de cuatro personas es pura justicia.',
      'Entregar a un amigo por la espalda para blindar tu título es convertir la lealtad en moneda de cambio.',
    ),
    // Doble Moral (Kant, Nietzsche, Sartre)
    _DilemaLocal(
      'Doble Moral',
      'Exiges transparencia total a tu pareja, pero ocultas conversaciones comprometedoras alegando que son "asuntos privados".',
      'La privacidad no es infidelidad; cada quien necesita un espacio propio aunque pida claridad en lo importante.',
      'Convertir en delito en el otro lo que en ti llamas "intimidad" es la definición exacta de hipocresía.',
    ),
    _DilemaLocal(
      'Doble Moral',
      'Criticas en cada reunión el nepotismo y los contactos, pero aceptas un puesto público gracias al favor de un familiar.',
      'Rechazar una oportunidad por orgullo no cambia el sistema; cualquiera aprovecharía la ventaja si la tuviera.',
      'Tu discurso contra el privilegio duró exactamente lo que tardaron en ofrecerte una parte del pastel.',
    ),
    _DilemaLocal(
      'Doble Moral',
      'Sermoneas a tus amigos sobre responsabilidad afectiva mientras desapareces semanas sin responder mensajes difíciles.',
      'Saber qué es lo sano en teoría no te vuelve inmune al agobio; todos fallamos en lo que predicamos.',
      'Usar vocabulario emocional para exigir empatía y luego huir como cobarde es pura fachada moral.',
    ),
    // Vínculos Líquidos (Bauman, Marx)
    _DilemaLocal(
      'Vínculos Líquidos',
      'Cortas una amistad de años sin explicación porque su crisis personal empezó a exigirte tiempo que prefieres invertir en ti.',
      'Nadie está obligado a cargar problemas ajenos; cuidar tu paz mental también implica soltar vínculos pesados.',
      'Tratar a los amigos como suscripciones que cancelas cuando dejan de entretenerte es puro egoísmo.',
    ),
    _DilemaLocal(
      'Vínculos Líquidos',
      'Mantienes activa una relación sin futuro solo porque compartir renta y gastos te permite mantener tu nivel de vida.',
      'Mientras ambos obtengan estabilidad y compañía, el acuerdo funciona; el romanticismo no paga alquileres.',
      'Usar el afecto ajeno como subsidio financiero mientras buscas algo mejor es deshumanizar a tu pareja.',
    ),
    _DilemaLocal(
      'Vínculos Líquidos',
      'Terminas una relación seria por mensaje de texto y bloqueas todo contacto para evitar una conversación incómoda.',
      'Cuando una decisión es definitiva, alargar el cierre solo alimenta el drama; cortar rápido es más limpio.',
      'Ahorrarte la incomodidad de dar la cara demuestra que el otro siempre fue descartable para ti.',
    ),
    // Tribunal Digital (Foucault, Haidt)
    _DilemaLocal(
      'Tribunal Digital',
      'Compartes en un grupo privado capturas de la crisis de un conocido para indignarte colectivamente y ganar simpatía.',
      'Comentar lo que alguien expone en público no es delito; todos necesitamos desahogarnos con nuestro círculo.',
      'Disfrazar el chisme de preocupación moral para sentirte superior en grupo es crueldad de vitrina.',
    ),
    _DilemaLocal(
      'Tribunal Digital',
      'Te sumas al linchamiento digital contra un desconocido por un clip fuera de contexto sin verificar qué ocurrió antes.',
      'Cuando una conducta parece abusiva, reaccionar rápido envía un mensaje claro; no hace falta ser juez.',
      'Linchar por impulso para sumar puntos morales en redes te convierte en verdugo sin expediente.',
    ),
    _DilemaLocal(
      'Tribunal Digital',
      'Publicas una buena acción anónima que hiciste por un amigo dejando pistas obvias para que todos sepan que fuiste tú.',
      'Ayudar sigue siendo ayudar aunque te reconozcan; pretender pureza absoluta es pura pose.',
      'Si necesitas audiencia para ser generoso, no ayudaste a tu amigo: compraste aplausos a su costa.',
    ),
    // Coartadas Perfectas (Bandura, Haidt)
    _DilemaLocal(
      'Coartadas Perfectas',
      'Convences a tu amigo de que le oculte una infidelidad a su pareja argumentando que confesar solo aliviaría su culpa.',
      'Confesar un error puntual destruye una relación estable solo para que el culpable duerma tranquilo.',
      'Llamar "protección" a una mentira sostenida es manipular la realidad para seguir disfrutando la ventaja.',
    ),
    _DilemaLocal(
      'Coartadas Perfectas',
      'Justificas haberte quedado con el crédito de una idea ajena diciendo que "sin tu ejecución nunca habría existido".',
      'Las ideas sueltas no valen nada; quien las aterriza y asume el riesgo merece el reconocimiento.',
      'Reescribir la historia para adueñarte del trabajo ajeno es robo con buena oratoria.',
    ),
    _DilemaLocal(
      'Coartadas Perfectas',
      'Aceptas un favor de alguien que sabes que está enamorado de ti, convenciéndote de que "nunca prometiste nada".',
      'Cada adulto es responsable de sus expectativas; aceptar ayuda sin mentir no te vuelve manipulador.',
      'Explotar la ilusión ajena detrás de una ambigüedad calculada es aprovecharte sin mancharte las manos.',
    ),
    // Caos Cotidiano (Camus, Schopenhauer, Beauvoir)
    _DilemaLocal(
      'Caos Cotidiano',
      'Te niegas a cooperar para el regalo grupal de alguien de la oficina que te cae mal y lo dices en voz alta frente a todo el equipo.',
      'Sostener hipocresías por paz social enferma a todos; fingir afecto con dinero propio es absurdo y romper el teatro es honesto.',
      'Usar la sinceridad como granada para desahogar tu frustración no es valentía, es egoísmo infantil.',
    ),

    _DilemaLocal(
      'Caos Cotidiano',
      'Confirmas asistencia a una cena importante y cancelas veinte minutos antes porque simplemente ya no tienes ganas de salir.',
      'Forzarte a convivir por compromiso arruina la noche para todos; respetar tu estado de ánimo es más honesto.',
      'Tu comodidad inmediata no vale más que el tiempo que otros organizaron contando contigo.',
    ),

    _DilemaLocal(
      'Caos Cotidiano',
      'Consumes sistemáticamente los recursos compartidos del grupo y evades hablar de gastos alegando que "es de mal gusto".',
      'Llevar contabilidad hasta de un café vuelve mezquina cualquier convivencia; la generosidad debe fluir.',
      'Llamar "mezquino" a quien pide cuentas es la coartada favorita del que siempre vive a costa de otros.',
    ),
  ];

  static const List<_DilemaLocal> _senalados = [
    // Mal Menor
    _DilemaLocal(
      'Mal Menor',
      '¿Quién de esta mesa sacrificaría la confianza de un amigo si los números demostraran que el beneficio compensa el daño?',
    ),
    _DilemaLocal(
      'Mal Menor',
      '¿Quién de aquí delataría en secreto a alguien cercano con tal de evitar un castigo colectivo?',
    ),
    _DilemaLocal(
      'Mal Menor',
      '¿Quién de esta mesa tomaría una decisión fría que lastime a uno solo para mantener intacta la paz del grupo?',
    ),
    // Doble Moral
    _DilemaLocal(
      'Doble Moral',
      '¿Quién de esta mesa juzga con dureza en público exactamente lo mismo que justifica cuando lo hace en privado?',
    ),
    _DilemaLocal(
      'Doble Moral',
      '¿Quién de aquí exige lealtad incondicional a sus amigos mientras mantiene siempre una salida de emergencia?',
    ),
    _DilemaLocal(
      'Doble Moral',
      '¿Quién de esta mesa convierte sus propias contradicciones en "procesos personales" y los errores ajenos en defectos imperdonables?',
    ),
    // Vínculos Líquidos
    _DilemaLocal(
      'Vínculos Líquidos',
      '¿Quién de esta mesa desaparecería sin dar explicaciones de una amistad en cuanto dejara de resultarle cómoda?',
    ),
    _DilemaLocal(
      'Vínculos Líquidos',
      '¿Quién de aquí mide inconscientemente cuánto le aporta cada persona antes de invertir tiempo en ella?',
    ),
    _DilemaLocal(
      'Vínculos Líquidos',
      '¿Quién de esta mesa terminaría una relación larga por mensaje para ahorrarse el desgaste de dar la cara?',
    ),
    // Tribunal Digital
    _DilemaLocal(
      'Tribunal Digital',
      '¿Quién de esta mesa guarda capturas comprometedoras "por si algún día hacen falta" en una discusión?',
    ),
    _DilemaLocal(
      'Tribunal Digital',
      '¿Quién de aquí necesita más la aprobación silenciosa de la audiencia que tener realmente la razón?',
    ),
    _DilemaLocal(
      'Tribunal Digital',
      '¿Quién de esta mesa disfrutaría más ver caer a alguien arrogante que ayudar a quien salió perjudicado?',
    ),
    // Coartadas Perfectas
    _DilemaLocal(
      'Coartadas Perfectas',
      '¿Quién de esta mesa tiene tanta labia que logra salir como víctima de un problema que provocó con sus propias manos?',
    ),

    _DilemaLocal(
      'Coartadas Perfectas',
      '¿Quién de esta mesa diluye su culpa diciendo "todos habrían hecho lo mismo" cuando cruza una línea?',
    ),

    _DilemaLocal(
      'Coartadas Perfectas',
      '¿Quién de esta mesa prefiere alimentar un conflicto antes que resolverlo, porque necesita terminar siendo la víctima de la historia?',
    ),
    // Caos Cotidiano
    _DilemaLocal(
      'Caos Cotidiano',
      '¿Quién de esta mesa actúa por puro impulso egoísta y luego improvisa una postura rebelde para defenderlo?',
    ),

    _DilemaLocal(
      'Caos Cotidiano',
      '¿Quién de esta mesa evade cualquier responsabilidad incómoda fingiendo que "nada es tan grave"?',
    ),

    _DilemaLocal(
      'Caos Cotidiano',
      '¿Quién de esta mesa confunde la generosidad del grupo con una obligación de mantenerle sus antojos?',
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
        return 'La mesa se protegió en la ambigüedad: empate entre $ganadorAlias. Todos culpables, nadie responsable.';
      }
      final votos = conteoVotos[ganadorAlias] ?? maximo;
      return elegir([
        'La mesa señaló a $ganadorAlias sin titubeos ($votos votos). Llevaban tiempo guardándose esa observación.',
        'Con $votos votos, $ganadorAlias quedó en evidencia frente al grupo. Nadie tuvo que explicar por qué encajaba.',
        'La mesa dictó sentencia rápida contra $ganadorAlias ($votos votos): la reputación siempre llega antes que la defensa.',
      ]);
    }

    if (empate) {
      return elegir([
        'Empate técnico. El jurado evitó tomar partido para no asumir el costo de darle la razón a nadie.',
        'Nadie convenció al jurado: el empate confirma que la mesa prefiere la tibieza antes que el compromiso.',
      ]);
    }
    final g = conteoVotos[ganadorAlias] ?? maximo;
    return elegir([
      '$ganadorAlias logró volver razonable una postura incómoda ($g votos). El jurado compró la lógica sobre la culpa.',
      'Con $g votos, $ganadorAlias impuso su narrativa en la mesa. Tener la razón pesa menos que saber articularla.',
      'El jurado respaldó a $ganadorAlias ($g votos), demostrando que cualquier egoísmo suena sensato si se argumenta bien.',
    ]);
  }

  // --- Prompt 3 --------------------------------------------------------------

  /// Mayor `puntuacion`; desempates: `debatesJugados`, `coherencia` y azar.
  static _ResumenNormalizado protagonistaPorPuntuacion(
    List<_ResumenNormalizado> jugadores, {
    Random? random,
  }) {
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
    final rng = random ?? Random();
    final desempate = {for (final j in jugadores) j.playerId: rng.nextDouble()};
    final orden = [...jugadores];
    orden.sort((a, b) {
      final p = b.puntuacion.compareTo(a.puntuacion);
      if (p != 0) return p;
      final d = b.debatesJugados.compareTo(a.debatesJugados);
      if (d != 0) return d;
      final c = (b.coherencia ?? 0).compareTo(a.coherencia ?? 0);
      if (c != 0) return c;
      return desempate[a.playerId]!.compareTo(desempate[b.playerId]!);
    });
    return orden.first;
  }

  /// [protagonista] es el ya calculado por `generarDiagnosticoFinal`; se
  /// reutiliza para que el respaldo local no sortee otro desempate distinto.
  static DiagnosticoGenerado diagnostico({
    required Random random,
    required List<_ResumenNormalizado> jugadores,
    _ResumenNormalizado? protagonista,
  }) {
    final e =
        protagonista ?? protagonistaPorPuntuacion(jugadores, random: random);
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

  static String comentarioSecundario(
    Random random,
    _ResumenNormalizado r,
    Set<String> usadas,
  ) {
    final a = r.alias;
    final candidatas = <String>[
      if (r.debatesJugados == 0 && r.senalamientos == 0)
        '$a transitó la partida en neutralidad calculada: ni subió al estrado ni dio motivos para recibir señalamientos.',
      if (r.debatesJugados > 0 && r.victorias == 0)
        '$a debatió ${r.debatesJugados} ${r.debatesJugados == 1 ? 'vez' : 'veces'} sin lograr persuadir al jurado. Su postura careció de filo.',
      if (r.victorias > 0)
        '$a ganó ${r.victorias} ${r.victorias == 1 ? 'debate' : 'debates'} con discreción quirúrgica, pero sin suficiente impacto para reclamar carta.',
      if (r.senalamientos > 0)
        'Aunque la mesa señaló a $a, su paso fue demasiado tibio para consolidar un arquetipo propio.',
      'Expediente sin anomalías: $a mantuvo una prudencia tan medida que evitó cualquier diagnóstico.',
      '$a apostó por el bajo perfil: observó el desgaste ajeno sin comprometer su propia reputación.',
      'La postura de $a fue tan diplomática que neutralizó cualquier fricción antes de volverse memorable.',
    ];
    candidatas.shuffle(random);
    final elegida = candidatas.firstWhere(
      (t) => !usadas.contains(t.replaceAll(a, '\u0000')),
      orElse: () => candidatas.first,
    );
    usadas.add(elegida.replaceAll(a, '\u0000'));
    return elegida;
  }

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
        ? 'No subiste al estrado'
        : 'Ganaste ${e.victorias} de ${e.debatesJugados} '
              '${e.debatesJugados == 1 ? 'debate' : 'debates'}';
    final senal = e.senalamientos == 0
        ? 'la mesa evitó señalarte'
        : 'recibiste señalamientos en ${e.senalamientos} '
              '${e.senalamientos == 1 ? 'ronda' : 'rondas'}';
    return '$debates y $senal.';
  }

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
    'arquitecto_coartadas':
        '"No fui yo; fueron las circunstancias inevitables."',
    'principe_sombras': '"Yo solo sembré la duda en silencio."',
    'cinico_barril': '"Desprecio el teatro, pero gané la función."',
  };
}
