class CharacterArchetype {
  final String id;
  final String titulo;
  final String filosofo;

  /// Corriente o marco teórico del autor (píldora de la carta final).
  final String marcoTeorico;
  final String assetPath;
  final String descripcionDemo;

  const CharacterArchetype({
    required this.id,
    required this.titulo,
    required this.filosofo,
    required this.marcoTeorico,
    required this.assetPath,
    required this.descripcionDemo,
  });
}

class DiagnosisCatalog {
  DiagnosisCatalog._();

  static const Map<String, CharacterArchetype> characters = {
    'abogado_diablo': CharacterArchetype(
      id: 'abogado_diablo',
      titulo: 'EL ABOGADO DEL DIABLO',
      filosofo: 'SARTRE',
      marcoTeorico: 'EXISTENCIALISMO',
      assetPath: 'assets/images/personajes/abogado_diablo.png',
      descripcionDemo: 'Sartre te diagnostica mala fe con licencia: usaste la libertad como coartada para defender lo indefendible. Nadie te obligó; por eso tu culpa es enteramente tuya.',
    ),
    'policia_moral': CharacterArchetype(
      id: 'policia_moral',
      titulo: 'EL POLICÍA DE LA MORAL',
      filosofo: 'KANT',
      marcoTeorico: 'DEONTOLOGÍA',
      assetPath: 'assets/images/personajes/policia_moral.png',
      descripcionDemo: 'Kant te reconocería el rigor universal que exiges a los demás. Lástima que tu imperativo traiga cláusula de excepción con tu nombre.',
    ),
    'calculadora_humana': CharacterArchetype(
      id: 'calculadora_humana',
      titulo: 'LA CALCULADORA HUMANA',
      filosofo: 'MILL',
      marcoTeorico: 'UTILITARISMO',
      assetPath: 'assets/images/personajes/calculadora_humana.png',
      descripcionDemo: 'Mill aprobaría tu aritmética moral: cada amigo sacrificado cuadró en la hoja de cálculo. El bien mayor nunca tuvo cara ni nombre para ti.',
    ),
    'martillo_sin_piedad': CharacterArchetype(
      id: 'martillo_sin_piedad',
      titulo: 'EL MARTILLO SIN PIEDAD',
      filosofo: 'NIETZSCHE',
      marcoTeorico: 'VOLUNTAD DE PODER',
      assetPath: 'assets/images/personajes/martillo_sin_piedad.png',
      descripcionDemo: 'Nietzsche filosofaría a martillazos contigo: demoliste cada argumento sentimental sin pedir perdón. La compasión te pareció debilidad ajena.',
    ),
    'pesimista_profesional': CharacterArchetype(
      id: 'pesimista_profesional',
      titulo: 'EL PESIMISTA PROFESIONAL',
      filosofo: 'SCHOPENHAUER',
      marcoTeorico: 'PESIMISMO METAFÍSICO',
      assetPath: 'assets/images/personajes/pesimista_profesional.png',
      descripcionDemo: 'Schopenhauer encontró a su discípulo: cada derrota confirmó tu sospecha de que el egoísmo gobierna la mesa. Sufrir te sienta, y lo sabes.',
    ),
    'amante_liquido': CharacterArchetype(
      id: 'amante_liquido',
      titulo: 'EL AMANTE LÍQUIDO',
      filosofo: 'BAUMAN',
      marcoTeorico: 'MODERNIDAD LÍQUIDA',
      assetPath: 'assets/images/personajes/amante_liquido.png',
      descripcionDemo: 'Bauman te pondría de ejemplo: tus lealtades duraron lo que duró su conveniencia. Soltaste a cada aliado antes de que pudiera cobrarte el compromiso.',
    ),
    'vigilante_panoptico': CharacterArchetype(
      id: 'vigilante_panoptico',
      titulo: 'EL VIGILANTE DEL PANÓPTICO',
      filosofo: 'FOUCAULT',
      marcoTeorico: 'VIGILANCIA Y CASTIGO',
      assetPath: 'assets/images/personajes/vigilante_panoptico.png',
      descripcionDemo: 'Foucault reconocería tu torre de vigilancia: observaste en silencio y castigaste con el voto a quien se atrevió a destacar. El poder nunca necesitó tu voz.',
    ),
    'sindicalista_caos': CharacterArchetype(
      id: 'sindicalista_caos',
      titulo: 'EL SINDICALISTA DEL CAOS',
      filosofo: 'MARX',
      marcoTeorico: 'MATERIALISMO HISTÓRICO',
      assetPath: 'assets/images/personajes/sindicalista_caos.png',
      descripcionDemo: 'Marx aplaudiría tu conciencia de clase selectiva: solo cuestionaste la legitimidad del juego cuando ibas perdiendo. Tu revolución dura lo que tu derrota.',
    ),
    'rebelde_absurdo': CharacterArchetype(
      id: 'rebelde_absurdo',
      titulo: 'EL REBELDE DEL ABSURDO',
      filosofo: 'CAMUS',
      marcoTeorico: 'ABSURDISMO',
      assetPath: 'assets/images/personajes/rebelde_absurdo.png',
      descripcionDemo: 'Camus te imaginaría feliz empujando tu roca: sostuviste posturas imposibles con una calma insultante. Si nada tiene sentido, al menos perdiste con estilo.',
    ),
    'detective_excusas': CharacterArchetype(
      id: 'detective_excusas',
      titulo: 'LA DETECTIVE DE EXCUSAS',
      filosofo: 'BEAUVOIR',
      marcoTeorico: 'EXISTENCIALISMO FEMINISTA',
      assetPath: 'assets/images/personajes/detective_excusas.png',
      descripcionDemo: 'Simone de Beauvoir celebraría tu olfato para la mala fe ajena: desarmaste cada coartada de la mesa. Las tuyas, curiosamente, siguen intactas.',
    ),
    'operador_tranvias': CharacterArchetype(
      id: 'operador_tranvias',
      titulo: 'EL OPERADOR DE TRANVÍAS',
      filosofo: 'GREENE',
      marcoTeorico: 'TEORÍA DEL PROCESO DUAL',
      assetPath: 'assets/images/personajes/operador_tranvias.png',
      descripcionDemo: 'Joshua Greene estudiaría tu corteza prefrontal: jalaste la palanca sin temblar cada vez que el daño parecía inevitable. La culpa no alcanzó a subirse al tranvía.',
    ),
    'tribalista_incondicional': CharacterArchetype(
      id: 'tribalista_incondicional',
      titulo: 'EL TRIBALISTA INCONDICIONAL',
      filosofo: 'HAIDT',
      marcoTeorico: 'INTUICIONISMO SOCIAL',
      assetPath: 'assets/images/personajes/tribalista_incondicional.png',
      descripcionDemo: 'Jonathan Haidt lo predijo: votaste con las vísceras y la lealtad tribal, y la lógica llegó después a firmar. Primero los tuyos; la verdad, si sobra tiempo.',
    ),
    'nino_estrellitas': CharacterArchetype(
      id: 'nino_estrellitas',
      titulo: 'EL NIÑO DE LAS ESTRELLITAS',
      filosofo: 'KOHLBERG',
      marcoTeorico: 'DESARROLLO MORAL',
      assetPath: 'assets/images/personajes/nino_estrellitas.png',
      descripcionDemo: 'Kohlberg te ubicaría en la etapa del buen chico: esquivaste cada fricción para conservar la aprobación de la mesa. Tu neutralidad fue puro cálculo.',
    ),
    'arquitecto_coartadas': CharacterArchetype(
      id: 'arquitecto_coartadas',
      titulo: 'EL ARQUITECTO DE COARTADAS',
      filosofo: 'BANDURA',
      marcoTeorico: 'DESCONEXIÓN MORAL',
      assetPath: 'assets/images/personajes/arquitecto_coartadas.png',
      descripcionDemo: 'Bandura documentaría tu desconexión moral: acumulaste señalamientos y aun así el culpable siempre fue el contexto. Tus eufemismos merecen patente.',
    ),
    'principe_sombras': CharacterArchetype(
      id: 'principe_sombras',
      titulo: 'EL PRÍNCIPE DE LAS SOMBRAS',
      filosofo: 'MAQUIAVELO',
      marcoTeorico: 'REALISMO POLÍTICO',
      assetPath: 'assets/images/personajes/principe_sombras.png',
      descripcionDemo: 'Maquiavelo tomaría notas: moviste la percepción de la mesa sin pisar nunca el estrado. Ser temido en silencio te resultó más rentable que ser amado.',
    ),
    'cinico_barril': CharacterArchetype(
      id: 'cinico_barril',
      titulo: 'EL CÍNICO DEL BARRIL',
      filosofo: 'DIÓGENES',
      marcoTeorico: 'CINISMO',
      assetPath: 'assets/images/personajes/cinico_barril.png',
      descripcionDemo: 'Diógenes te cedería su barril: ridiculizaste la solemnidad moral de todos y aun así cobraste los votos. Despreciar el juego nunca te impidió ganarlo.',
    ),
  };

  static List<CharacterArchetype> get all => characters.values.toList();

  static CharacterArchetype getById(String id) {
    return characters[id] ?? characters['rebelde_absurdo']!;
  }
}
