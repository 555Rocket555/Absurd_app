import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:absurd_app/core/constants/diagnosis_catalog.dart';
import 'package:absurd_app/core/constants/game_categories.dart';
import 'package:absurd_app/features/game_router/data/mock_partida_controller.dart';
import 'package:absurd_app/features/lobby/data/mock_lobby_controller.dart';
import 'package:absurd_app/services/llm_game_master_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Respuesta con la forma de `chat/completions` de Groq/OpenRouter.
http.Response _completion(Object contenido, {int status = 200}) {
  final texto = contenido is String ? contenido : jsonEncode(contenido);
  return http.Response.bytes(
    utf8.encode(
      jsonEncode({
        'choices': [
          {
            'message': {'role': 'assistant', 'content': texto},
          },
        ],
      }),
    ),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}

LlmGameMasterService _servicio(
  MockClientHandler handler, {
  String groq = 'gsk_test',
  String openRouter = '',
}) => LlmGameMasterService(
  cliente: MockClient(handler),
  random: Random(1),
  groqApiKey: groq,
  openRouterApiKey: openRouter,
);

const _resumen = [
  {
    'player_id': 'h',
    'alias': 'Host',
    'victorias': 2,
    'debates_jugados': 2,
    'senalamientos': 1,
    'rondas_senalados': 2,
    'coherencia': 50,
  },
  {
    'player_id': 'a',
    'alias': 'Ana',
    'victorias': 0,
    'debates_jugados': 1,
    'senalamientos': 0,
    'rondas_senalados': 2,
    'coherencia': null,
  },
  {
    'player_id': 'b',
    'alias': 'Beto',
    'victorias': 1,
    'debates_jugados': 1,
    'senalamientos': 1,
    'rondas_senalados': 2,
    'coherencia': 100,
  },
];

void main() {
  test('perfiles del prompt cubren exactamente los 16 personaje_id', () {
    expect(
      LlmGameMasterService.perfilesPersonaje.keys.toSet(),
      DiagnosisCatalog.characters.keys.toSet(),
    );
    for (final id in DiagnosisCatalog.characters.keys) {
      expect(LlmGameMasterService.promptDiagnostico, contains(id));
    }
    expect(LlmGameMasterService.validarPersonajeId('kant'), 'rebelde_absurdo');
    expect(
      LlmGameMasterService.validarPersonajeId(' Cinico_Barril '),
      'cinico_barril',
    );
  });

  test('extraerJson tolera cercas ```json y texto alrededor', () {
    final json = LlmGameMasterService.extraerJson(
      'Claro:\n```json\n{"veredicto": "Ok"}\n```',
    );
    expect(json['veredicto'], 'Ok');
  });

  test('generarRonda: petición a Groq con el contrato de docs/03', () async {
    late Map<String, dynamic> enviado;
    late Uri url;
    final s = _servicio((req) async {
      url = req.url;
      enviado = jsonDecode(req.body) as Map<String, dynamic>;
      return _completion({
        'dilema':
            'Fingir que no viste el mensaje del grupo para no ir a la mudanza.',
        'postura_defensor': 'Tu espalda no firmó ningún contrato de amistad.',
        'postura_detractor': 'Amigo que no carga cajas no merece pizza gratis.',
      });
    });
    final r = await s.generarRonda(
      modo: 'debate_absurdo',
      categorias: const ['Coartadas Perfectas'],
      historialDilemas: const ['Algo previo'],
    );
    expect(url.host, 'api.groq.com');
    expect(enviado['model'], 'openai/gpt-oss-120b');
    expect(enviado['temperature'], 0.75);
    expect(enviado['max_completion_tokens'], greaterThanOrEqualTo(1024));
    expect(enviado['reasoning_effort'], 'low');
    expect(enviado['response_format'], {'type': 'json_object'});
    final user = jsonDecode(enviado['messages'][1]['content'] as String);
    expect(user['historial_dilemas'], ['Algo previo']);
    expect(user['categoria'], 'Coartadas Perfectas');
    expect(
      user['descripcion_categoria'],
      LlmGameMasterService.tematicas['Coartadas Perfectas'],
    );
    expect(user.containsKey('categorias'), isFalse);
    expect(r.fuente, FuenteGameMaster.groq);
    expect(r.categoria, 'Coartadas Perfectas');
    expect(r.posturaDefensor, isNotEmpty);
    expect(r.posturaDetractor, isNot(r.posturaDefensor));
  });

  test('fallback: Groq 500 (120b y 20b) → OpenRouter', () async {
    final llamadas = <String>[];
    final s = _servicio(openRouter: 'sk-or-test', (req) async {
      final body = jsonDecode(req.body) as Map;
      llamadas.add('${req.url.host} ${body['model']}');
      if (req.url.host == 'api.groq.com') return http.Response('error', 500);
      expect(body['max_tokens'], greaterThanOrEqualTo(1024));
      return _completion({'veredicto': 'Ana ganó y nadie sabe por qué.'});
    });
    final v = await s.generarVeredictoRonda(
      modo: 'debate_absurdo',
      dilema: 'x',
      ganadorAlias: 'Ana',
      conteoVotos: const {'Ana': 2, 'Beto': 0},
    );
    expect(llamadas, [
      'api.groq.com openai/gpt-oss-120b',
      'api.groq.com openai/gpt-oss-20b',
      'openrouter.ai openrouter/free',
    ]);
    expect(v, 'Ana ganó y nadie sabe por qué.');
  });

  test('Groq 429 en 120b → reintento con gpt-oss-20b', () async {
    final modelos = <String>[];
    final s = _servicio((req) async {
      final modelo = (jsonDecode(req.body) as Map)['model'] as String;
      modelos.add(modelo);
      if (modelo == 'openai/gpt-oss-120b') {
        return http.Response('{"error":{"message":"Rate limit"}}', 429);
      }
      return _completion({'veredicto': 'Beto ganó por cansancio ajeno.'});
    });
    final v = await s.generarVeredictoRonda(
      modo: 'debate_absurdo',
      dilema: 'x',
      ganadorAlias: 'Beto',
      conteoVotos: const {'Beto': 2, 'Ana': 1},
    );
    expect(modelos, ['openai/gpt-oss-120b', 'openai/gpt-oss-20b']);
    expect(v, 'Beto ganó por cansancio ajeno.');
  });

  test('Groq 404 no reintenta con 20b: pasa al banco local', () async {
    final modelos = <String>[];
    final s = _servicio((req) async {
      modelos.add((jsonDecode(req.body) as Map)['model'] as String);
      return http.Response('{"error":{"code":"model_not_found"}}', 404);
    });
    final v = await s.generarVeredictoRonda(
      modo: 'senalados',
      dilema: 'x',
      ganadorAlias: 'Ana',
      conteoVotos: const {'Ana': 3, 'Beto': 0},
    );
    expect(modelos, ['openai/gpt-oss-120b']);
    expect(v, contains('Ana'));
  });

  test('fallback: JSON inválido o filósofos → banco local', () async {
    var llamadas = 0;
    final s = _servicio((req) async {
      llamadas++;
      return _completion(
        '{"dilema": "¿Quién de aquí haría lo que diría Kant?", '
        '"postura_defensor": "", "postura_detractor": ""}',
      );
    });
    final r = await s.generarRonda(
      modo: 'senalados',
      categorias: const ['Tribunal Digital'],
      historialDilemas: const [],
    );
    // 120b y reintento con 20b (FormatException); sin OpenRouter configurado.
    expect(llamadas, 2);
    expect(r.fuente, FuenteGameMaster.bancoLocal);
    expect(r.dilema, startsWith('¿Quién'));
    expect(r.categoria, 'Tribunal Digital');
    expect(r.posturaDefensor, isEmpty);
  });

  testWidgets('fallback: timeout de 10 s → banco local', (tester) async {
    final s = _servicio((req) => Completer<http.Response>().future);
    String? v;
    s
        .generarVeredictoRonda(
          modo: 'senalados',
          dilema: 'x',
          ganadorAlias: 'Ana',
          conteoVotos: const {'Ana': 3, 'Beto': 1},
        )
        .then((t) => v = t);
    await tester.pump(const Duration(seconds: 9));
    expect(v, isNull);
    await tester.pump(const Duration(seconds: 2));
    expect(v, contains('Ana'));
  });

  test('sin API keys: respuesta local síncrona', () {
    final s = LlmGameMasterService(groqApiKey: '', openRouterApiKey: '');
    expect(s.tieneProveedorRemoto, isFalse);
    RondaGenerada? r;
    s
        .generarRonda(
          modo: 'debate_absurdo',
          categorias: const ['Mal Menor'],
          historialDilemas: const [],
        )
        .then((x) => r = x);
    expect(r, isNotNull);
    expect(r!.categoria, 'Mal Menor');
    expect(r!.dilema.length, lessThanOrEqualTo(160));
    expect(r!.posturaDefensor.length, lessThanOrEqualTo(130));
  });

  test(
    'diagnóstico: completa secundarios ausentes con el banco local',
    () async {
      final s = _servicio((req) async {
        return _completion({
          'protagonista': {
            'player_id': 'h',
            'personaje_id': 'cinico_barril',
            'diagnostico':
                'Ganó todo y aun así lo señalaron. Diógenes aplaudiría.',
            'frase_lapidaria': '"Gané. Me señalaron. Repetiría."',
          },
          'secundarios': [
            {
              'player_id': 'a',
              'comentario': 'Ana debatió una vez y se le olvidó.',
            },
            {'player_id': 'zzz', 'comentario': 'Jugador fantasma.'},
          ],
        });
      });
      final d = await s.generarDiagnosticoFinal(
        resumenJugadores: [for (final m in _resumen) Map.of(m)],
      );
      expect(d.fuente, FuenteGameMaster.groq);
      expect(d.protagonistaId, 'h');
      expect(d.personajeId, 'cinico_barril');
      expect(d.fraseLapidaria, '"Gané. Me señalaron. Repetiría."');
      expect(d.secundarios.map((c) => c.playerId), ['a', 'b']);
      expect(d.secundarios.first.comentario, contains('Ana'));
      // Beto no vino en la respuesta: comentario del banco local.
      expect(d.secundarios.last.comentario, contains('Beto'));
    },
  );

  test(
    'diagnóstico: personaje_id fuera de catálogo → 20b → banco local',
    () async {
      final modelos = <String>[];
      final s = _servicio((req) async {
        modelos.add((jsonDecode(req.body) as Map)['model'] as String);
        return _completion({
          'protagonista': {
            'player_id': 'h',
            'personaje_id': 'filosofo_inventado',
            'diagnostico': 'Texto escrito para un personaje inexistente.',
            'frase_lapidaria': 'No existo en el catálogo.',
          },
          'secundarios': const [],
        });
      });
      final d = await s.generarDiagnosticoFinal(
        resumenJugadores: [for (final m in _resumen) Map.of(m)],
      );
      expect(modelos, ['openai/gpt-oss-120b', 'openai/gpt-oss-20b']);
      expect(d.fuente, FuenteGameMaster.bancoLocal);
      expect(DiagnosisCatalog.characters, contains(d.personajeId));
      expect(d.diagnostico, isNot(contains('inexistente')));
      expect(d.protagonistaId, 'h');
      expect(s.ultimaMetaDiagnostico?.fuente, FuenteGameMaster.bancoLocal);
    },
  );

  test(
    'diagnóstico: frase_lapidaria de más de 10 palabras se rechaza',
    () async {
      final s = _servicio((req) async {
        return _completion({
          'protagonista': {
            'player_id': 'h',
            'personaje_id': 'cinico_barril',
            'diagnostico': 'x',
            'frase_lapidaria':
                'uno dos tres cuatro cinco seis siete ocho nueve diez once',
          },
          'secundarios': const [],
        });
      });
      final d = await s.generarDiagnosticoFinal(
        resumenJugadores: [for (final m in _resumen) Map.of(m)],
      );
      expect(d.fuente, FuenteGameMaster.bancoLocal);
      expect(LlmGameMasterService.maxFraseLapidaria, 80);
    },
  );

  test('FormatException en 120b → reintento con gpt-oss-20b', () async {
    final modelos = <String>[];
    final s = _servicio((req) async {
      final modelo = (jsonDecode(req.body) as Map)['model'] as String;
      modelos.add(modelo);
      if (modelo == 'openai/gpt-oss-120b') return _completion('sin json');
      return _completion({'veredicto': 'Beto ganó y la mesa fingió sorpresa.'});
    });
    final v = await s.generarVeredictoRonda(
      modo: 'debate_absurdo',
      dilema: 'x',
      ganadorAlias: 'Beto',
      conteoVotos: const {'Beto': 2, 'Ana': 1},
    );
    expect(modelos, ['openai/gpt-oss-120b', 'openai/gpt-oss-20b']);
    expect(v, 'Beto ganó y la mesa fingió sorpresa.');
    final meta = s.ultimaMetaVeredicto!;
    expect(meta.fuente, FuenteGameMaster.groq);
    expect(meta.modelo, 'openai/gpt-oss-20b');
    expect(meta.exitoRemoto, isTrue);
  });

  test('OpenRouter no recibe response_format; Groq sí', () async {
    final cuerpos = <String, Map>{};
    final s = _servicio(openRouter: 'sk-or-test', (req) async {
      final body = jsonDecode(req.body) as Map;
      cuerpos['${req.url.host} ${body['model']}'] = body;
      if (req.url.host == 'api.groq.com') return http.Response('error', 503);
      return _completion(
        '```json\n{"veredicto": "Ana ganó sin despeinarse."}\n```',
      );
    });
    final v = await s.generarVeredictoRonda(
      modo: 'debate_absurdo',
      dilema: 'x',
      ganadorAlias: 'Ana',
      conteoVotos: const {'Ana': 2, 'Beto': 0},
    );
    expect(v, 'Ana ganó sin despeinarse.');
    expect(cuerpos['api.groq.com openai/gpt-oss-120b']!['response_format'], {
      'type': 'json_object',
    });
    final openRouter = cuerpos['openrouter.ai openrouter/free']!;
    expect(openRouter.containsKey('response_format'), isFalse);
    expect(s.ultimaMetaVeredicto!.fuente, FuenteGameMaster.openRouter);
    expect(openRouter['model'], 'openrouter/free');
    expect(s.ultimaMetaVeredicto!.modelo, 'openrouter/free');
    expect(s.ultimaMetaVeredicto!.etiqueta, startsWith('OPENROUTER · FREE · '));
  });

  test('MetaLlm: éxito remoto y fallback local quedan registrados', () async {
    var falla = false;
    final s = _servicio((req) async {
      if (falla) return http.Response('error', 404);
      return _completion({
        'dilema':
            '¿Quién de esta mesa guardaría capturas para usarlas después?',
        'postura_defensor': '',
        'postura_detractor': '',
      });
    });
    expect(s.ultimaMetaRonda, isNull);

    final ok = await s.generarRonda(
      modo: 'senalados',
      categorias: const ['Tribunal Digital'],
      historialDilemas: const [],
    );
    expect(ok.fuente, FuenteGameMaster.groq);
    expect(ok.meta, same(s.ultimaMetaRonda));
    expect(ok.meta!.toMap(), {
      'operacion': 'generarRonda',
      'fuente': 'groq',
      'modelo': 'openai/gpt-oss-120b',
      'latencia_ms': ok.meta!.latenciaMs,
      'exito_remoto': true,
    });
    expect(ok.meta!.etiqueta, startsWith('GROQ · 120B · '));
    expect(MetaLlm.desdeMapa(ok.meta!.toMap())!.toMap(), ok.meta!.toMap());

    falla = true;
    final local = await s.generarRonda(
      modo: 'senalados',
      categorias: const ['Tribunal Digital'],
      historialDilemas: [ok.dilema],
    );
    expect(local.fuente, FuenteGameMaster.bancoLocal);
    expect(local.meta!.fuente, FuenteGameMaster.bancoLocal);
    expect(local.meta!.exitoRemoto, isFalse);
    expect(local.meta!.modelo, isEmpty);
    expect(local.meta!.etiqueta, 'BANCO LOCAL');
    expect(s.ultimaMetaRonda, same(local.meta));
    expect(s.ultimaMetaVeredicto, isNull);
  });

  test('MetaLlm sin claves: banco local síncrono con meta', () {
    final s = LlmGameMasterService(groqApiKey: '', openRouterApiKey: '');
    String? v;
    s
        .generarVeredictoRonda(
          modo: 'senalados',
          dilema: 'x',
          ganadorAlias: 'Ana',
          conteoVotos: const {'Ana': 2, 'Beto': 1},
        )
        .then((t) => v = t);
    expect(v, contains('Ana'));
    expect(s.ultimaMetaVeredicto!.toMap(), {
      'operacion': 'generarVeredictoRonda',
      'fuente': 'bancoLocal',
      'modelo': '',
      'latencia_ms': 0,
      'exito_remoto': false,
    });
  });

  test(
    'diagnóstico: protagonista fijado por Flutter aunque el modelo lo cambie',
    () async {
      late Map<String, dynamic> user;
      final s = _servicio((req) async {
        final body = jsonDecode(req.body) as Map;
        user = jsonDecode(body['messages'][1]['content'] as String);
        return _completion({
          'protagonista': {
            'player_id': 'a',
            'personaje_id': 'cinico_barril',
            'diagnostico': 'x',
            'frase_lapidaria': 'y',
          },
          'secundarios': const [],
        });
      });
      final d = await s.generarDiagnosticoFinal(
        resumenJugadores: [for (final m in _resumen) Map.of(m)],
      );
      expect(user['protagonista_id'], 'h');
      expect(d.fuente, FuenteGameMaster.groq);
      expect(d.protagonistaId, 'h');
      expect(d.personajeId, 'cinico_barril');
      expect(d.diagnostico, 'x');
      // Sin comentarios del modelo: los dos secundarios salen del banco local.
      expect(d.secundarios.map((c) => c.playerId), ['a', 'b']);
    },
  );

  test(
    'MockPartidaController muestra carga mientras responde la API',
    () async {
      final respuesta = Completer<http.Response>();
      final c = MockPartidaController(
        pin: '1234',
        nombreSala: 'Test',
        jugadores: const [
          MockPlayer(
            uid: 'h',
            alias: 'Host',
            esHost: true,
            avatarColorIndex: 0,
          ),
          MockPlayer(
            uid: 'a',
            alias: 'Ana',
            esHost: false,
            avatarColorIndex: 1,
          ),
          MockPlayer(
            uid: 'b',
            alias: 'Beto',
            esHost: false,
            avatarColorIndex: 2,
          ),
        ],
        categorias: const ['Caos Cotidiano'],
        modosActivos: const {ModoJuego.debateAbsurdo},
        tiempoDebateSeg: 60,
        uidLocal: 'h',
        hostId: 'h',
        gameMaster: _servicio((req) => respuesta.future),
      )..iniciarPartida();

      expect(c.cargandoIa, isTrue);
      expect(c.mensajeCarga, contains('RONDA 1'));
      expect(c.faseActual, 'lobby');

      respuesta.complete(
        _completion({
          'dilema': 'Que el microondas de la oficina tenga turnos por sorteo.',
          'postura_defensor':
              'El sorteo es la única democracia real del oficinista.',
          'postura_detractor':
              'Mi sopa no puede depender de la suerte de nadie.',
        }),
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(c.cargandoIa, isFalse);
      expect(c.faseActual, FaseJuego.roles);
      expect(c.rondaEnCurso.dilema, contains('microondas'));
      expect(c.rondaEnCurso.posturaA, contains('sorteo'));
      c.dispose();
    },
  );

  group('temáticas y formato por modo', () {
    Map<String, dynamic> j(String dilema, [String a = '', String b = '']) => {
      'dilema': dilema,
      'postura_defensor': a,
      'postura_detractor': b,
    };

    test('las 6 temáticas coinciden con GameCategories y solo viajan en el '
        'payload', () {
      expect(
        LlmGameMasterService.tematicas.keys.toList(),
        GameCategories.all.map((c) => c.name).toList(),
      );
      // El system prompt no lista las temáticas: el modelo solo ve la de la
      // ronda en "descripcion_categoria" (sin paréntesis de autores).
      expect(LlmGameMasterService.promptRonda, isNot(contains('TEMÁTICAS')));
      for (final d in LlmGameMasterService.tematicas.values) {
        expect(LlmGameMasterService.promptRonda, isNot(contains(d)));
        expect(d, isNot(contains('(')));
      }
    });

    test('los ejemplos few-shot del prompt cumplen su propio contrato', () {
      final ejemplos = RegExp(
        r'^\{"dilema".*\}$',
        multiLine: true,
      ).allMatches(LlmGameMasterService.promptRonda).map((m) => m.group(0)!);
      final validos = ejemplos.where((e) => !e.contains('"string"')).toList();
      expect(validos.length, 2);
      final debate = jsonDecode(validos[0]) as Map<String, dynamic>;
      final senalados = jsonDecode(validos[1]) as Map<String, dynamic>;
      LlmGameMasterService.validarRonda(
        modo: 'debate_absurdo',
        categoria: 'Caos Cotidiano',
        json: debate,
      );
      LlmGameMasterService.validarRonda(
        modo: 'senalados',
        categoria: 'Doble Moral',
        json: senalados,
      );
    });

    test('Señalados: solo preguntas de señalamiento a la mesa', () {
      void ok(String d) => LlmGameMasterService.validarRonda(
        modo: 'senalados',
        categoria: 'Doble Moral',
        json: j(d),
      );
      void ko(String d) => expect(() => ok(d), throwsFormatException);

      ok('¿Quién de esta mesa juzga a todos y hace lo mismo a escondidas?');
      ok('¿Quién de aquí fingiría estar enfermo para no ir a una boda?');
      ok('¿quién de aqui mentiría por un descuento?');
      // Sin el signo de apertura se antepone "¿" antes de validar.
      expect(
        LlmGameMasterService.validarRonda(
          modo: 'senalados',
          categoria: 'Doble Moral',
          json: j('Quién de esta mesa juzga y luego hace lo mismo?'),
        ).dilema,
        '¿Quién de esta mesa juzga y luego hace lo mismo?',
      );
      expect(
        LlmGameMasterService.validarRonda(
          modo: 'senalados',
          categoria: 'Doble Moral',
          json: j('quién de aquí mentiría por un descuento?'),
        ).dilema,
        '¿quién de aquí mentiría por un descuento?',
      );
      // Variantes naturales dirigidas al grupo.
      ok('¿Quién de ustedes revisaría el celular de su pareja a escondidas?');
      ok('¿Quién del grupo se quedaría con el cambio de más sin decir nada?');
      ok('¿Quién en esta mesa finge escuchar mientras piensa en otra cosa?');
      ok('¿A quién de esta mesa le cuesta más pedir perdón primero?');
      ok('¿a quien de aquí le darías las llaves de tu casa?');
      ok('¿Quién sería capaz de mentir en una entrevista de trabajo?');
      ok('¿Quien de ustedes cobraría por un favor a un amigo?');
      // Sin "¿" también se corrige con las nuevas variantes.
      expect(
        LlmGameMasterService.validarRonda(
          modo: 'senalados',
          categoria: 'Doble Moral',
          json: j('Quién de ustedes copiaría en un examen final?'),
        ).dilema,
        '¿Quién de ustedes copiaría en un examen final?',
      );
      expect(
        LlmGameMasterService.validarRonda(
          modo: 'senalados',
          categoria: 'Doble Moral',
          json: j('A quién de esta mesa le prestarías dinero?'),
        ).dilema,
        '¿A quién de esta mesa le prestarías dinero?',
      );

      // Hipotéticas o impersonales: no señalan a nadie.
      ko('¿Qué harías si tu amigo te pidiera mentir por él?');
      ko('Qué harías si encontraras una cartera?');
      ko('¿Está bien mentir para proteger a un amigo?');
      ko('¿Es correcto delatar a un compañero?');
      ko('¿Crees que mentir siempre está mal?');
      ko('¿Alguna vez mentiste por un descuento?');
      ko('Quién crees que mentiría más?');
      ko('¿Quién crees que mentiría más en esta mesa?');
      // Sin "?" final, o "Quién" pegado a otra palabra.
      ko('¿Quién de ustedes mentiría por un descuento.');
      ko('¿Quiénes de aquí mentirían por un descuento?');
      ko('Alguien de esta mesa mentiría por un descuento.');
      // El mensaje incluye el texto rechazado para depurar en consola.
      expect(
        () => ok('¿Qué harías si te pagaran por mentir?'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            'Señalados inválido: "¿Qué harías si te pagaran por mentir?"',
          ),
        ),
      );
      ko('¿Quién de esta mesa ${'mentiría ' * 30}?');
      // Las posturas se fuerzan a cadena vacía aunque el modelo envíe texto.
      final r = LlmGameMasterService.validarRonda(
        modo: 'senalados',
        categoria: 'Doble Moral',
        json: j('¿Quién de aquí haría trampa?', 'x', 'y'),
      );
      expect(r.posturaDefensor, isEmpty);
      expect(r.posturaDetractor, isEmpty);
    });

    test('Debate: afirmación con dos posturas distintas', () {
      Map<String, dynamic> d(String dilema, String a, String b) =>
          j(dilema, a, b);
      void ko(Map<String, dynamic> json) => expect(
        () => LlmGameMasterService.validarRonda(
          modo: 'debate_absurdo',
          categoria: 'Mal Menor',
          json: json,
        ),
        throwsFormatException,
      );

      ko(d('¿Quién de esta mesa delataría a un amigo?', 'a', 'b'));
      ko(d('Delatas a tu amigo para salvar al equipo.', '', 'Traición.'));
      ko(d('Delatas a tu amigo para salvar al equipo.', 'Igual.', 'igual'));
      ko(d('Delatas a tu amigo.', 'Lo diría Kant, así que vale.', 'No.'));
    });

    test('filtro de teoría: pensadores oficiales por nombre o apellido', () {
      void ko(String dilema) => expect(
        () => LlmGameMasterService.validarRonda(
          modo: 'debate_absurdo',
          categoria: 'Mal Menor',
          json: j(dilema, 'Sí lo harías.', 'Jamás.'),
        ),
        throwsFormatException,
      );
      void ok(String dilema) => LlmGameMasterService.validarRonda(
        modo: 'debate_absurdo',
        categoria: 'Mal Menor',
        json: j(dilema, 'Sí lo harías.', 'Jamás.'),
      );

      expect(LlmGameMasterService.pensadoresOficiales, hasLength(14));
      ko('Nietzsche aprobaría que delates a tu amigo.');
      ko('Mientes por tu jefe aunque KANT se ofenda.');
      ko('Le haces caso a John Stuart Mill con tu herencia.');
      ko('Simone de Beauvoir te deja ceder ese ascenso.');
      ko('Beauvoir te deja ceder ese ascenso.');
      ko('Mill salva al equipo y no a tu amigo.');
      // Palabras comunes que contienen un apellido no son falsos positivos.
      ok('Delatas a tu amigo por un millón de pesos.');
      ok('Cedes tu ascenso a cambio de una millonada.');
    });

    test('descripcionDemo + remate local caben en maxDiagnostico', () {
      // Peor caso de `_remate` en una partida de 5 rondas.
      const remate = 'Ganaste 5 de 5 debates y fuiste señalado en 5 rondas.';
      for (final c in DiagnosisCatalog.all) {
        expect(c.descripcionDemo.length, lessThanOrEqualTo(180), reason: c.id);
        expect(
          '${c.descripcionDemo} $remate'.length,
          lessThanOrEqualTo(LlmGameMasterService.maxDiagnostico),
          reason: c.id,
        );
      }
    });

    test('banco local: 3 dilemas por temática y modo, todos válidos', () {
      for (final modo in ['debate_absurdo', 'senalados']) {
        final banco = LlmGameMasterService.bancoLocalRondas(modo);
        for (final cat in LlmGameMasterService.tematicas.keys) {
          expect(
            banco.where((r) => r.categoria == cat).length,
            3,
            reason: '$modo/$cat',
          );
        }
        for (final r in banco) {
          LlmGameMasterService.validarRonda(
            modo: modo,
            categoria: r.categoria,
            json: j(r.dilema, r.posturaDefensor, r.posturaDetractor),
          );
          // El banco cumple los límites exactos, sin la tolerancia del 25 %.
          final limite = modo == 'senalados'
              ? LlmGameMasterService.maxDilemaSenalados
              : LlmGameMasterService.maxDilema;
          expect(r.dilema.length, lessThanOrEqualTo(limite), reason: r.dilema);
          expect(
            r.posturaDefensor.length,
            lessThanOrEqualTo(LlmGameMasterService.maxPostura),
          );
          expect(
            r.posturaDetractor.length,
            lessThanOrEqualTo(LlmGameMasterService.maxPostura),
          );
        }
        expect(banco.map((r) => r.dilema).toSet().length, banco.length);
      }
    });

    test('banco local: respeta la temática y no repite el historial', () {
      final s = LlmGameMasterService(groqApiKey: '', openRouterApiKey: '');
      for (final modo in ['debate_absurdo', 'senalados']) {
        final historial = <String>[];
        for (var i = 0; i < 3; i++) {
          late RondaGenerada r;
          s
              .generarRonda(
                modo: modo,
                categorias: const ['Vínculos Líquidos'],
                historialDilemas: historial,
              )
              .then((x) => r = x);
          expect(r.categoria, 'Vínculos Líquidos');
          expect(historial, isNot(contains(r.dilema)));
          historial.add(r.dilema);
        }
        // Temática agotada: otro dilema no usado, con su categoría real.
        late RondaGenerada r;
        s
            .generarRonda(
              modo: modo,
              categorias: const ['Vínculos Líquidos'],
              historialDilemas: historial,
            )
            .then((x) => r = x);
        expect(r.categoria, isNot('Vínculos Líquidos'));
        expect(historial, isNot(contains(r.dilema)));
      }
    });

    test('respuesta remota repetida del historial → banco local', () async {
      const repetido = '¿Quién de aquí haría trampa en el UNO?';
      final s = _servicio((req) async => _completion(j(repetido)));
      final r = await s.generarRonda(
        modo: 'senalados',
        categorias: const ['Caos Cotidiano'],
        historialDilemas: const [repetido],
      );
      expect(r.fuente, FuenteGameMaster.bancoLocal);
      expect(r.categoria, 'Caos Cotidiano');
    });

    testWidgets(
      'la partida pide UNA temática por ronda, rotando las elegidas',
      (tester) async {
        final pedidas = <String>[];
        var n = 0;
        final servicio = _servicio((req) async {
          final body = jsonDecode(req.body) as Map;
          final user =
              jsonDecode(body['messages'][1]['content'] as String) as Map;
          if (!user.containsKey('categoria')) {
            return _completion({'veredicto': 'La mesa habló.'});
          }
          pedidas.add('${user['modo']}|${user['categoria']}');
          n++;
          return _completion(
            user['modo'] == 'senalados'
                ? j('¿Quién de esta mesa haría la trampa número $n?')
                : j(
                    'Alguien toma la decisión polémica número $n.',
                    'Lo justifico por pura conveniencia.',
                    'Lo condeno por traición.',
                  ),
          );
        });
        final c = MockPartidaController(
          pin: '1234',
          nombreSala: 'Test',
          jugadores: const [
            MockPlayer(
              uid: 'h',
              alias: 'Host',
              esHost: true,
              avatarColorIndex: 0,
            ),
            MockPlayer(
              uid: 'a',
              alias: 'Ana',
              esHost: false,
              avatarColorIndex: 1,
            ),
            MockPlayer(
              uid: 'b',
              alias: 'Beto',
              esHost: false,
              avatarColorIndex: 2,
            ),
            MockPlayer(
              uid: 'c',
              alias: 'Caro',
              esHost: false,
              avatarColorIndex: 3,
            ),
          ],
          categorias: const [
            'Doble Moral',
            'Tribunal Digital',
            'Caos Cotidiano',
          ],
          modosActivos: const {ModoJuego.debateAbsurdo, ModoJuego.senalados},
          tiempoDebateSeg: 60,
          uidLocal: 'h',
          hostId: 'h',
          random: Random(5),
          gameMaster: servicio,
        )..iniciarPartida();

        while (c.faseActual != FaseJuego.diagnostico) {
          await tester.pump(const Duration(milliseconds: 100));
          if (c.cargandoIa) continue;
          switch (c.faseActual) {
            case FaseJuego.roles:
              c.iniciarDebate();
              c.cerrarDebate();
              if (c.rolLocal == RolJugador.publico) {
                c.votar(c.rondaEnCurso.defensorId);
              }
            case FaseJuego.votacion:
              if (c.esRondaSenalados) c.votarSenalado('a');
              await tester.pump(const Duration(seconds: 4));
            case FaseJuego.discusion:
              c.cerrarDiscusion();
            case FaseJuego.resultados:
              c.siguienteRonda();
          }
        }

        expect(pedidas, [
          'debate_absurdo|Doble Moral',
          'senalados|Tribunal Digital',
          'debate_absurdo|Caos Cotidiano',
          'senalados|Doble Moral',
          'debate_absurdo|Tribunal Digital',
        ]);
        expect(c.rondas.values.map((r) => r.categoria).toList(), [
          'Doble Moral',
          'Tribunal Digital',
          'Caos Cotidiano',
          'Doble Moral',
          'Tribunal Digital',
        ]);
        expect(c.rondas[2]!.dilema, startsWith('¿Quién de esta mesa'));
        c.dispose();
      },
    );
  });
}
