/// Offline category taxonomy for bins.
///
/// The AI picks one of these names when it reads a photo, and the offline
/// fallback below maps item names to the same names, so sorting works with no
/// network and no key.
library;

class BinCategory {
  final String name;
  final String emoji;

  /// 0 = light (top shelves), 3 = heavy (bottom shelves).
  final int weight;
  final List<String> keywords;
  const BinCategory(this.name, this.emoji, this.weight, this.keywords);
}

const List<BinCategory> kBinCategories = [
  BinCategory('Tools', '🛠️', 3, [
    'hammer', 'screwdriver', 'wrench', 'pliers', 'drill', 'saw', 'chisel', 'level', 'tape measure', 'socket',
    'ratchet', 'clamp', 'sander', 'grinder', 'multimeter', 'utility knife', 'allen key', 'hex key', 'mallet', 'crowbar',
    'pry bar', 'file', 'vise', 'impact driver', 'tool', 'stud finder', 'caulk gun', 'trowel', 'square',
  ]),
  BinCategory('Hardware', '🔩', 3, [
    'screw', 'bolt', 'nut', 'washer', 'nail', 'anchor', 'hinge', 'bracket', 'hook', 'fastener', 'rivet', 'staple',
    'zip tie', 'cable tie', 'spring', 'chain', 'pipe fitting', 'fitting', 'valve', 'pvc', 'dowel', 'magnet', 'latch',
  ]),
  BinCategory('Electrical', '⚡', 2, [
    'cable', 'cord', 'charger', 'adapter', 'battery', 'batteries', 'usb', 'hdmi', 'extension', 'power strip', 'wire',
    'outlet', 'switch', 'bulb', 'led', 'lamp', 'light', 'fuse', 'breaker', 'ethernet', 'router', 'remote', 'phone',
    'tablet', 'laptop', 'keyboard', 'mouse', 'speaker', 'headphone', 'earbud', 'camera', 'controller', 'console',
    'electronics', 'circuit', 'arduino', 'raspberry', 'solder', 'monitor',
  ]),
  BinCategory('Craft', '✂️', 1, [
    'yarn', 'thread', 'fabric', 'needle', 'glue', 'paint', 'brush', 'scissors', 'ribbon', 'bead', 'felt', 'canvas',
    'sewing', 'button', 'stencil', 'marker', 'crayon', 'glitter', 'sticker', 'craft', 'clay', 'embroidery', 'knitting',
  ]),
  BinCategory('Office & Paper', '📎', 1, [
    'paper', 'pen', 'pencil', 'notebook', 'folder', 'binder', 'envelope', 'stapler', 'tape', 'label', 'file folder',
    'document', 'receipt', 'book', 'magazine', 'manual', 'printer', 'ink', 'toner', 'calculator', 'sticky note',
  ]),
  BinCategory('Kitchen', '🍳', 2, [
    'pan', 'pot', 'plate', 'bowl', 'cup', 'mug', 'glass', 'utensil', 'fork', 'spoon', 'knife set', 'spatula', 'whisk',
    'blender', 'mixer', 'baking', 'tupperware', 'container', 'lid', 'cookware', 'dish', 'cutting board', 'thermos',
  ]),
  BinCategory('Food & Pantry', '🥫', 2, [
    'can', 'canned', 'rice', 'pasta', 'flour', 'sugar', 'salt', 'pepper', 'spice', 'snack', 'cereal', 'coffee', 'tea',
    'sauce', 'oil', 'beans', 'soup', 'water bottle', 'food', 'jar',
  ]),
  BinCategory('Clothing', '👕', 0, [
    'shirt', 't-shirt', 'tee', 'top', 'sweater', 'hoodie', 'jacket', 'coat', 'pants', 'jeans', 'shorts', 'skirt',
    'dress', 'sock', 'underwear', 'scarf', 'glove', 'hat', 'cap', 'belt', 'shoe', 'boot', 'sneaker', 'sandal',
    'clothes', 'clothing', 'uniform', 'pajama', 'swimsuit', 'tops', 'bottoms', 'shoes',
  ]),
  BinCategory('Linens', '🛏️', 0, [
    'towel', 'sheet', 'blanket', 'pillow', 'pillowcase', 'comforter', 'duvet', 'quilt', 'curtain', 'tablecloth', 'linen',
  ]),
  BinCategory('Holiday & Decor', '🎄', 0, [
    'ornament', 'christmas', 'halloween', 'easter', 'wreath', 'garland', 'lights string', 'string lights', 'decoration',
    'decor', 'candle', 'frame', 'vase', 'costume', 'tinsel', 'stocking', 'pumpkin', 'holiday', 'gift wrap', 'wrapping',
  ]),
  BinCategory('Toys & Games', '🧸', 0, [
    'toy', 'lego', 'doll', 'puzzle', 'board game', 'game', 'cards', 'action figure', 'plush', 'stuffed', 'block',
    'ball', 'kids', 'nerf', 'car toy',
  ]),
  BinCategory('Sports & Outdoor', '⚽', 2, [
    'tent', 'sleeping bag', 'camping', 'lantern', 'flashlight', 'hiking', 'fishing', 'rod', 'tackle', 'helmet',
    'bike', 'bicycle', 'pump', 'racket', 'bat', 'glove sports', 'skate', 'ski', 'snorkel', 'cooler', 'frisbee',
  ]),
  BinCategory('Garden', '🌱', 3, [
    'seed', 'soil', 'fertilizer', 'hose', 'sprinkler', 'pruner', 'shears', 'rake', 'shovel', 'trowel garden', 'planter',
    'pot plant', 'garden', 'weed', 'mulch',
  ]),
  BinCategory('Cleaning', '🧽', 2, [
    'sponge', 'cleaner', 'detergent', 'soap', 'bleach', 'mop', 'broom', 'brush cleaning', 'rag', 'cloth', 'wipes',
    'vacuum', 'duster', 'trash bag', 'paper towel', 'disinfectant',
  ]),
  BinCategory('Automotive', '🚗', 3, [
    'motor oil', 'coolant', 'jumper cables', 'tire', 'wiper', 'car', 'jack', 'funnel', 'antifreeze', 'spark plug',
  ]),
  BinCategory('Health & Personal', '🧴', 1, [
    'medicine', 'vitamin', 'bandage', 'first aid', 'toothbrush', 'toothpaste', 'shampoo', 'lotion', 'razor',
    'cosmetic', 'makeup', 'hair', 'brush hair', 'comb', 'sunscreen',
  ]),
  BinCategory('Paint & Finishing', '🎨', 3, [
    'paint can', 'primer', 'stain', 'varnish', 'roller', 'paint tray', 'drop cloth', 'spackle', 'putty', 'sandpaper',
    'caulk', 'tape painter',
  ]),
  BinCategory('General', '📦', 1, []),
];

/// Spanish keywords, so item names the AI writes in Spanish (Settings >
/// Language) still sort offline. Matching folds accents, so 'lapiz' and
/// 'lápiz' both hit. Kept apart from the English lists so English scoring
/// never changes.
const Map<String, List<String>> kSpanishKeywords = {
  'Tools': [
    'martillo', 'destornillador', 'desarmador', 'llave inglesa', 'llave allen', 'llave hexagonal', 'juego de llaves',
    'pinzas', 'alicates', 'taladro', 'sierra', 'cincel', 'nivel', 'flexómetro', 'cinta métrica', 'dado', 'matraca',
    'trinquete', 'abrazadera', 'prensa', 'lijadora', 'esmeriladora', 'multímetro', 'cúter', 'navaja', 'mazo',
    'barreta', 'palanca', 'lima', 'tornillo de banco', 'atornillador', 'herramienta', 'escuadra',
    'pistola de silicón', 'llana', 'detector de vigas',
  ],
  'Hardware': [
    'tornillo', 'perno', 'tuerca', 'arandela', 'rondana', 'clavo', 'taquete', 'ancla', 'bisagra', 'soporte',
    'ménsula', 'gancho', 'remache', 'grapa', 'cincho', 'resorte', 'cadena', 'conexión', 'conector de tubería',
    'válvula', 'imán', 'pestillo', 'herraje', 'ferretería',
  ],
  'Electrical': [
    'cargador', 'adaptador', 'batería', 'pila', 'extensión', 'multicontacto', 'regleta', 'alambre', 'contacto',
    'enchufe', 'interruptor', 'apagador', 'foco', 'bombilla', 'lámpara', 'luz', 'luces', 'fusible',
    'pastilla eléctrica', 'módem', 'control remoto', 'teléfono', 'celular', 'tableta', 'computadora', 'teclado',
    'ratón', 'bocina', 'altavoz', 'audífonos', 'auriculares', 'cámara', 'consola', 'electrónica', 'circuito',
    'soldador', 'cautín', 'pantalla',
  ],
  'Craft': [
    'estambre', 'hilo', 'tela', 'aguja', 'pegamento', 'resistol', 'pintura acrílica', 'pintura', 'pincel', 'tijeras',
    'listón', 'chaquira', 'fieltro', 'lienzo', 'costura', 'botón', 'esténcil', 'plumón', 'marcador', 'crayón',
    'crayola', 'diamantina', 'brillantina', 'calcomanía', 'pegatina', 'manualidad', 'manualidades', 'plastilina',
    'arcilla', 'bordado', 'tejido',
  ],
  'Office & Paper': [
    'papel', 'pluma', 'bolígrafo', 'lápiz', 'lápices', 'cuaderno', 'libreta', 'carpeta', 'engrapadora', 'grapadora',
    'cinta adhesiva', 'etiqueta', 'documento', 'recibo', 'factura', 'libro', 'revista', 'instructivo', 'impresora',
    'tinta', 'tóner', 'calculadora', 'nota adhesiva', 'post-it',
  ],
  'Kitchen': [
    'sartén', 'olla', 'plato', 'tazón', 'taza', 'vaso', 'utensilio', 'tenedor', 'cuchara', 'cuchillo',
    'juego de cuchillos', 'espátula', 'batidor', 'licuadora', 'batidora', 'repostería', 'molde para hornear',
    'tupper', 'táper', 'recipiente', 'trastes', 'vajilla', 'tabla de picar', 'termo',
  ],
  'Food & Pantry': [
    'lata', 'enlatado', 'arroz', 'harina', 'azúcar', 'sal', 'pimienta', 'especia', 'botana', 'galletas', 'café',
    'salsa', 'aceite', 'frijol', 'frijoles', 'sopa', 'botella de agua', 'agua', 'comida', 'frasco', 'despensa',
    'alimento',
  ],
  'Clothing': [
    'camisa', 'camiseta', 'playera', 'blusa', 'suéter', 'sudadera', 'chamarra', 'chaqueta', 'abrigo', 'pantalón',
    'jeans', 'vaqueros', 'falda', 'vestido', 'calcetín', 'ropa interior', 'bufanda', 'guante', 'gorro',
    'gorra', 'sombrero', 'cinturón', 'zapato', 'bota', 'tenis', 'sandalia', 'ropa', 'uniforme', 'pijama',
    'traje de baño',
  ],
  'Linens': [
    'toalla', 'sábana', 'cobija', 'manta', 'almohada', 'funda', 'edredón', 'cobertor', 'colcha', 'cortina', 'mantel',
    'ropa de cama', 'blancos',
  ],
  'Holiday & Decor': [
    'adorno', 'esfera navideña', 'navidad', 'navideño', 'navideña', 'halloween', 'pascua', 'corona', 'guirnalda',
    'luces navideñas', 'serie de luces', 'decoración', 'vela', 'marco', 'portarretratos', 'florero', 'jarrón',
    'disfraz', 'oropel', 'calabaza', 'fiesta', 'papel de regalo', 'envoltura', 'nacimiento',
  ],
  'Toys & Games': [
    'juguete', 'muñeca', 'muñeco', 'rompecabezas', 'juego de mesa', 'videojuego', 'cartas', 'baraja',
    'figura de acción', 'peluche', 'bloques', 'pelota', 'balón', 'niños', 'carrito',
  ],
  'Sports & Outdoor': [
    'casa de campaña', 'tienda de campaña', 'bolsa de dormir', 'saco de dormir', 'acampar', 'campamento', 'linterna',
    'senderismo', 'pesca', 'caña de pescar', 'anzuelo', 'casco', 'bicicleta', 'bici', 'bomba de aire', 'inflador',
    'raqueta', 'bate', 'guante de béisbol', 'patines', 'patineta', 'esquí', 'hielera', 'deporte',
  ],
  'Garden': [
    'semilla', 'tierra', 'abono', 'fertilizante', 'manguera', 'aspersor', 'tijeras de podar', 'podadora', 'rastrillo',
    'pala', 'maceta', 'jardín', 'jardinería', 'hierba', 'mantillo',
  ],
  'Cleaning': [
    'esponja', 'limpiador', 'detergente', 'jabón', 'cloro', 'blanqueador', 'trapeador', 'mopa', 'escoba',
    'cepillo de limpieza', 'trapo', 'paño', 'toallitas', 'aspiradora', 'plumero', 'bolsa de basura',
    'bolsas de basura', 'toallas de papel', 'papel higiénico', 'desinfectante', 'limpieza',
  ],
  'Automotive': [
    'aceite de motor', 'anticongelante', 'refrigerante', 'cables pasa corriente', 'llanta', 'neumático',
    'limpiaparabrisas', 'auto', 'coche', 'carro', 'gato hidráulico', 'embudo', 'bujía', 'refacción',
  ],
  'Health & Personal': [
    'medicina', 'medicamento', 'vitamina', 'curita', 'venda', 'vendaje', 'botiquín', 'primeros auxilios',
    'cepillo de dientes', 'pasta de dientes', 'pasta dental', 'champú', 'crema', 'loción', 'rasuradora',
    'navaja de afeitar', 'cosmético', 'maquillaje', 'cabello', 'peine', 'cepillo para el cabello', 'bloqueador',
    'protector solar',
  ],
  'Paint & Finishing': [
    'lata de pintura', 'bote de pintura', 'galón de pintura', 'sellador', 'tinte para madera', 'barniz', 'rodillo',
    'charola para pintar', 'bandeja de pintura', 'lona', 'resanador', 'masilla', 'lija', 'papel de lija', 'silicón',
    'cinta de pintor', 'impermeabilizante',
  ],
};

const String kGeneralCategory = 'General';

final Map<String, BinCategory> _byName = {for (final c in kBinCategories) c.name.toLowerCase(): c};

/// Names in the order the AI sees them.
List<String> get kCategoryNames => [for (final c in kBinCategories) c.name];

/// Older builds wrote these. Map them onto current names.
const Map<String, String> _legacy = {
  'tops': 'Clothing',
  'bottoms': 'Clothing',
  'shoes': 'Clothing',
  'gear': 'Sports & Outdoor',
  'electronics': 'Electrical',
  'unknown': 'General',
  'empty': 'General',
  'misc': 'General',
  'miscellaneous': 'General',
  'office': 'Office & Paper',
  'paper': 'Office & Paper',
  'books': 'Office & Paper',
  'food': 'Food & Pantry',
  'pantry': 'Food & Pantry',
  'toys': 'Toys & Games',
  'decor': 'Holiday & Decor',
  'holiday': 'Holiday & Decor',
  'sports': 'Sports & Outdoor',
  'outdoor': 'Sports & Outdoor',
  'camping': 'Sports & Outdoor',
  'health': 'Health & Personal',
  'paint': 'Paint & Finishing',
};

/// Returns the canonical category for any name (case-insensitive), or null.
BinCategory? categoryByName(String? name) {
  if (name == null) return null;
  final key = name.trim().toLowerCase();
  if (key.isEmpty) return null;
  final direct = _byName[key];
  if (direct != null) return direct;
  final legacy = _legacy[key];
  if (legacy != null) return _byName[legacy.toLowerCase()];
  return null;
}

/// Canonical category name, falling back to General.
String canonicalCategory(String? name) => categoryByName(name)?.name ?? kGeneralCategory;

/// Weight rank for shelf placement (heavier goes lower).
int categoryWeight(String? name) => categoryByName(name)?.weight ?? 1;

const Map<String, String> _fold = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ñ': 'n', 'ç': 'c',
};

/// Lower case, accents folded (so Spanish names match), punctuation to spaces.
String _norm(String s) => s
    .toLowerCase()
    .split('')
    .map((ch) => _fold[ch] ?? ch)
    .join()
    .replaceAll(RegExp(r'[^a-z0-9 \-]'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// English keywords as written, then Spanish (multi-word first so the more
/// specific phrase scores), all folded the same way as the item text.
final Map<String, List<String>> _matchLists = {
  for (final c in kBinCategories)
    c.name: [
      ...c.keywords,
      ...[
        ...(kSpanishKeywords[c.name] ?? const <String>[]).where((k) => k.contains(' ')),
        ...(kSpanishKeywords[c.name] ?? const <String>[]).where((k) => !k.contains(' ')),
      ].map(_norm),
    ],
};

bool _containsWord(String haystack, String needle) {
  if (needle.contains(' ')) return haystack.contains(needle);
  final pattern = RegExp('(^| )${RegExp.escape(needle)}(e?s)?( |\$)');
  return pattern.hasMatch(haystack);
}

/// Offline guess from item names. Each item votes with its quantity weight.
/// Returns General when nothing matches.
String inferCategory(Iterable<String> itemNames, {String contents = ''}) {
  final scores = <String, double>{};
  final texts = [...itemNames, if (itemNames.isEmpty && contents.isNotEmpty) ...contents.split(RegExp(r'[,\n;]'))];
  for (final raw in texts) {
    final text = _norm(raw);
    if (text.isEmpty) continue;
    for (final cat in kBinCategories) {
      for (final kw in _matchLists[cat.name]!) {
        if (_containsWord(text, kw)) {
          // Multi-word keywords are more specific.
          scores[cat.name] = (scores[cat.name] ?? 0) + (kw.contains(' ') ? 2.0 : 1.0);
          break;
        }
      }
    }
  }
  if (scores.isEmpty) return kGeneralCategory;
  final best = scores.entries.reduce((a, b) {
    if (a.value != b.value) return a.value > b.value ? a : b;
    // Stable tie-break: earlier in the taxonomy wins.
    return kCategoryNames.indexOf(a.key) <= kCategoryNames.indexOf(b.key) ? a : b;
  });
  return best.key;
}
