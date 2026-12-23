import 'dart:math' as math;

import '../models/vector.dart';
import 'ids.dart';
import 'pro_art_kit.dart';
import 'pro_assets.dart';
import 'templates.dart';

// ---------------------------------------------------------------------------
// Sticker sheets
// ---------------------------------------------------------------------------

List<VectorObject> _motif(
  String layer,
  String prefix,
  double cx,
  double cy,
  int motif,
  List<String> c,
) {
  final ink = c[5];
  switch (motif % 9) {
    case 0: // smiley
      return [
        proEllipse(layer, '$prefix Base', cx, cy, 56, 56,
            proFillStyle(c[1], stroke: true, strokeColor: ink, strokeWidth: 4)),
        proEllipse(layer, '$prefix Eye L', cx - 18, cy - 10, 5, 8,
            proFillStyle(ink)),
        proEllipse(layer, '$prefix Eye R', cx + 18, cy - 10, 5, 8,
            proFillStyle(ink)),
        proPath(
          layer,
          '$prefix Smile',
          [
            Point(cx - 24, cy + 14),
            Point(cx - 10, cy + 28),
            Point(cx + 10, cy + 28),
            Point(cx + 24, cy + 14),
          ],
          style: proStrokeStyle(ink, width: 5),
          smooth: true,
        ),
      ];
    case 1: // starburst
      return [
        proPoly(
          layer,
          '$prefix Burst',
          cx,
          cy,
          64,
          proFillStyle(c[2], stroke: true, strokeColor: ink, strokeWidth: 4),
          sides: 14,
          isStar: true,
          innerRatio: 0.76,
        ),
        proPoly(layer, '$prefix Burst Center', cx, cy, 24, proFillStyle(c[1]),
            sides: 8, isStar: true, innerRatio: 0.5),
      ];
    case 2: // leaf sprig
      return [
        proPath(
          layer,
          '$prefix Stem',
          [
            Point(cx, cy + 58),
            Point(cx - 3, cy + 8),
            Point(cx + 4, cy - 38),
          ],
          style: proStrokeStyle(ink, width: 5),
          smooth: true,
        ),
        proEllipse(layer, '$prefix Leaf L', cx - 26, cy - 4, 30, 12,
            proFillStyle(c[1]), rotation: -38),
        proEllipse(layer, '$prefix Leaf R', cx + 26, cy - 4, 30, 12,
            proFillStyle(c[2]), rotation: 38),
        proEllipse(layer, '$prefix Leaf Top', cx + 3, cy - 42, 25, 10,
            proFillStyle(c[3]), rotation: 80),
      ];
    case 3: // lightning bolt
      return [
        proPath(
          layer,
          '$prefix Bolt',
          [
            Point(cx + 10, cy - 62),
            Point(cx - 38, cy + 8),
            Point(cx - 4, cy + 6),
            Point(cx - 18, cy + 62),
            Point(cx + 40, cy - 12),
            Point(cx + 4, cy - 8),
          ],
          style: proFillStyle(c[1], stroke: true, strokeColor: ink, strokeWidth: 4),
          closed: true,
        ),
      ];
    case 4: // daisy flower
      return [
        for (var i = 0; i < 5; i++)
          proEllipse(
            layer,
            '$prefix Petal ${i + 1}',
            cx + 26 * math.cos(i * 1.2566),
            cy + 26 * math.sin(i * 1.2566),
            27,
            15,
            proFillStyle(i.isEven ? c[1] : c[3]),
            rotation: i * 72.0,
          ),
        proEllipse(layer, '$prefix Flower Center', cx, cy, 20, 20,
            proFillStyle(ink)),
        proEllipse(layer, '$prefix Flower Dot', cx, cy, 8, 8,
            proFillStyle(c[1])),
      ];
    case 5: // heart
      return [
        proPoly(layer, '$prefix Heart Diamond', cx, cy + 10, 48,
            proFillStyle(c[0]), sides: 4, rotation: 45),
        proEllipse(layer, '$prefix Heart L', cx - 27, cy - 18, 28, 28,
            proFillStyle(c[0])),
        proEllipse(layer, '$prefix Heart R', cx + 27, cy - 18, 28, 28,
            proFillStyle(c[0])),
        proEllipse(layer, '$prefix Heart Shine', cx - 22, cy - 24, 10, 7,
            proFillStyle(c[4]), rotation: -28),
      ];
    case 6: // chat bubble
      return [
        proRect(layer, '$prefix Chat Bubble', cx - 62, cy - 50, 124, 80,
            proFillStyle(c[3]), rx: 24),
        proPoly(layer, '$prefix Chat Tail', cx - 30, cy + 36, 18,
            proFillStyle(c[3]), sides: 3, rotation: 180),
        for (var i = 0; i < 3; i++)
          proEllipse(layer, '$prefix Chat Dot ${i + 1}', cx - 28 + i * 28,
              cy - 10, 7, 7, proFillStyle(ink)),
      ];
    case 7: // star
      return [
        proPoly(
          layer,
          '$prefix Star',
          cx,
          cy,
          62,
          proFillStyle(c[1], stroke: true, strokeColor: ink, strokeWidth: 4),
          sides: 5,
          isStar: true,
          innerRatio: 0.46,
        ),
        proEllipse(layer, '$prefix Star Shine', cx - 18, cy - 20, 10, 6,
            proFillStyle(c[4]), rotation: -28),
      ];
    default: // wave
      return [
        proPath(
          layer,
          '$prefix Wave',
          [
            Point(cx - 58, cy + 12),
            Point(cx - 34, cy - 12),
            Point(cx - 10, cy + 12),
            Point(cx + 14, cy - 12),
            Point(cx + 38, cy + 12),
            Point(cx + 60, cy - 8),
          ],
          style: proStrokeStyle(c[1], width: 10),
          smooth: true,
        ),
        proPath(
          layer,
          '$prefix Wave Under',
          [
            Point(cx - 50, cy + 40),
            Point(cx - 26, cy + 24),
            Point(cx - 2, cy + 42),
            Point(cx + 22, cy + 24),
            Point(cx + 46, cy + 40),
          ],
          style: proStrokeStyle(c[2], width: 7),
          smooth: true,
        ),
      ];
  }
}

List<VectorObject> _stickerCell(
  String layer,
  String name,
  double cx,
  double cy,
  int index,
  ColorPalette palette,
  String caption,
) {
  final c = palette.colors;
  final round = index % 3 != 1;
  final accent = c[index % 3];
  final objects = <VectorObject>[];
  if (round) {
    objects.add(proEllipse(
      layer,
      '$name Die-cut',
      cx,
      cy - 8,
      112,
      104,
      proFillStyle('#FFFFFF', stroke: true, strokeColor: '#E2E8F0', strokeWidth: 2, strokeOpacity: 0.35),
    ));
    objects.add(proEllipse(
      layer,
      '$name Color Backing',
      cx,
      cy - 8,
      102,
      94,
      proFillStyle(c[4], stroke: true, strokeColor: accent, strokeWidth: 7),
    ));
  } else {
    objects.add(proRect(
      layer,
      '$name Die-cut',
      cx - 112,
      cy - 116,
      224,
      204,
      proFillStyle('#FFFFFF', stroke: true, strokeColor: '#E2E8F0', strokeWidth: 2, strokeOpacity: 0.35),
      rx: 40,
    ));
    objects.add(proRect(
      layer,
      '$name Color Backing',
      cx - 102,
      cy - 107,
      204,
      186,
      proFillStyle(c[4], stroke: true, strokeColor: accent, strokeWidth: 7),
      rx: 34,
    ));
  }
  objects.addAll(_motif(layer, name, cx, cy - 8, index, c));
  if (caption.isNotEmpty) {
    objects.add(proText(
      layer,
      '$name Caption',
      caption,
      cx - 104,
      cy + 60,
      208,
      30,
      fontSize: 16,
      fontWeight: '700',
      align: TextAlignType.center,
      letterSpacing: 1.5,
      color: '#0F172A',
    ));
  }
  return objects;
}

VectorDocument _stickerSheet({
  required String name,
  required String heading,
  required String paletteId,
  required String background,
  required String titleColor,
  required List<int> motifs,
  required List<String> captions,
}) {
  final layerBg = uid('layer');
  final layerArt = uid('layer');
  final layerType = uid('layer');
  final palette = proPaletteById(paletteId);
  final c = palette.colors;
  return proDocument(
    name,
    1200,
    1200,
    background: background,
    layers: [
      Layer(id: layerBg, name: 'Sheet Backdrop'),
      Layer(id: layerArt, name: 'Stickers'),
      Layer(id: layerType, name: 'Sheet Title'),
    ],
    objects: [
      proRect(layerBg, 'Sheet Background', 0, 0, 1200, 1200,
          proFillStyle(background)),
      proRect(layerBg, 'Header Strip', 56, 46, 1088, 74,
          proPatternStyle('halftone-dots', c[5], scale: 0.6, opacity: 0.16),
          rx: 18),
      proText(layerType, 'Sheet Heading', heading, 76, 60, 900, 48,
          fontFamily: 'Space Grotesk',
          fontSize: 28,
          fontWeight: '700',
          letterSpacing: 3,
          color: titleColor),
      proText(
        layerType,
        'Sheet Meta',
        'DIE-CUT · 12 STICKERS · PRO',
        760,
        66,
        368,
        32,
        fontSize: 13,
        fontWeight: '600',
        align: TextAlignType.right,
        letterSpacing: 1.4,
        fontFamily: 'JetBrains Mono',
        color: titleColor,
      ),
      for (var i = 0; i < 12; i++)
        ..._stickerCell(
          layerArt,
          'Sticker ${(i + 1).toString().padLeft(2, '0')}',
          56 + 130 + (i % 4) * 276,
          150 + 150 + (i ~/ 4) * 306,
          i,
          palette,
          captions[i],
        ),
    ],
    palettes: [palette],
  );
}

VectorDocument _kawaiiStickerSheet() => _stickerSheet(
      name: 'Kawaii Doodle Sticker Sheet',
      heading: 'KAWAII DOODLE CLUB',
      paletteId: 'pro-pal-candy-pop',
      background: '#FFF1E6',
      titleColor: '#1B1B3A',
      motifs: const [0, 2, 4, 5, 6, 1, 3, 0, 4, 2, 5, 7],
      captions: const [
        'HELLO!',
        'LEAFY',
        'BLOOM',
        'SWEET',
        'CHAT',
        'NEW',
        'ZAP',
        'SMILE',
        'DAISY',
        'SPROUT',
        'LOVE',
        'STAR',
      ],
    );

VectorDocument _retroStickerSheet() => _stickerSheet(
      name: 'Retro Goods Sticker Sheet',
      heading: 'RETRO GOODS CLUB',
      paletteId: 'pro-pal-midnight-neon',
      background: '#0B1026',
      titleColor: '#F8FAFC',
      motifs: const [1, 7, 8, 1, 0, 3, 1, 7, 8, 1, 0, 3],
      captions: const [
        'GOOD VIBES',
        'STAY WILD',
        'NEW DROP',
        'CLASSIC',
        'SMILE',
        'LIVE LOUD',
        'BADGE CLUB',
        'STAR',
        'WAVES',
        'ORIGINAL',
        'HAPPY',
        'ZAP',
      ],
    );

VectorDocument _botanicalStickerSheet() => _stickerSheet(
      name: 'Botanical Study Sticker Sheet',
      heading: 'BOTANICAL STUDY',
      paletteId: 'pro-pal-botanical-ink',
      background: '#F4F1E8',
      titleColor: '#1F3D2B',
      motifs: const [2, 4, 8, 2, 4, 2, 8, 4, 2, 4, 2, 8],
      captions: const [
        'LEAF',
        'BLOOM',
        'GROW',
        'SAGE',
        'PETAL',
        'FERN',
        'WILD',
        'DAISY',
        'SPROUT',
        'BUD',
        'STEM',
        'ROOT',
      ],
    );

VectorDocument _streetwearStickerSheet() => _stickerSheet(
      name: 'Streetwear Club Sticker Sheet',
      heading: 'STREETWEAR CLUB',
      paletteId: 'pro-pal-risograph',
      background: '#FDF6E3',
      titleColor: '#111111',
      motifs: const [3, 1, 7, 8, 0, 3, 1, 7, 8, 3, 0, 1],
      captions: const [
        'LOUD',
        'BOLD',
        'STAR',
        'NO RULES',
        'SMILE',
        'ZAP',
        'NEW',
        'ICON',
        'WAVE',
        'RIOT',
        'HAPPY',
        'FRESH',
      ],
    );

// ---------------------------------------------------------------------------
// Art prints with bleed + trim guides
// ---------------------------------------------------------------------------

List<Guide> _bleedGuides(double w, double h, double bleed) => [
      proGuide(true, bleed),
      proGuide(true, w - bleed),
      proGuide(false, bleed),
      proGuide(false, h - bleed),
    ];

VectorDocument _galleryPrint() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-midnight-neon');
  const w = 1276.0;
  const h = 1790.0;
  const bleed = 18.0;
  return proDocument(
    'Gallery Art Print — A4 + Bleed',
    w,
    h,
    background: '#0B1026',
    dpi: 150,
    layers: [
      Layer(id: bg, name: 'Full Bleed Backdrop'),
      Layer(id: art, name: 'Landscape Art'),
      Layer(id: type, name: 'Typography'),
    ],
    guides: _bleedGuides(w, h, bleed),
    palettes: [palette],
    objects: [
      proRect(bg, 'Bleed Backdrop', 0, 0, w, h,
          proGradientStyle([(0, '#0B1026'), (0.6, '#1B2A5B'), (1, '#4F7DF3')], angle: 160)),
      proEllipse(
        art,
        'Setting Sun',
        640,
        650,
        300,
        300,
        proGradientStyle([(0, '#F472B6'), (0.55, '#F59E0B'), (1, '#FDE68A')], angle: 130),
      ),
      proEllipse(art, 'Sun Halo', 640, 650, 344, 344,
          proStrokeStyle('#5EEAD4', width: 3, opacity: 0.55)),
      proPath(
        art,
        'Dune Far',
        [
          Point(-20, 1040),
          Point(240, 900),
          Point(520, 970),
          Point(820, 850),
          Point(1100, 940),
          Point(1300, 880),
          Point(1300, 1830),
          Point(-20, 1830),
        ],
        style: proFillStyle('#1B2A5B'),
        smooth: true,
        closed: true,
      ),
      proPath(
        art,
        'Dune Mid',
        [
          Point(-20, 1180),
          Point(280, 1040),
          Point(580, 1120),
          Point(900, 980),
          Point(1160, 1060),
          Point(1300, 1010),
          Point(1300, 1830),
          Point(-20, 1830),
        ],
        style: proFillStyle('#0B1026', opacity: 0.93),
        smooth: true,
        closed: true,
      ),
      proPath(
        art,
        'Dune Front',
        [
          Point(-20, 1370),
          Point(320, 1220),
          Point(660, 1300),
          Point(980, 1180),
          Point(1300, 1260),
          Point(1300, 1830),
          Point(-20, 1830),
        ],
        style: proFillStyle('#5EEAD4', opacity: 0.95),
        smooth: true,
        closed: true,
      ),
      proEllipse(art, 'Moon', 980, 300, 46, 46, proFillStyle('#F8FAFC')),
      proEllipse(art, 'Moon Cut', 1000, 288, 42, 42, proFillStyle('#1B2A5B')),
      proText(type, 'Print Kicker', 'WORKS ON PAPER  /  EDITION 01', 92, 78, 620, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 17,
          fontWeight: '600',
          letterSpacing: 2.2,
          color: '#5EEAD4'),
      proText(type, 'Print Title', 'AFTER\nTHE SUN', 86, 1428, 920, 250,
          fontFamily: 'Playfair Display',
          fontSize: 142,
          fontWeight: '700',
          lineHeight: 0.94,
          color: '#F8FAFC'),
      proText(type, 'Print Footer', 'GALLERY SERIES · 2026 · 300 × 420 MM', 92, 1694, 800, 30,
          fontFamily: 'JetBrains Mono',
          fontSize: 15,
          letterSpacing: 1.6,
          color: '#94A3B8'),
      proPoly(type, 'Edition Dot', 1150, 1710, 15, proFillStyle('#F472B6'),
          sides: 12, isStar: true, innerRatio: 0.62),
    ],
  );
}

VectorDocument _botanicalPrint() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-botanical-ink');
  final c = palette.colors;
  const w = 1790.0;
  const h = 2516.0;
  const bleed = 18.0;
  return proDocument(
    'Botanical Print — A3 + Bleed',
    w,
    h,
    background: '#F4F1E8',
    dpi: 150,
    layers: [
      Layer(id: bg, name: 'Paper & Pattern'),
      Layer(id: art, name: 'Botanical Forms'),
      Layer(id: type, name: 'Typography'),
    ],
    guides: _bleedGuides(w, h, bleed),
    palettes: [palette],
    objects: [
      proRect(bg, 'Paper Stock', 0, 0, w, h,
          proFillStyle('#F4F1E8')),
      proRect(
        bg,
        'Faint Leaf Pattern',
        110,
        360,
        1570,
        1420,
        proPatternStyle('botanical-leaf', c[0], scale: 2.1, opacity: 0.09),
        rx: 30,
      ),
      proRect(
        art,
        'Arch Frame',
        170,
        210,
        1450,
        1820,
        proStrokeStyle(c[0], width: 9),
        rx: 420,
      ),
      proEllipse(art, 'Sun Disc', 895, 760, 190, 190, proFillStyle(c[2])),
      proPath(
        art,
        'Main Stem',
        [
          Point(895, 1660),
          Point(860, 1260),
          Point(910, 900),
          Point(880, 560),
        ],
        style: proStrokeStyle(c[0], width: 9),
        smooth: true,
      ),
      for (var i = 0; i < 7; i++)
        proEllipse(
          art,
          'Main Leaf ${i + 1}',
          895 + (i.isEven ? -1 : 1) * 120,
          1470 - i * 142,
          122,
          47,
          proFillStyle(i.isEven ? c[1] : c[3]),
          rotation: i.isEven ? -38 : 38,
        ),
      proEllipse(art, 'Top Bud', 884, 530, 54, 92, proFillStyle(c[4]),
          rotation: 86),
      proEllipse(art, 'Flower L', 610, 1260, 70, 38, proFillStyle(c[1]),
          rotation: -28),
      proEllipse(art, 'Flower R', 1180, 1260, 70, 38, proFillStyle(c[1]),
          rotation: 28),
      proPath(
        art,
        'Flower Stem',
        [
          Point(895, 1580),
          Point(720, 1450),
          Point(610, 1260),
        ],
        style: proStrokeStyle(c[0], width: 7),
        smooth: true,
      ),
      proPath(
        art,
        'Flower Stem R',
        [
          Point(895, 1500),
          Point(1070, 1400),
          Point(1180, 1260),
        ],
        style: proStrokeStyle(c[0], width: 7),
        smooth: true,
      ),
      proText(type, 'Botanical Title', 'HERBARIUM', 170, 2040, 1450, 220,
          fontFamily: 'Playfair Display',
          fontSize: 168,
          fontWeight: '600',
          align: TextAlignType.center,
          letterSpacing: 8,
          color: c[0]),
      proText(type, 'Botanical Subtitle', 'STUDY NO. 04  ·  LEAVES, ROOTS & QUIET GROWTH', 170, 2250, 1450, 40,
          fontFamily: 'JetBrains Mono',
          fontSize: 21,
          fontWeight: '500',
          align: TextAlignType.center,
          letterSpacing: 2.4,
          color: c[1]),
      proLine(type, 'Footer Rule', 560, 2360, 1230, 2360, 3, c[0], opacity: 0.45),
      proText(type, 'Botanical Edition', 'A3 · 297 × 420 MM · 3 MM BLEED', 170, 2390, 1450, 36,
          fontFamily: 'JetBrains Mono',
          fontSize: 17,
          letterSpacing: 1.8,
          align: TextAlignType.center,
          color: c[5]),
    ],
  );
}

VectorDocument _retroPosterPrint() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-risograph');
  final c = palette.colors;
  const w = 1824.0;
  const h = 2424.0;
  const bleed = 12.0;
  return proDocument(
    'Retro Poster — 18×24 + Bleed',
    w,
    h,
    background: c[4],
    dpi: 100,
    layers: [
      Layer(id: bg, name: 'Poster Backdrop'),
      Layer(id: art, name: 'Retro Shapes'),
      Layer(id: type, name: 'Poster Type'),
    ],
    guides: _bleedGuides(w, h, bleed),
    palettes: [palette],
    objects: [
      proRect(bg, 'Paper', 0, 0, w, h, proFillStyle(c[4])),
      proRect(
        bg,
        'Sunset Gradient',
        0,
        0,
        w,
        1550,
        proGradientStyle([(0, c[1]), (0.55, c[2]), (1, c[3])], angle: 160),
      ),
      proRect(
        bg,
        'Hatch Overlay',
        0,
        0,
        w,
        1550,
        proPatternStyle('diagonal-hatch', c[0], scale: 2.2, opacity: 0.14),
      ),
      proEllipse(art, 'Retro Sun', 912, 820, 470, 470, proFillStyle(c[0])),
      for (var i = 0; i < 4; i++)
        proEllipse(
          art,
          'Sun Ring ${i + 1}',
          912,
          820,
          390 - i * 78.0,
          390 - i * 78.0,
          proStrokeStyle(i.isEven ? c[2] : c[4], width: 22 - i * 3),
        ),
      proEllipse(art, 'Sun Core', 912, 820, 130, 130, proFillStyle(c[4])),
      proPath(
        art,
        'Poster Hills',
        [
          Point(-20, 1650),
          Point(280, 1470),
          Point(580, 1560),
          Point(920, 1420),
          Point(1270, 1530),
          Point(1500, 1450),
          Point(1840, 1540),
          Point(1840, 2460),
          Point(-20, 2460),
        ],
        style: proFillStyle(c[0]),
        smooth: true,
        closed: true,
      ),
      proPoly(type, 'Poster Starburst', 1500, 260, 128, proFillStyle(c[4]),
          sides: 16, isStar: true, innerRatio: 0.7),
      proText(type, 'Poster Kicker', 'LIVE MUSIC  ·  OPEN AIR  ·  ALL NIGHT', 150, 1630, 1400, 44,
          fontFamily: 'JetBrains Mono',
          fontSize: 25,
          fontWeight: '600',
          letterSpacing: 3,
          color: c[4]),
      proText(type, 'Poster Title', 'RADIO\nSUNSET', 140, 1720, 1540, 520,
          fontFamily: 'Bebas Neue',
          fontSize: 300,
          fontWeight: '400',
          lineHeight: 0.88,
          color: c[4]),
      proText(type, 'Poster Date', 'SAT 24.08  /  DOORS 18:00', 150, 2250, 1300, 46,
          fontFamily: 'Space Grotesk',
          fontSize: 32,
          fontWeight: '600',
          letterSpacing: 2,
          color: c[2]),
    ],
  );
}

VectorDocument _typographyPrint() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-cafe-cream');
  final c = palette.colors;
  const w = 1236.0;
  const h = 1536.0;
  const bleed = 18.0;
  return proDocument(
    'Typography Manifesto — 8×10 + Bleed',
    w,
    h,
    background: '#FFF8EE',
    dpi: 150,
    layers: [
      Layer(id: bg, name: 'Paper'),
      Layer(id: art, name: 'Accent Marks'),
      Layer(id: type, name: 'Manifesto Type'),
    ],
    guides: _bleedGuides(w, h, bleed),
    palettes: [palette],
    objects: [
      proRect(bg, 'Warm Paper', 0, 0, w, h, proFillStyle('#FFF8EE')),
      proRect(bg, 'Inset Border', 72, 72, w - 144, h - 144,
          proStrokeStyle(c[0], width: 3, opacity: 0.8), rx: 8),
      proRect(art, 'Terracotta Bar', 118, 172, 180, 22, proFillStyle(c[1]),
          rx: 11),
      proText(type, 'Manifesto Kicker', 'TYPE STUDY  /  VOL. 01', 118, 124, 600, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 17,
          fontWeight: '600',
          letterSpacing: 2.2,
          color: c[1]),
      proText(type, 'Manifesto Headline', 'MAKE\nSOMETHING\nBEAUTIFUL.', 112, 280, 1012, 760,
          fontFamily: 'Playfair Display',
          fontSize: 168,
          fontWeight: '700',
          lineHeight: 0.98,
          color: c[0]),
      proText(type, 'Manifesto Italic', 'Even if nobody asked.', 118, 1080, 720, 96,
          fontFamily: 'Playfair Display',
          fontSize: 55,
          fontWeight: '400',
          italic: true,
          color: c[5]),
      proEllipse(art, 'Seal Circle', 1018, 1140, 72, 72,
          proFillStyle(c[1], stroke: true, strokeColor: c[0], strokeWidth: 3)),
      proText(type, 'Seal Type', 'PRINT\nSERIES', 960, 1104, 116, 72,
          fontFamily: 'Space Grotesk',
          fontSize: 17,
          fontWeight: '700',
          align: TextAlignType.center,
          letterSpacing: 1.4,
          lineHeight: 1.15,
          color: '#FFF8EE'),
      proLine(type, 'Footer Rule', 118, 1328, 1118, 1328, 2, c[0], opacity: 0.35),
      proText(type, 'Footer Left', 'ARSIRAN PRESS · 2026', 118, 1360, 500, 32,
          fontFamily: 'JetBrains Mono',
          fontSize: 16,
          letterSpacing: 1.5,
          color: c[0]),
      proText(type, 'Footer Right', '8 × 10 IN · BLEED 3 MM', 660, 1368, 458, 32,
          fontFamily: 'JetBrains Mono',
          fontSize: 15,
          align: TextAlignType.right,
          letterSpacing: 1.3,
          color: c[1]),
    ],
  );
}

// ---------------------------------------------------------------------------
// Social stories, carousels and pins
// ---------------------------------------------------------------------------

VectorDocument _storyLaunch() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-midnight-neon');
  final c = palette.colors;
  return proDocument(
    'Story Launch — New Drop',
    1080,
    1920,
    background: '#0B1026',
    layers: [
      Layer(id: bg, name: 'Story Backdrop'),
      Layer(id: art, name: 'Hero Artwork'),
      Layer(id: type, name: 'Story Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Gradient Backdrop', 0, 0, 1080, 1920,
          proGradientStyle([(0, c[0]), (0.55, c[1]), (1, c[2])], angle: 160)),
      proRect(bg, 'Screen Overlay', 0, 0, 1080, 1920,
          proPatternStyle('halftone-dots', c[4], scale: 1.6, opacity: 0.12)),
      proEllipse(art, 'Glow Orb', 790, 360, 330, 330,
          proGradientStyle([(0, c[4]), (1, c[3])], angle: 120, opacity: 0.75)),
      proRect(type, 'Top Pill', 84, 105, 330, 58, proFillStyle(c[5], opacity: 0.14),
          rx: 29),
      proText(type, 'Top Pill Copy', 'NEW DROP · 2026', 106, 122, 290, 28,
          fontFamily: 'JetBrains Mono',
          fontSize: 19,
          fontWeight: '600',
          letterSpacing: 1.8,
          color: c[5]),
      proText(type, 'Story Title', 'LAUNCH\nDAY.', 84, 506, 920, 400,
          fontFamily: 'Space Grotesk',
          fontSize: 176,
          fontWeight: '700',
          lineHeight: 0.88,
          letterSpacing: -4,
          color: c[5]),
      proText(type, 'Story Subtitle', 'A fresh collection of vector templates,\nbrushes and assets for your next idea.', 90, 930, 800, 110,
          fontSize: 30,
          fontWeight: '500',
          lineHeight: 1.35,
          color: c[5]),
      proRect(art, 'Product Card', 160, 1120, 760, 470,
          proGradientStyle([(0, c[4]), (1, c[3])], angle: 135),
          rx: 48, rotation: -4),
      proRect(art, 'Product Card Border', 180, 1140, 720, 430,
          proStrokeStyle(c[5], width: 3, opacity: 0.4), rx: 40, rotation: -4),
      proPoly(art, 'Hero Burst', 540, 1350, 160, proFillStyle(c[0]),
          sides: 18, isStar: true, innerRatio: 0.72, rotation: 8),
      proEllipse(art, 'Hero Center', 540, 1350, 82, 82, proFillStyle(c[5])),
      proPoly(art, 'Hero Star', 540, 1350, 46, proFillStyle(c[4]),
          sides: 5, isStar: true, innerRatio: 0.45),
      proButton(type, 'Story CTA', 'Shop the drop', 200, 1680, 680, 94,
          fill: c[3], textColor: c[0], radius: 28, fontSize: 32),
      proText(type, 'Story Handle', '@yourstudio  ·  link in bio', 200, 1802, 680, 34,
          fontSize: 21,
          fontWeight: '500',
          align: TextAlignType.center,
          color: c[5]),
    ],
  );
}

VectorDocument _storySale() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-terracotta-sun');
  final c = palette.colors;
  return proDocument(
    'Story Sale — Flash Offer',
    1080,
    1920,
    background: '#F8EFE4',
    layers: [
      Layer(id: bg, name: 'Sale Backdrop'),
      Layer(id: art, name: 'Sale Shapes'),
      Layer(id: type, name: 'Sale Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Cream Backdrop', 0, 0, 1080, 1920, proFillStyle(c[5])),
      proRect(bg, 'Sun Block', 0, 0, 1080, 700,
          proGradientStyle([(0, c[0]), (0.55, c[1]), (1, c[2])], angle: 135)),
      proRect(bg, 'Dots Overlay', 0, 0, 1080, 700,
          proPatternStyle('halftone-rings', c[5], scale: 1.8, opacity: 0.25)),
      proPoly(art, 'Offer Burst', 850, 280, 180, proFillStyle(c[5]),
          sides: 18, isStar: true, innerRatio: 0.76, rotation: 10),
      proText(type, 'Offer Burst Copy', '2 DAYS\nONLY', 724, 242, 252, 90,
          fontFamily: 'Space Grotesk',
          fontSize: 36,
          fontWeight: '700',
          align: TextAlignType.center,
          lineHeight: 1.05,
          color: c[0]),
      proText(type, 'Sale Title', 'THE BIG\nWEEKEND\nSALE', 84, 780, 912, 520,
          fontFamily: 'Bebas Neue',
          fontSize: 190,
          fontWeight: '400',
          lineHeight: 0.88,
          color: c[0]),
      proText(type, 'Sale Discount', '20% OFF', 88, 1300, 900, 180,
          fontFamily: 'Space Grotesk',
          fontSize: 150,
          fontWeight: '700',
          letterSpacing: -4,
          color: c[0]),
      proText(type, 'Sale Detail', 'EVERYTHING IN THE PRO LIBRARY.\nFRIDAY 8AM — SUNDAY 11PM.', 92, 1500, 900, 90,
          fontSize: 24,
          fontWeight: '600',
          lineHeight: 1.4,
          letterSpacing: 1.4,
          color: c[0]),
      proButton(type, 'Sale CTA', 'Shop the sale', 92, 1660, 590, 96,
          fill: c[0], textColor: c[5], radius: 28, fontSize: 32),
      proText(type, 'Sale Code', 'CODE  /  SLOW20', 720, 1690, 300, 36,
          fontFamily: 'JetBrains Mono',
          fontSize: 22,
          fontWeight: '600',
          align: TextAlignType.right,
          letterSpacing: 1.6,
          color: c[0]),
    ],
  );
}

VectorDocument _carouselCover() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-midnight-neon');
  final c = palette.colors;
  return proDocument(
    'Carousel Cover — 3 Ways',
    1080,
    1080,
    background: '#0B1026',
    layers: [
      Layer(id: bg, name: 'Backdrop'),
      Layer(id: art, name: 'Cover Art'),
      Layer(id: type, name: 'Cover Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Dark Backdrop', 0, 0, 1080, 1080, proFillStyle(c[0])),
      proEllipse(art, 'Orb Gradient', 850, 520, 390, 390,
          proGradientStyle([(0, c[5]), (0.45, c[3]), (1, c[2])], angle: 120)),
      proEllipse(art, 'Orb Ring', 850, 520, 420, 420,
          proStrokeStyle(c[4], width: 3, opacity: 0.55)),
      proPoly(art, 'Orb Star', 850, 520, 100, proFillStyle(c[0]),
          sides: 5, isStar: true, innerRatio: 0.45, rotation: -12),
      proText(type, 'Cover Kicker', 'PLAYBOOK  /  VOL. 03', 80, 84, 600, 36,
          fontFamily: 'JetBrains Mono',
          fontSize: 21,
          fontWeight: '600',
          letterSpacing: 2.4,
          color: c[3]),
      proText(type, 'Cover Title', '3 WAYS TO\nLEVEL UP\nYOUR ART', 76, 260, 760, 400,
          fontFamily: 'Space Grotesk',
          fontSize: 114,
          fontWeight: '700',
          lineHeight: 0.94,
          letterSpacing: -2,
          color: c[5]),
      proText(type, 'Cover Number', '01 / 03', 80, 922, 300, 40,
          fontFamily: 'JetBrains Mono',
          fontSize: 25,
          fontWeight: '600',
          letterSpacing: 2,
          color: c[5]),
      proText(type, 'Cover Swipe', 'SWIPE FOR THE TIPS  →', 560, 922, 450, 40,
          fontSize: 22,
          fontWeight: '600',
          align: TextAlignType.right,
          letterSpacing: 1.4,
          color: c[3]),
    ],
  );
}

VectorDocument _carouselTips() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  final tips = [
    ('01', 'Name every layer', 'Future you will thank present you.'),
    ('02', 'Group before you duplicate', 'Keep editable systems, not piles.'),
    ('03', 'Export a clean SVG', 'Test it in your browser before sending.'),
  ];
  return proDocument(
    'Carousel Slide — Pro Tips',
    1080,
    1080,
    background: '#F8FAFC',
    layers: [
      Layer(id: bg, name: 'Slide Backdrop'),
      Layer(id: art, name: 'Tip Cards'),
      Layer(id: type, name: 'Tip Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Paper Backdrop', 0, 0, 1080, 1080, proFillStyle(c[4])),
      proRect(bg, 'Accent Bar', 0, 0, 1080, 20, proFillStyle(c[1])),
      proText(type, 'Tips Kicker', 'PRO TIPS  /  WORKFLOW', 76, 86, 600, 36,
          fontFamily: 'JetBrains Mono',
          fontSize: 20,
          fontWeight: '600',
          letterSpacing: 2.2,
          color: c[1]),
      proText(type, 'Tips Title', 'CLEANER\nVECTOR ART', 72, 162, 700, 230,
          fontFamily: 'Space Grotesk',
          fontSize: 92,
          fontWeight: '700',
          lineHeight: 0.94,
          letterSpacing: -2,
          color: c[0]),
      proPoly(art, 'Tips Star', 896, 254, 76, proFillStyle(c[3]),
          sides: 6, isStar: true, innerRatio: 0.52, rotation: 12),
      for (var i = 0; i < tips.length; i++) ...[
        proRect(
          art,
          'Tip Card ${i + 1}',
          76,
          466 + i * 158,
          928,
          132,
          proFillStyle(i == 1 ? c[1] : c[4], stroke: true, strokeColor: i == 1 ? c[1] : c[2], strokeWidth: 2),
          rx: 26,
        ),
        proEllipse(
          art,
          'Tip Number Circle ${i + 1}',
          146,
          532 + i * 158,
          38,
          38,
          proFillStyle(i == 1 ? c[4] : c[1]),
        ),
        proText(
          type,
          'Tip Number ${i + 1}',
          tips[i].$1,
          108,
          512 + i * 158,
          76,
          40,
          fontFamily: 'JetBrains Mono',
          fontSize: 22,
          fontWeight: '700',
          align: TextAlignType.center,
          color: i == 1 ? c[1] : c[4],
        ),
        proText(
          type,
          'Tip Title ${i + 1}',
          tips[i].$2,
          208,
          494 + i * 158,
          740,
          44,
          fontSize: 32,
          fontWeight: '700',
          color: i == 1 ? c[4] : c[0],
        ),
        proText(
          type,
          'Tip Body ${i + 1}',
          tips[i].$3,
          208,
          542 + i * 158,
          740,
          34,
          fontSize: 21,
          fontWeight: '500',
          color: i == 1 ? c[4] : '#475569',
        ),
      ],
      proText(type, 'Tips Footer', 'SAVE THIS  ·  SWIPE FOR PART 3  →', 76, 1002, 928, 38,
          fontFamily: 'JetBrains Mono',
          fontSize: 19,
          fontWeight: '600',
          letterSpacing: 1.8,
          color: c[0]),
    ],
  );
}

VectorDocument _carouselCta() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-candy-pop');
  final c = palette.colors;
  return proDocument(
    'Carousel Slide — Save & Share',
    1080,
    1080,
    background: '#8338EC',
    layers: [
      Layer(id: bg, name: 'Backdrop'),
      Layer(id: art, name: 'Accents'),
      Layer(id: type, name: 'CTA Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Gradient Backdrop', 0, 0, 1080, 1080,
          proGradientStyle([(0, c[2]), (0.55, c[3]), (1, c[1])], angle: 140)),
      proRect(bg, 'Pattern Overlay', 0, 0, 1080, 1080,
          proPatternStyle('retro-arcs', c[4], scale: 2.2, opacity: 0.2)),
      proPoly(art, 'CTA Burst', 882, 228, 150, proFillStyle(c[1]),
          sides: 16, isStar: true, innerRatio: 0.74, rotation: 8),
      proEllipse(art, 'CTA Burst Center', 882, 228, 66, 66, proFillStyle(c[4])),
      proText(type, 'CTA Big', 'SAVE\nTHIS\nPOST', 72, 180, 780, 640,
          fontFamily: 'Bebas Neue',
          fontSize: 236,
          fontWeight: '400',
          lineHeight: 0.86,
          color: c[4]),
      proText(type, 'CTA Sub', 'More Pro tips every week.\nFollow @yourstudio for the next drop.', 80, 862, 700, 86,
          fontSize: 28,
          fontWeight: '600',
          lineHeight: 1.35,
          color: c[5]),
      proButton(type, 'CTA Follow Pill', 'Follow for more', 80, 964, 420, 78,
          fill: c[5], textColor: c[4], radius: 24, fontSize: 26),
    ],
  );
}

VectorDocument _pinterestPin() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-botanical-ink');
  final c = palette.colors;
  return proDocument(
    'Pinterest Pin — Studio Guide',
    1000,
    1500,
    background: '#F4F1E8',
    layers: [
      Layer(id: bg, name: 'Pin Backdrop'),
      Layer(id: art, name: 'Guide Cards'),
      Layer(id: type, name: 'Pin Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Cream Paper', 0, 0, 1000, 1500, proFillStyle(c[4])),
      proRect(bg, 'Top Pattern Band', 0, 0, 1000, 260,
          proPatternStyle('botanical-leaf', c[0], scale: 1.8, opacity: 0.16)),
      proText(type, 'Pin Kicker', 'STUDIO NOTES  /  GUIDE 04', 68, 64, 700, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 19,
          fontWeight: '600',
          letterSpacing: 2.2,
          color: c[0]),
      proText(type, 'Pin Title', 'HOW TO STYLE\nYOUR STUDIO', 64, 300, 872, 220,
          fontFamily: 'Playfair Display',
          fontSize: 88,
          fontWeight: '600',
          lineHeight: 1.02,
          color: c[0]),
      for (var i = 0; i < 3; i++) ...[
        proRect(
          art,
          'Pin Tip Card ${i + 1}',
          64,
          600 + i * 220,
          872,
          186,
          proFillStyle('#FFFFFF', opacity: 0.72, stroke: true, strokeColor: c[2], strokeWidth: 2),
          rx: 28,
        ),
        proEllipse(art, 'Pin Tip Number ${i + 1}', 146, 693 + i * 220, 42, 42,
            proFillStyle(i.isEven ? c[1] : c[5])),
        proText(
          type,
          'Pin Tip Big ${i + 1}',
          '0${i + 1}',
          104,
          672 + i * 220,
          84,
          42,
          fontFamily: 'JetBrains Mono',
          fontSize: 24,
          fontWeight: '700',
          align: TextAlignType.center,
          color: c[4],
        ),
        proText(
          type,
          'Pin Tip Title ${i + 1}',
          const ['Start with one palette', 'Group similar objects', 'Leave breathing room'][i],
          214,
          634 + i * 220,
          680,
          44,
          fontSize: 31,
          fontWeight: '700',
          color: c[0],
        ),
        proText(
          type,
          'Pin Tip Body ${i + 1}',
          const [
            'Two or three colors keep a layout calm and recognisable.',
            'Name groups and layers so edits take seconds, not minutes.',
            'Whitespace is a design element — let the art exhale.',
          ][i],
          214,
          684 + i * 220,
          660,
          56,
          fontSize: 21,
          fontWeight: '500',
          lineHeight: 1.3,
          color: '#4B5563',
        ),
      ],
      proButton(type, 'Pin CTA', 'Read the full guide', 64, 1310, 540, 86,
          fill: c[0], textColor: c[4], radius: 24, fontSize: 27),
      proText(type, 'Pin Footer', '@yourstudio', 636, 1336, 300, 36,
          fontFamily: 'JetBrains Mono',
          fontSize: 22,
          fontWeight: '600',
          align: TextAlignType.right,
          color: c[0]),
    ],
  );
}

// ---------------------------------------------------------------------------
// Logo & brand
// ---------------------------------------------------------------------------

VectorDocument _logoGrid() {
  final bg = uid('layer');
  final grid = uid('layer');
  final marks = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  const cells = [
    (70.0, 70.0),
    (506.0, 70.0),
    (942.0, 70.0),
    (70.0, 510.0),
    (506.0, 510.0),
    (942.0, 510.0),
  ];
  const labels = [
    'PRIMARY LOCKUP',
    'MONOGRAM',
    'WORDMARK',
    'REVERSED',
    'BADGE',
    'STACKED',
  ];
  return proDocument(
    'Logo Grid — Monogram System',
    1400,
    1000,
    background: '#FFFFFF',
    layers: [
      Layer(id: bg, name: 'Grid Guides'),
      Layer(id: grid, name: 'Logo Lockups'),
      Layer(id: marks, name: 'Marks & Symbols'),
      Layer(id: type, name: 'Logo Labels'),
    ],
    palettes: [palette],
    objects: [
      proText(type, 'Grid Heading', 'LOGO GRID  /  MONOGRAM SYSTEM', 70, 26, 900, 32,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '600',
          letterSpacing: 2.2,
          color: c[1]),
      for (var i = 0; i < cells.length; i++) ...[
        proRect(
          bg,
          'Logo Cell ${i + 1}',
          cells[i].$1,
          cells[i].$2,
          388,
          400,
          proStrokeStyle('#CBD5E1', width: 1.5, dash: StrokeDashType.dashed),
          rx: 18,
        ),
        proText(type, 'Logo Label ${i + 1}', labels[i], cells[i].$1, cells[i].$2 + 358, 388, 28,
            fontFamily: 'JetBrains Mono',
            fontSize: 13,
            fontWeight: '600',
            align: TextAlignType.center,
            letterSpacing: 1.5,
            color: '#64748B'),
      ],
      // 1. Primary lockup
      proEllipse(grid, 'Primary Mark', 264, 204, 58, 58, proFillStyle(c[1])),
      proPoly(marks, 'Primary Star', 264, 204, 26, proFillStyle(c[4]),
          sides: 5, isStar: true, innerRatio: 0.45),
      proText(type, 'Primary Wordmark', 'NORTH STUDIO', 112, 280, 304, 44,
          fontFamily: 'Space Grotesk',
          fontSize: 35,
          fontWeight: '700',
          letterSpacing: 3,
          align: TextAlignType.center,
          color: c[0]),
      proText(type, 'Primary Tagline', 'DESIGN & MOTION', 142, 326, 244, 24,
          fontFamily: 'JetBrains Mono',
          fontSize: 12.5,
          fontWeight: '600',
          letterSpacing: 2,
          align: TextAlignType.center,
          color: c[1]),
      // 2. Monogram
      proRect(grid, 'Monogram Tile', 636, 170, 120, 120, proFillStyle(c[0]), rx: 30),
      proText(type, 'Monogram Letter', 'N', 636, 190, 120, 84,
          fontFamily: 'Space Grotesk',
          fontSize: 76,
          fontWeight: '700',
          align: TextAlignType.center,
          color: c[4]),
      proText(type, 'Monogram Caption', 'NORTH°', 636, 314, 120, 28,
          fontFamily: 'Space Grotesk',
          fontSize: 20,
          fontWeight: '600',
          align: TextAlignType.center,
          letterSpacing: 1.5,
          color: c[0]),
      // 3. Wordmark
      proText(type, 'Wordmark Text', 'north°', 982, 192, 292, 96,
          fontFamily: 'Space Grotesk',
          fontSize: 86,
          fontWeight: '700',
          align: TextAlignType.center,
          letterSpacing: -2,
          color: c[0]),
      proEllipse(marks, 'Wordmark Dot', 1234, 198, 16, 16, proFillStyle(c[3])),
      // 4. Reversed
      proRect(grid, 'Reversed Card', 124, 570, 280, 230, proFillStyle(c[0]), rx: 24),
      proEllipse(marks, 'Reversed Mark', 218, 650, 42, 42, proFillStyle(c[2])),
      proEllipse(marks, 'Reversed Mark Cut', 232, 642, 34, 34, proFillStyle(c[0])),
      proText(type, 'Reversed Wordmark', 'NORTH STUDIO', 144, 722, 240, 40,
          fontFamily: 'Space Grotesk',
          fontSize: 28,
          fontWeight: '700',
          letterSpacing: 2.2,
          align: TextAlignType.center,
          color: c[4]),
      // 5. Badge
      proEllipse(grid, 'Badge Ring Outer', 700, 690, 112, 112,
          proStrokeStyle(c[0], width: 5)),
      proEllipse(grid, 'Badge Ring Inner', 700, 690, 88, 88,
          proStrokeStyle(c[1], width: 2.5)),
      proPoly(marks, 'Badge Star', 700, 674, 25, proFillStyle(c[3]),
          sides: 5, isStar: true, innerRatio: 0.45),
      proText(type, 'Badge Text', 'NORTH\nSTUDIO', 620, 710, 160, 62,
          fontFamily: 'Space Grotesk',
          fontSize: 22,
          fontWeight: '700',
          align: TextAlignType.center,
          lineHeight: 1.08,
          letterSpacing: 1.5,
          color: c[0]),
      // 6. Stacked mark
      proPoly(grid, 'Stacked Star', 1128, 650, 66, proFillStyle(c[1]),
          sides: 6, isStar: true, innerRatio: 0.5),
      proEllipse(marks, 'Stacked Star Dot', 1128, 650, 24, 24, proFillStyle(c[4])),
      proText(type, 'Stacked Name', 'NORTH STUDIO', 958, 748, 340, 40,
          fontFamily: 'Space Grotesk',
          fontSize: 32,
          fontWeight: '700',
          letterSpacing: 3,
          align: TextAlignType.center,
          color: c[0]),
      proText(type, 'Stacked Tag', 'VECTOR BRAND SYSTEM', 978, 792, 300, 24,
          fontFamily: 'JetBrains Mono',
          fontSize: 12.5,
          fontWeight: '600',
          letterSpacing: 1.8,
          align: TextAlignType.center,
          color: c[1]),
    ],
  );
}

VectorDocument _brandBoard() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  final hex = [for (final color in c) color];
  return proDocument(
    'Brand Board — Identity System',
    1600,
    1000,
    background: '#F8FAFC',
    layers: [
      Layer(id: bg, name: 'Board Layout'),
      Layer(id: art, name: 'Logo & Color'),
      Layer(id: type, name: 'Typography & Voice'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Board Paper', 0, 0, 1600, 1000, proFillStyle(c[4])),
      proRect(art, 'Logo Card', 64, 70, 500, 860,
          proGradientStyle([(0, c[0]), (1, c[1])], angle: 145),
          rx: 36),
      proRect(art, 'Logo Card Pattern', 64, 70, 500, 860,
          proPatternStyle('halftone-dots', c[2], scale: 1.3, opacity: 0.16),
          rx: 36),
      proEllipse(art, 'Brand Mark Halo', 184, 246, 96, 96,
          proStrokeStyle(c[2], width: 3, opacity: 0.6)),
      proPoly(art, 'Brand Mark', 184, 246, 76, proFillStyle(c[2]),
          sides: 6, isStar: true, innerRatio: 0.52),
      proEllipse(art, 'Brand Mark Dot', 184, 246, 26, 26, proFillStyle(c[4])),
      proText(type, 'Brand Name', 'KROMA', 104, 392, 420, 130,
          fontFamily: 'Space Grotesk',
          fontSize: 112,
          fontWeight: '700',
          letterSpacing: -2,
          color: c[4]),
      proText(type, 'Brand Tagline', 'Make ideas move.', 110, 540, 400, 60,
          fontFamily: 'Playfair Display',
          fontSize: 40,
          fontWeight: '400',
          italic: true,
          color: c[2]),
      proLine(type, 'Brand Rule', 110, 630, 518, 630, 2, c[4], opacity: 0.25),
      proText(type, 'Brand Descriptor', 'VECTOR BRAND SYSTEM\nBOARD 01 / 2026', 110, 670, 400, 70,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '500',
          lineHeight: 1.5,
          letterSpacing: 1.6,
          color: c[4]),
      proText(type, 'Palette Heading', 'COLOR PALETTE', 640, 88, 600, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '600',
          letterSpacing: 2.2,
          color: c[0]),
      for (var i = 0; i < 6; i++) ...[
        proRect(
          art,
          'Palette Swatch ${i + 1}',
          640 + (i % 3) * 286,
          150 + (i ~/ 3) * 216,
          250,
          140,
          proFillStyle(c[i], stroke: true, strokeColor: '#CBD5E1', strokeWidth: 1.5),
          rx: 22,
        ),
        proText(
          type,
          'Palette Hex ${i + 1}',
          hex[i],
          648 + (i % 3) * 286,
          300 + (i ~/ 3) * 216,
          236,
          28,
          fontFamily: 'JetBrains Mono',
          fontSize: 16,
          fontWeight: '600',
          color: c[0],
        ),
      ],
      proText(type, 'Type Heading', 'TYPOGRAPHY', 640, 592, 600, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '600',
          letterSpacing: 2.2,
          color: c[0]),
      proText(type, 'Display Sample', 'Aa', 640, 634, 240, 190,
          fontFamily: 'Playfair Display',
          fontSize: 180,
          fontWeight: '700',
          color: c[1]),
      proText(type, 'Type Hierarchy', 'Display  /  Space Grotesk 64\nHeading  /  Space Grotesk 32\nBody  /  Plus Jakarta Sans 18', 900, 650, 620, 132,
          fontFamily: 'Space Grotesk',
          fontSize: 25,
          fontWeight: '600',
          lineHeight: 1.55,
          color: c[0]),
      proRect(art, 'Brand Voice Card', 640, 824, 900, 106,
          proFillStyle(c[0]), rx: 22),
      proText(type, 'Brand Voice Copy', 'BOLD  ·  CLEAR  ·  USEFUL  ·  HUMAN', 672, 860, 836, 40,
          fontFamily: 'JetBrains Mono',
          fontSize: 24,
          fontWeight: '600',
          align: TextAlignType.center,
          letterSpacing: 3,
          color: c[4]),
    ],
  );
}

VectorDocument _appIconGrid() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  final labels = [
    'Primary',
    'Midnight',
    'Sunset',
    'Mono',
    'Line',
    'Pattern',
    'Glyph',
    'Sticker',
    'Alt',
  ];
  final fills = [
    proGradientStyle([(0, c[1]), (1, c[2])], angle: 145),
    proFillStyle(c[0]),
    proGradientStyle([(0, c[3]), (1, '#F472B6')], angle: 135),
    proFillStyle(c[4], stroke: true, strokeColor: c[0], strokeWidth: 8),
    proFillStyle(c[4], stroke: true, strokeColor: c[1], strokeWidth: 8),
    proPatternStyle('halftone-dots', c[0], scale: 1.15, opacity: 0.95),
    proGradientStyle([(0, c[0]), (1, c[1])], angle: 135),
    proFillStyle(c[2]),
    proGradientStyle([(0, '#FDE68A'), (1, c[3])], angle: 120),
  ];
  final iconObjects = <VectorObject>[];
  final markObjects = <VectorObject>[];
  final labelObjects = <VectorObject>[];
  for (var i = 0; i < 9; i++) {
    final col = i % 3;
    final row = i ~/ 3;
    final cx = 210.0 + col * 390.0;
    final cy = 215.0 + row * 356.0;
    iconObjects.add(proRect(
      bg,
      'Icon Tile ${i + 1}',
      cx - 112,
      cy - 112,
      224,
      224,
      fills[i],
      rx: 54,
    ));
    final dark = i == 1 || i == 6;
    final ink = i == 3 ? c[0] : (dark || i == 0 ? c[4] : c[0]);
    switch (i % 5) {
      case 0:
        markObjects.add(proPoly(bg, 'Icon Mark ${i + 1}', cx, cy, 70, proFillStyle(ink),
            sides: 6, isStar: true, innerRatio: 0.52));
        break;
      case 1:
        markObjects.add(proEllipse(bg, 'Icon Mark ${i + 1}', cx, cy, 64, 64,
            proStrokeStyle(ink, width: 13)));
        markObjects.add(proEllipse(bg, 'Icon Mark Dot ${i + 1}', cx, cy, 22, 22,
            proFillStyle(ink)));
        break;
      case 2:
        markObjects.add(proPoly(bg, 'Icon Mark ${i + 1}', cx, cy, 70, proFillStyle(ink),
            sides: 5, isStar: true, innerRatio: 0.45, rotation: -15));
        break;
      case 3:
        markObjects.add(proText(type, 'Icon Glyph ${i + 1}', 'K', cx - 80, cy - 84, 160, 168,
            fontFamily: 'Space Grotesk',
            fontSize: 148,
            fontWeight: '700',
            align: TextAlignType.center,
            color: ink));
        break;
      default:
        markObjects.add(proPath(
          bg,
          'Icon Zig ${i + 1}',
          [
            Point(cx - 56, cy + 22),
            Point(cx - 26, cy - 28),
            Point(cx + 4, cy + 22),
            Point(cx + 34, cy - 28),
            Point(cx + 60, cy + 10),
          ],
          style: proStrokeStyle(ink, width: 14),
          smooth: true,
        ));
    }
    labelObjects.add(proText(type, 'Icon Label ${i + 1}', labels[i], cx - 100, cy + 134, 200, 30,
        fontFamily: 'JetBrains Mono',
        fontSize: 15,
        fontWeight: '600',
        align: TextAlignType.center,
        letterSpacing: 1.3,
        color: c[0]));
  }
  return proDocument(
    'App Icon Grid — 9 Directions',
    1200,
    1200,
    background: '#EEF2F7',
    layers: [
      Layer(id: bg, name: 'Icon Tiles'),
      Layer(id: art, name: 'Icon Marks'),
      Layer(id: type, name: 'Icon Labels'),
    ],
    palettes: [palette],
    objects: [
      proText(type, 'App Icon Heading', 'APP ICON GRID  /  1024 × 1024', 60, 38, 1000, 36,
          fontFamily: 'JetBrains Mono',
          fontSize: 20,
          fontWeight: '600',
          letterSpacing: 2.2,
          color: c[0]),
      ...iconObjects,
      ...markObjects,
      ...labelObjects,
    ],
  );
}

VectorDocument _businessCardSheet() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  return proDocument(
    'Business Card — Front & Back',
    1500,
    900,
    background: '#DBEAFE',
    layers: [
      Layer(id: bg, name: 'Sheet Backdrop'),
      Layer(id: art, name: 'Card Surfaces'),
      Layer(id: type, name: 'Card Details'),
    ],
    guides: [
      proGuide(true, 750),
      proGuide(false, 450),
      proGuide(true, 70),
      proGuide(true, 1430),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Studio Backdrop', 0, 0, 1500, 900,
          proGradientStyle([(0, '#DBEAFE'), (1, '#F8FAFC')], angle: 135)),
      proText(type, 'Sheet Kicker', 'BUSINESS CARD  /  FRONT & BACK  ·  3.5 × 2 IN', 70, 42, 1000, 32,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '600',
          letterSpacing: 2,
          color: c[0]),
      proRect(art, 'Front Card', 70, 240, 650, 380,
          proGradientStyle([(0, c[0]), (1, c[1])], angle: 145),
          rx: 30),
      proRect(art, 'Front Pattern', 70, 240, 650, 380,
          proPatternStyle('diagonal-hatch', c[2], scale: 1.2, opacity: 0.14),
          rx: 30),
      proEllipse(art, 'Front Mark', 170, 334, 40, 40, proFillStyle(c[2])),
      proPoly(art, 'Front Mark Star', 170, 334, 18, proFillStyle(c[4]),
          sides: 5, isStar: true, innerRatio: 0.45),
      proText(type, 'Front Name', 'ALEX MORGAN', 112, 452, 566, 62,
          fontFamily: 'Space Grotesk',
          fontSize: 50,
          fontWeight: '700',
          letterSpacing: 1,
          color: c[4]),
      proText(type, 'Front Role', 'CREATIVE DIRECTOR  ·  KROMA STUDIO', 114, 528, 550, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 17,
          fontWeight: '500',
          letterSpacing: 1.4,
          color: c[2]),
      proLine(type, 'Front Rule', 112, 574, 678, 574, 1.5, c[4], opacity: 0.35),
      proRect(art, 'Back Card', 780, 240, 650, 380,
          proFillStyle(c[4], stroke: true, strokeColor: c[2], strokeWidth: 3),
          rx: 30),
      proEllipse(art, 'Back Mark', 1290, 328, 42, 42, proFillStyle(c[1])),
      proText(type, 'Back Mark Letter', 'K', 1290, 298, 84, 64,
          fontFamily: 'Space Grotesk',
          fontSize: 54,
          fontWeight: '700',
          align: TextAlignType.center,
          color: c[4]),
      proText(type, 'Back Contact', 'hello@kroma.studio\n+62 812 0000 0000\nkroma.studio\nJakarta  ·  Remote', 842, 332, 400, 190,
          fontFamily: 'Plus Jakarta Sans',
          fontSize: 25,
          fontWeight: '500',
          lineHeight: 1.55,
          color: c[0]),
      proText(type, 'Back Tagline', 'MAKE IDEAS MOVE.', 842, 550, 400, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '600',
          letterSpacing: 2.2,
          color: c[1]),
      proText(type, 'Sheet Footer', 'PRINT AT 100%  ·  KEEP GUIDES FOR CARD BOUNDS', 70, 700, 900, 30,
          fontFamily: 'JetBrains Mono',
          fontSize: 16,
          letterSpacing: 1.5,
          color: '#64748B'),
    ],
  );
}

// ---------------------------------------------------------------------------
// Labels & packaging
// ---------------------------------------------------------------------------

VectorDocument _squareProductLabel() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-cafe-cream');
  final c = palette.colors;
  return proDocument(
    'Square Product Label — Soap Bar',
    1000,
    1000,
    background: '#FFF8EE',
    layers: [
      Layer(id: bg, name: 'Label Backdrop'),
      Layer(id: art, name: 'Label Shapes'),
      Layer(id: type, name: 'Label Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Outer Label', 42, 42, 916, 916,
          proFillStyle(c[4], stroke: true, strokeColor: c[0], strokeWidth: 6),
          rx: 44),
      proRect(art, 'Pattern Header', 66, 66, 868, 138,
          proPatternStyle('halftone-dots', c[2], scale: 1.1, opacity: 0.9),
          rx: 26),
      proRect(art, 'Header Clear Band', 66, 175, 868, 30, proFillStyle(c[4]), rx: 4),
      proEllipse(art, 'Brand Seal', 500, 368, 104, 104,
          proFillStyle(c[5], stroke: true, strokeColor: c[0], strokeWidth: 5)),
      proEllipse(art, 'Brand Seal Ring', 500, 368, 84, 84,
          proStrokeStyle(c[2], width: 2.5)),
      proPoly(art, 'Brand Seal Leaf', 500, 368, 44, proFillStyle(c[4]),
          sides: 6, isStar: true, innerRatio: 0.48, rotation: 16),
      proText(type, 'Label Brand', 'SUNDAY\nSOAP CO.', 150, 510, 700, 132,
          fontFamily: 'Playfair Display',
          fontSize: 64,
          fontWeight: '700',
          align: TextAlignType.center,
          lineHeight: 0.96,
          color: c[0]),
      proText(type, 'Label Variant', 'CEDAR & BERGAMOT  /  No. 04', 150, 672, 700, 36,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '600',
          letterSpacing: 1.8,
          align: TextAlignType.center,
          color: c[1]),
      proLine(type, 'Label Divider', 260, 730, 740, 730, 2, c[0], opacity: 0.35),
      proText(type, 'Label Details', 'SMALL BATCH · COLD PROCESS · 100 G / 3.5 OZ', 150, 752, 700, 28,
          fontFamily: 'JetBrains Mono',
          fontSize: 13.5,
          letterSpacing: 1.2,
          align: TextAlignType.center,
          color: c[5]),
      for (var i = 0; i < 26; i++)
        proRect(
          type,
          'Label Barcode ${i + 1}',
          288 + i * 17,
          808,
          i % 4 == 0 ? 7 : (i % 2 == 0 ? 5 : 2),
          70 + (i % 3 == 0 ? 8 : 0),
          proFillStyle(c[0]),
        ),
      proText(type, 'Label Barcode Text', '8 590001 240004', 284, 898, 432, 24,
          fontFamily: 'JetBrains Mono',
          fontSize: 14,
          letterSpacing: 2.2,
          align: TextAlignType.center,
          color: c[0]),
    ],
  );
}

VectorDocument _coffeeBagLabel() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-cafe-cream');
  final c = palette.colors;
  return proDocument(
    'Coffee Bag Label — Single Origin',
    900,
    1300,
    background: '#E7C9A9',
    layers: [
      Layer(id: bg, name: 'Kraft Backdrop'),
      Layer(id: art, name: 'Bag Label Shapes'),
      Layer(id: type, name: 'Coffee Details'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Kraft Bag', 0, 0, 900, 1300, proFillStyle('#E7C9A9')),
      proRect(art, 'Label Body', 108, 64, 684, 1172,
          proFillStyle(c[4], stroke: true, strokeColor: c[0], strokeWidth: 5),
          rx: 42),
      proRect(art, 'Label Pattern Strip', 140, 96, 620, 116,
          proPatternStyle('diagonal-hatch', c[0], scale: 1.4, opacity: 0.22),
          rx: 18),
      proEllipse(art, 'Coffee Mark', 450, 322, 98, 98,
          proFillStyle(c[5])),
      proEllipse(art, 'Coffee Mark Inner', 450, 322, 72, 72,
          proStrokeStyle(c[2], width: 3)),
      proText(type, 'Coffee Mark Text', 'MR', 396, 288, 108, 64,
          fontFamily: 'Playfair Display',
          fontSize: 52,
          fontWeight: '700',
          align: TextAlignType.center,
          color: c[4]),
      proText(type, 'Coffee Brand', 'MORNING\nRITUAL', 140, 456, 620, 196,
          fontFamily: 'Playfair Display',
          fontSize: 88,
          fontWeight: '700',
          lineHeight: 0.94,
          align: TextAlignType.center,
          color: c[0]),
      proText(type, 'Coffee Variant', 'SINGLE ORIGIN  /  GAYO HIGHLAND', 120, 676, 660, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 17,
          fontWeight: '600',
          letterSpacing: 1.8,
          align: TextAlignType.center,
          color: c[1]),
      proLine(type, 'Coffee Rule', 230, 730, 670, 730, 2, c[0], opacity: 0.35),
      proText(type, 'Coffee Notes', 'NOTES\nDark chocolate · orange peel · brown sugar', 140, 766, 620, 84,
          fontSize: 24,
          fontWeight: '500',
          align: TextAlignType.center,
          lineHeight: 1.45,
          color: c[0]),
      proText(type, 'Coffee Roast', 'MEDIUM ROAST\n250 G / 8.8 OZ', 140, 874, 620, 64,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '600',
          letterSpacing: 1.7,
          align: TextAlignType.center,
          lineHeight: 1.5,
          color: c[5]),
      for (var i = 0; i < 24; i++)
        proRect(
          type,
          'Coffee Barcode ${i + 1}',
          252 + i * 17,
          982,
          i % 4 == 0 ? 7 : (i % 2 == 0 ? 5 : 2),
          82 + (i % 3 == 0 ? 8 : 0),
          proFillStyle(c[0]),
        ),
      proText(type, 'Coffee Barcode Text', '8 590001 250006', 250, 1118, 400, 24,
          fontFamily: 'JetBrains Mono',
          fontSize: 14,
          letterSpacing: 2.2,
          align: TextAlignType.center,
          color: c[0]),
    ],
  );
}

VectorDocument _candleJarLabel() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-terracotta-sun');
  final c = palette.colors;
  return proDocument(
    'Candle Jar Label — Wrap',
    1200,
    800,
    background: '#2F3E36',
    layers: [
      Layer(id: bg, name: 'Jar Backdrop'),
      Layer(id: art, name: 'Label & Botanical'),
      Layer(id: type, name: 'Candle Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Dark Jar', 0, 0, 1200, 800, proFillStyle(c[4])),
      proRect(art, 'Wrap Label', 84, 68, 1032, 664,
          proFillStyle(c[5], stroke: true, strokeColor: c[2], strokeWidth: 4),
          rx: 30),
      proRect(art, 'Label Inner Rule', 112, 96, 976, 608,
          proStrokeStyle(c[1], width: 2, opacity: 0.55), rx: 20),
      proPath(
        art,
        'Candle Stem',
        [
          Point(240, 610),
          Point(228, 420),
          Point(252, 230),
        ],
        style: proStrokeStyle(c[3], width: 7),
        smooth: true,
      ),
      for (var i = 0; i < 5; i++)
        proEllipse(
          art,
          'Candle Leaf ${i + 1}',
          236 + (i.isEven ? -1 : 1) * 52,
          520 - i * 72,
          55,
          21,
          proFillStyle(i.isEven ? c[3] : c[1]),
          rotation: i.isEven ? -35 : 35,
        ),
      proEllipse(art, 'Candle Flower', 252, 214, 36, 36, proFillStyle(c[1])),
      proText(type, 'Candle Kicker', 'SMALL BATCH  /  HAND POURED', 500, 128, 520, 30,
          fontFamily: 'JetBrains Mono',
          fontSize: 16,
          fontWeight: '600',
          letterSpacing: 1.8,
          color: c[1]),
      proText(type, 'Candle Brand', 'EMBER\n& FIG', 492, 188, 540, 190,
          fontFamily: 'Playfair Display',
          fontSize: 102,
          fontWeight: '700',
          lineHeight: 0.92,
          color: c[0]),
      proLine(type, 'Candle Rule', 500, 404, 1018, 404, 2, c[0], opacity: 0.35),
      proText(type, 'Candle Notes', 'WOOD SMOKE · RIPE FIG · CEDAR', 500, 436, 520, 32,
          fontFamily: 'JetBrains Mono',
          fontSize: 17,
          fontWeight: '500',
          letterSpacing: 1.6,
          color: c[1]),
      proText(type, 'Candle Details', '8 OZ  ·  COCONUT-SOY WAX\n45–50 HOUR BURN TIME', 500, 508, 520, 70,
          fontSize: 24,
          fontWeight: '600',
          lineHeight: 1.5,
          color: c[0]),
      proEllipse(art, 'Candle Seal', 892, 618, 58, 58,
          proFillStyle(c[1], stroke: true, strokeColor: c[0], strokeWidth: 3)),
      proText(type, 'Candle Seal Text', 'NO. 07', 844, 600, 96, 36,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '700',
          align: TextAlignType.center,
          color: c[5]),
    ],
  );
}

VectorDocument _shippingLabel() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-terracotta-sun');
  final c = palette.colors;
  return proDocument(
    'Shipping Box — Handle With Care',
    1200,
    900,
    background: '#D98E5F',
    layers: [
      Layer(id: bg, name: 'Kraft Box'),
      Layer(id: art, name: 'Stamps & Tape'),
      Layer(id: type, name: 'Shipping Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Kraft Front', 0, 0, 1200, 900, proFillStyle(c[1])),
      proRect(bg, 'Kraft Pattern', 0, 0, 1200, 900,
          proPatternStyle('diagonal-hatch', c[0], scale: 2.4, opacity: 0.1)),
      proRect(art, 'Tape Strip', 0, 110, 1200, 72, proFillStyle(c[0], opacity: 0.85)),
      proText(type, 'Tape Copy', 'KROMA STUDIO  ·  FRAGILE  ·  KROMA STUDIO  ·  FRAGILE', 66, 130, 1068, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 19,
          fontWeight: '600',
          letterSpacing: 2.6,
          align: TextAlignType.center,
          color: c[5]),
      proText(type, 'Shipping Title', 'HANDLE\nWITH CARE', 70, 260, 780, 260,
          fontFamily: 'Oswald',
          fontSize: 118,
          fontWeight: '700',
          lineHeight: 0.94,
          color: c[4]),
      proPoly(art, 'Arrow Up L', 860, 300, 52, proFillStyle(c[4]),
          sides: 3, rotation: 0),
      proRect(art, 'Arrow Stem L', 846, 320, 28, 112, proFillStyle(c[4]), rx: 8),
      proPoly(art, 'Arrow Up R', 970, 300, 52, proFillStyle(c[4]),
          sides: 3, rotation: 0),
      proRect(art, 'Arrow Stem R', 956, 320, 28, 112, proFillStyle(c[4]), rx: 8),
      proText(type, 'Side Up', 'THIS SIDE UP', 760, 442, 380, 38,
          fontFamily: 'JetBrains Mono',
          fontSize: 22,
          fontWeight: '700',
          align: TextAlignType.center,
          letterSpacing: 2,
          color: c[4]),
      proRect(art, 'Fragile Stamp Frame', 74, 578, 360, 152,
          proStrokeStyle(c[0], width: 6), rx: 18, rotation: -3),
      proText(type, 'Fragile Stamp', 'FRAGILE\nHANDLE GENTLY', 94, 592, 320, 110,
          fontFamily: 'Oswald',
          fontSize: 42,
          fontWeight: '700',
          align: TextAlignType.center,
          lineHeight: 1.08,
          rotation: -3,
          color: c[0]),
      proRect(art, 'Address Label', 540, 568, 580, 260,
          proFillStyle(c[5], stroke: true, strokeColor: c[0], strokeWidth: 3),
          rx: 20),
      proText(type, 'Address To', 'SHIP TO\nAlex Morgan\nJl. Contoh No. 12\nJakarta 12190', 574, 596, 512, 150,
          fontSize: 25,
          fontWeight: '500',
          lineHeight: 1.45,
          color: c[0]),
      proLine(type, 'Address Rule', 574, 744, 1086, 744, 1.5, c[0], opacity: 0.4),
      proText(type, 'Order Ref', 'ORDER  #A-10482  ·  1.2 KG', 574, 760, 512, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '600',
          letterSpacing: 1.4,
          color: c[0]),
    ],
  );
}

// ---------------------------------------------------------------------------
// Presentation layouts
// ---------------------------------------------------------------------------

VectorDocument _pitchCover() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  return proDocument(
    'Pitch Deck Cover — 16:9',
    1920,
    1080,
    background: '#101828',
    layers: [
      Layer(id: bg, name: 'Deck Backdrop'),
      Layer(id: art, name: 'Deck Accents'),
      Layer(id: type, name: 'Cover Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Dark Backdrop', 0, 0, 1920, 1080, proFillStyle(c[0])),
      proRect(bg, 'Subtle Screen', 0, 0, 1920, 1080,
          proPatternStyle('halftone-dots', c[4], scale: 2.8, opacity: 0.06)),
      proEllipse(art, 'Gradient Orb', 1530, 420, 390, 390,
          proGradientStyle([(0, c[1]), (0.55, c[2]), (1, c[3])], angle: 130)),
      proEllipse(art, 'Orb Ring', 1530, 420, 432, 432,
          proStrokeStyle(c[4], width: 2.5, opacity: 0.35)),
      proPoly(art, 'Orb Star', 1530, 420, 120, proFillStyle(c[0]),
          sides: 6, isStar: true, innerRatio: 0.5, rotation: -10),
      proEllipse(type, 'Deck Mark', 130, 112, 26, 26, proFillStyle(c[2])),
      proText(type, 'Deck Brand', 'KROMA  /  PITCH 2026', 172, 96, 620, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 21,
          fontWeight: '600',
          letterSpacing: 2.4,
          color: c[2]),
      proText(type, 'Deck Title', 'YOUR BIG\nIDEA, SHIPPED.', 120, 300, 1180, 250,
          fontFamily: 'Space Grotesk',
          fontSize: 120,
          fontWeight: '700',
          lineHeight: 0.92,
          letterSpacing: -3,
          color: c[4]),
      proText(type, 'Deck Subtitle', 'A clean, confident cover for the next chapter\nof your product or studio.', 126, 566, 900, 90,
          fontSize: 29,
          fontWeight: '500',
          lineHeight: 1.4,
          color: '#CBD5E1'),
      proRect(art, 'Deck Tag Pill', 126, 760, 300, 58, proFillStyle(c[1]), rx: 29),
      proText(type, 'Deck Tag Text', 'SEED ROUND · 2026', 150, 776, 260, 28,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '600',
          align: TextAlignType.center,
          letterSpacing: 1.4,
          color: c[4]),
      proText(type, 'Deck Footer', 'Confidential  ·  kroma.studio', 126, 984, 700, 34,
          fontSize: 20,
          fontWeight: '500',
          color: '#94A3B8'),
      proText(type, 'Deck Slide No', '01', 1744, 966, 100, 44,
          fontFamily: 'JetBrains Mono',
          fontSize: 26,
          fontWeight: '600',
          align: TextAlignType.right,
          color: c[4]),
    ],
  );
}

VectorDocument _roadmapSlide() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  final milestones = [
    ('Q1', 'Research & foundations', 'Audit, interviews, and a sharper product bet.'),
    ('Q2', 'Private beta', 'First cohort of studios, weekly feedback loop.'),
    ('Q3', 'Public launch', 'Pro library, export packs, and launch partners.'),
    ('Q4', 'Scale & polish', 'Performance, collaboration, and new packs.'),
  ];
  final colors = [c[1], c[2], c[3], c[5]];
  return proDocument(
    'Roadmap Slide — 4 Quarters',
    1920,
    1080,
    background: '#F8FAFC',
    layers: [
      Layer(id: bg, name: 'Slide Backdrop'),
      Layer(id: art, name: 'Timeline'),
      Layer(id: type, name: 'Roadmap Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Light Backdrop', 0, 0, 1920, 1080, proFillStyle(c[4])),
      proText(type, 'Roadmap Kicker', 'ROADMAP  /  2026', 112, 74, 600, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 22,
          fontWeight: '600',
          letterSpacing: 2.4,
          color: c[1]),
      proText(type, 'Roadmap Title', 'Product Roadmap', 106, 130, 1300, 100,
          fontFamily: 'Space Grotesk',
          fontSize: 82,
          fontWeight: '700',
          letterSpacing: -2,
          color: c[0]),
      proLine(art, 'Timeline Track', 230, 494, 1690, 494, 4, '#CBD5E1'),
      for (var i = 0; i < milestones.length; i++) ...[
        proEllipse(art, 'Milestone Ring ${i + 1}', 250 + i * 470, 494, 48, 48,
            proFillStyle(colors[i], opacity: 0.18)),
        proEllipse(art, 'Milestone Dot ${i + 1}', 250 + i * 470, 494, 28, 28,
            proFillStyle(colors[i])),
        proRect(
          art,
          'Milestone Card ${i + 1}',
          250 + i * 470 - 186,
          610,
          372,
          260,
          proFillStyle('#FFFFFF', stroke: true, strokeColor: '#E2E8F0', strokeWidth: 1.5),
          rx: 24,
        ),
        proRect(art, 'Milestone Accent ${i + 1}', 250 + i * 470 - 186, 610, 372, 10,
            proFillStyle(colors[i]), rx: 5),
        proText(type, 'Milestone Quarter ${i + 1}', milestones[i].$1, 250 + i * 470 - 160, 400, 180, 40,
            fontFamily: 'JetBrains Mono',
            fontSize: 24,
            fontWeight: '700',
            letterSpacing: 1.8,
            color: colors[i]),
        proText(type, 'Milestone Title ${i + 1}', milestones[i].$2, 250 + i * 470 - 160, 650, 316, 72,
            fontSize: 29,
            fontWeight: '700',
            lineHeight: 1.15,
            color: c[0]),
        proText(type, 'Milestone Body ${i + 1}', milestones[i].$3, 250 + i * 470 - 160, 736, 316, 100,
            fontSize: 20,
            fontWeight: '500',
            lineHeight: 1.35,
            color: '#475569'),
      ],
      proText(type, 'Roadmap Footer', 'OWN THE OUTCOME  ·  SHIP IN SMALL BETS  ·  LEARN LOUDLY', 110, 982, 1600, 32,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '500',
          letterSpacing: 1.8,
          color: '#64748B'),
    ],
  );
}

VectorDocument _pricingSlide() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  final plans = [
    ('Starter', '\$0', ['Core vector tools', 'Local projects', 'SVG export'], false),
    ('Pro', '\$29', ['Everything in Starter', '30+ Pro brushes', '30 job templates', 'Vector packs & palettes'], true),
    ('Studio', '\$79', ['Everything in Pro', 'Team library', 'Priority support'], false),
  ];
  final cards = <VectorObject>[];
  final texts = <VectorObject>[];
  for (var i = 0; i < 3; i++) {
    final x = 160.0 + i * 556.0;
    final dark = plans[i].$4;
    final ink = dark ? c[4] : c[0];
    final muted = dark ? '#CBD5E1' : '#475569';
    cards.add(proRect(
      art,
      'Plan Card ${plans[i].$1}',
      x,
      284,
      482,
      650,
      dark
          ? proGradientStyle([(0, c[0]), (1, c[1])], angle: 150, stroke: true, strokeColor: c[1], strokeWidth: 2)
          : proFillStyle(c[4], stroke: true, strokeColor: '#E2E8F0', strokeWidth: 1.5),
      rx: 32,
    ));
    if (dark) {
      cards.add(proRect(art, 'Pro Badge', x + 318, 252, 136, 42, proFillStyle(c[3]), rx: 21));
      texts.add(proText(type, 'Pro Badge Text', 'MOST POPULAR', x + 326, 262, 120, 24,
          fontFamily: 'JetBrains Mono',
          fontSize: 11.5,
          fontWeight: '700',
          align: TextAlignType.center,
          letterSpacing: 1,
          color: c[0]));
    }
    texts.add(proText(type, 'Plan Name ${i + 1}', plans[i].$1, x + 44, 338, 360, 42,
        fontSize: 30,
        fontWeight: '700',
        color: ink));
    texts.add(proText(type, 'Plan Price ${i + 1}', plans[i].$2, x + 40, 392, 400, 110,
        fontFamily: 'Space Grotesk',
        fontSize: 96,
        fontWeight: '700',
        letterSpacing: -3,
        color: ink));
    texts.add(proText(type, 'Plan Period ${i + 1}', 'per month, billed yearly', x + 46, 496, 380, 28,
        fontSize: 18,
        fontWeight: '500',
        color: muted));
    for (var f = 0; f < plans[i].$3.length; f++) {
      texts.add(proEllipse(art, 'Plan Bullet ${i + 1}-${f + 1}', x + 62, 568 + f * 46, 7, 7,
          proFillStyle(dark ? c[2] : c[1])));
      texts.add(proText(type, 'Plan Feature ${i + 1}-${f + 1}', plans[i].$3[f], x + 84, 552 + f * 46, 360, 32,
          fontSize: 21,
          fontWeight: '500',
          color: ink));
    }
    texts.add(proButton(
      type,
      'Plan CTA ${i + 1}',
      i == 0 ? 'Start free' : 'Choose ${plans[i].$1}',
      x + 44,
      844,
      394,
      58,
      fill: dark ? c[3] : c[4],
      textColor: dark ? c[0] : c[0],
      radius: 18,
      fontSize: 21,
      stroke: !dark,
      strokeColor: '#CBD5E1',
    ));
  }
  return proDocument(
    'Pricing Slide — 3 Tiers',
    1920,
    1080,
    background: '#F8FAFC',
    layers: [
      Layer(id: bg, name: 'Slide Backdrop'),
      Layer(id: art, name: 'Plan Cards'),
      Layer(id: type, name: 'Plan Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Light Backdrop', 0, 0, 1920, 1080, proFillStyle(c[4])),
      proText(type, 'Pricing Kicker', 'PRICING', 160, 58, 300, 32,
          fontFamily: 'JetBrains Mono',
          fontSize: 22,
          fontWeight: '600',
          letterSpacing: 2.4,
          color: c[1]),
      proText(type, 'Pricing Title', 'Simple pricing for bold teams.', 154, 108, 1400, 100,
          fontFamily: 'Space Grotesk',
          fontSize: 78,
          fontWeight: '700',
          letterSpacing: -2,
          color: c[0]),
      proText(type, 'Pricing Sub', 'Start free. Upgrade when your ideas need more room.', 158, 202, 1200, 44,
          fontSize: 28,
          fontWeight: '500',
          color: '#475569'),
      ...cards,
      ...texts,
    ],
  );
}

VectorDocument _caseStudySlide() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-midnight-neon');
  final c = palette.colors;
  final metrics = [
    ('+42%', 'Faster first export'),
    ('3.2×', 'More finished projects'),
    ('18h', 'Saved every month'),
  ];
  return proDocument(
    'Case Study Slide — Results',
    1920,
    1080,
    background: '#0B1026',
    layers: [
      Layer(id: bg, name: 'Slide Backdrop'),
      Layer(id: art, name: 'Metric Cards'),
      Layer(id: type, name: 'Results Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Dark Backdrop', 0, 0, 1920, 1080, proFillStyle(c[0])),
      proEllipse(art, 'Result Orb', 1680, 160, 360, 360,
          proGradientStyle([(0, c[2]), (1, c[4])], angle: 140, opacity: 0.5)),
      proRect(bg, 'Subtle Grid', 0, 0, 1920, 1080,
          proPatternStyle('crosshatch', c[5], scale: 3.2, opacity: 0.05)),
      proText(type, 'Case Kicker', 'CASE STUDY  /  NORTH STUDIO', 100, 66, 900, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 22,
          fontWeight: '600',
          letterSpacing: 2.4,
          color: c[3]),
      proText(type, 'Case Title', 'How North Studio\nshipped 3× faster.', 96, 132, 1200, 190,
          fontFamily: 'Space Grotesk',
          fontSize: 82,
          fontWeight: '700',
          lineHeight: 1.02,
          letterSpacing: -2,
          color: c[5]),
      for (var i = 0; i < metrics.length; i++) ...[
        proRect(art, 'Metric Card ${i + 1}', 100 + i * 586, 390, 546, 294,
            proFillStyle('#111C3D', stroke: true, strokeColor: c[2], strokeWidth: 1.5, strokeOpacity: 0.6),
            rx: 28),
        proText(type, 'Metric Value ${i + 1}', metrics[i].$1, 132 + i * 586, 426, 480, 146,
            fontFamily: 'Space Grotesk',
            fontSize: 132,
            fontWeight: '700',
            letterSpacing: -4,
            color: i == 1 ? c[3] : c[5]),
        proText(type, 'Metric Label ${i + 1}', metrics[i].$2, 138 + i * 586, 583, 460, 40,
            fontSize: 26,
            fontWeight: '500',
            color: c[3]),
      ],
      proRect(art, 'Quote Card', 100, 748, 1720, 240,
          proFillStyle(c[5], opacity: 0.08, stroke: true, strokeColor: c[5], strokeWidth: 1.5, strokeOpacity: 0.2),
          rx: 28),
      proText(type, 'Quote Mark', '“', 130, 766, 120, 130,
          fontFamily: 'Playfair Display',
          fontSize: 112,
          fontWeight: '700',
          color: c[3]),
      proText(type, 'Quote Copy', 'We stopped fighting our tools. The whole team finally works\nfrom the same library — and the work shows it.', 250, 794, 1420, 104,
          fontSize: 31,
          fontWeight: '500',
          lineHeight: 1.42,
          color: c[5]),
      proText(type, 'Quote Author', 'MAYA PUTRI  ·  CREATIVE DIRECTOR, NORTH STUDIO', 252, 916, 900, 32,
          fontFamily: 'JetBrains Mono',
          fontSize: 17,
          fontWeight: '600',
          letterSpacing: 1.6,
          color: c[3]),
      proText(type, 'Case Slide No', '04', 1738, 976, 90, 42,
          fontFamily: 'JetBrains Mono',
          fontSize: 24,
          fontWeight: '600',
          align: TextAlignType.right,
          color: c[5]),
    ],
  );
}

// ---------------------------------------------------------------------------
// UI kits
// ---------------------------------------------------------------------------

VectorDocument _mobileOnboardingKit() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  final titles = ['Create', 'Customise', 'Export'];
  final copies = [
    'Draw, trace and design\nwith a stylus.',
    'Fonts, brushes and assets\nall in one place.',
    'Clean SVG, PDF and PNG\nready to share.',
  ];
  final bgs = [c[1], c[3], c[2]];
  final objects = <VectorObject>[
    proRect(bg, 'Kit Backdrop', 0, 0, 1600, 1200,
        proGradientStyle([(0, '#EEF4FF'), (1, '#F8FAFC')], angle: 140)),
    proEllipse(art, 'Backdrop Orb', 1360, 180, 330, 330,
        proGradientStyle([(0, c[2]), (1, '#DDD6FE')], angle: 130, opacity: 0.35)),
    proText(type, 'Kit Heading', 'MOBILE ONBOARDING KIT  /  3 SCREENS  ·  390 × 844', 90, 52, 1400, 38,
        fontFamily: 'JetBrains Mono',
        fontSize: 22,
        fontWeight: '600',
        letterSpacing: 2.4,
        color: c[0]),
  ];
  for (var i = 0; i < 3; i++) {
    final x = 130.0 + i * 480.0;
    const y = 200.0;
    objects.addAll([
      proRect(art, 'Phone Frame ${i + 1}', x, y, 360, 760,
          proFillStyle('#FFFFFF', stroke: true, strokeColor: c[0], strokeWidth: 6),
          rx: 52),
      proRect(art, 'Phone Notch ${i + 1}', x + 130, y + 18, 100, 26,
          proFillStyle(c[0]), rx: 13),
      proEllipse(art, 'Phone Step Orb ${i + 1}', x + 180, y + 260, 108, 108,
          proGradientStyle([(0, bgs[i]), (1, i == 1 ? c[2] : c[i == 2 ? 0 : 2])], angle: 135)),
      proPoly(art, 'Phone Step Mark ${i + 1}', x + 180, y + 260, 44, proFillStyle(c[4]),
          sides: i == 2 ? 5 : 6, isStar: i == 2, innerRatio: 0.46, rotation: 12),
      proText(type, 'Phone Step Number ${i + 1}', '0${i + 1}', x + 40, y + 104, 100, 34,
          fontFamily: 'JetBrains Mono',
          fontSize: 18,
          fontWeight: '600',
          letterSpacing: 1.4,
          color: c[1]),
      proText(type, 'Phone Step Title ${i + 1}', titles[i], x + 40, y + 414, 280, 64,
          fontFamily: 'Space Grotesk',
          fontSize: 50,
          fontWeight: '700',
          color: c[0]),
      proText(type, 'Phone Step Copy ${i + 1}', copies[i], x + 40, y + 490, 284, 66,
          fontSize: 22,
          fontWeight: '500',
          lineHeight: 1.35,
          color: '#475569'),
      for (var d = 0; d < 3; d++)
        proRect(art, 'Phone Dot ${i + 1}-${d + 1}', x + 150 + d * 24, y + 590, 12, 12,
            proFillStyle(d == i ? c[1] : '#CBD5E1'), rx: 6),
      proButton(type, 'Phone CTA ${i + 1}', i == 2 ? 'Start creating' : 'Continue', x + 36, y + 648, 288, 62,
          fill: i == 2 ? c[3] : c[1], textColor: i == 2 ? c[0] : c[4], radius: 20, fontSize: 22),
      proText(type, 'Phone Skip ${i + 1}', i == 2 ? 'Ready when you are' : 'Skip for now', x + 60, y + 722, 240, 24,
          fontSize: 15,
          fontWeight: '500',
          align: TextAlignType.center,
          color: '#64748B'),
    ]);
  }
  return proDocument(
    'Mobile Onboarding Kit — 3 Screens',
    1600,
    1200,
    background: '#EEF4FF',
    layers: [
      Layer(id: bg, name: 'Kit Backdrop'),
      Layer(id: art, name: 'Phone Frames'),
      Layer(id: type, name: 'Onboarding Copy'),
    ],
    palettes: [palette],
    objects: objects,
  );
}

VectorDocument _dashboardCardsKit() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  const card = '#0F1B33';
  const muted = '#94A3B8';
  const barHeights = [90.0, 132.0, 112.0, 172.0, 148.0, 206.0, 192.0, 240.0];
  final stats = [
    ('Total projects', '128', '+12%'),
    ('Exports this month', '842', '+28%'),
    ('Active clients', '36', '+4'),
  ];
  return proDocument(
    'Dashboard Cards Kit — Analytics',
    1600,
    1100,
    background: '#0B1220',
    layers: [
      Layer(id: bg, name: 'Dashboard Shell'),
      Layer(id: art, name: 'Cards & Charts'),
      Layer(id: type, name: 'Dashboard Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'App Background', 0, 0, 1600, 1100, proFillStyle('#0B1220')),
      proRect(bg, 'Sidebar', 0, 0, 226, 1100, proFillStyle(c[1])),
      proEllipse(bg, 'Sidebar Logo', 60, 64, 22, 22, proFillStyle(c[4])),
      proText(type, 'Sidebar Brand', 'KROMA', 96, 46, 110, 36,
          fontFamily: 'Space Grotesk',
          fontSize: 24,
          fontWeight: '700',
          letterSpacing: 1.5,
          color: c[4]),
      for (var i = 0; i < 5; i++) ...[
        proRect(art, 'Sidebar Nav Dot ${i + 1}', 40, 160 + i * 62, 12, 12,
            proFillStyle(i == 0 ? c[2] : c[4], opacity: i == 0 ? 1 : 0.4), rx: 6),
        proRect(art, 'Sidebar Nav Line ${i + 1}', 68, 157 + i * 62, 104, 16,
            proFillStyle(i == 0 ? c[4] : '#93C5FD', opacity: i == 0 ? 0.92 : 0.4), rx: 8),
      ],
      proText(type, 'Dash Title', 'Overview', 278, 64, 600, 64,
          fontFamily: 'Space Grotesk',
          fontSize: 50,
          fontWeight: '700',
          color: c[4]),
      proText(type, 'Dash Subtitle', 'Welcome back, Alex. Here is what shipped this week.', 280, 128, 760, 30,
          fontSize: 20,
          fontWeight: '500',
          color: muted),
      proEllipse(art, 'User Avatar', 1524, 92, 30, 30, proFillStyle(c[2])),
      proRect(type, 'Dash Button', 1250, 76, 220, 44, proFillStyle(c[1]), rx: 14),
      proText(type, 'Dash Button Text', '+ New project', 1270, 86, 180, 26,
          fontSize: 17,
          fontWeight: '600',
          align: TextAlignType.center,
          color: c[4]),
      for (var i = 0; i < 3; i++) ...[
        proRect(art, 'Stat Card ${i + 1}', 264 + i * 446, 196, 414, 190,
            proFillStyle(card, stroke: true, strokeColor: '#1E3A8A', strokeWidth: 1.5),
            rx: 22),
        proText(type, 'Stat Label ${i + 1}', stats[i].$1, 292 + i * 446, 224, 300, 32,
            fontSize: 19,
            fontWeight: '500',
            color: muted),
        proText(type, 'Stat Value ${i + 1}', stats[i].$2, 288 + i * 446, 264, 260, 82,
            fontFamily: 'Space Grotesk',
            fontSize: 74,
            fontWeight: '700',
            letterSpacing: -2,
            color: c[4]),
        proRect(art, 'Stat Pill ${i + 1}', 572 + i * 446, 230, 80, 30,
            proFillStyle(i == 2 ? c[3] : '#10B981', opacity: 0.2), rx: 15),
        proText(type, 'Stat Delta ${i + 1}', stats[i].$3, 582 + i * 446, 235, 60, 22,
            fontFamily: 'JetBrains Mono',
            fontSize: 14,
            fontWeight: '700',
            align: TextAlignType.center,
            color: i == 2 ? c[3] : '#34D399'),
      ],
      proRect(art, 'Chart Card', 264, 420, 850, 430,
          proFillStyle(card, stroke: true, strokeColor: '#1E3A8A', strokeWidth: 1.5),
          rx: 22),
      proText(type, 'Chart Title', 'Exports per week', 292, 450, 420, 34,
          fontSize: 24,
          fontWeight: '600',
          color: c[4]),
      proText(type, 'Chart Meta', 'Last 8 weeks', 924, 454, 164, 26,
          fontFamily: 'JetBrains Mono',
          fontSize: 15,
          fontWeight: '500',
          align: TextAlignType.right,
          color: muted),
      proLine(art, 'Chart Baseline', 300, 764, 1080, 764, 1.5, '#334155'),
      for (var i = 0; i < barHeights.length; i++)
        proRect(art, 'Chart Bar ${i + 1}', 326 + i * 92, 764 - barHeights[i], 48, barHeights[i],
            proFillStyle(i >= 5 ? c[2] : c[1], opacity: i >= 5 ? 0.95 : 0.72), rx: 12),
      proPath(
        art,
        'Chart Trend',
        [
          Point(350, 664),
          Point(444, 616),
          Point(534, 642),
          Point(624, 574),
          Point(718, 594),
          Point(804, 532),
          Point(898, 548),
          Point(986, 498),
          Point(1060, 520),
        ],
        style: proStrokeStyle(c[3], width: 5),
        smooth: true,
      ),
      for (final point in const [
        (350.0, 664.0),
        (534.0, 642.0),
        (718.0, 594.0),
        (898.0, 548.0),
        (1060.0, 520.0),
      ])
        proEllipse(art, 'Chart Trend Dot', point.$1, point.$2, 7, 7, proFillStyle(c[3])),
      proRect(art, 'Table Card', 1152, 420, 396, 430,
          proFillStyle(card, stroke: true, strokeColor: '#1E3A8A', strokeWidth: 1.5),
          rx: 22),
      proText(type, 'Table Title', 'Recent activity', 1180, 448, 300, 34,
          fontSize: 23,
          fontWeight: '600',
          color: c[4]),
      for (var i = 0; i < 5; i++) ...[
        proEllipse(
          art,
          'Table Avatar ${i + 1}',
          1192,
          526 + i * 62,
          16,
          16,
          proFillStyle((i % 3 == 0
              ? c[2]
              : i % 3 == 1
                  ? c[3]
                  : c[5])),
        ),
        proRect(art, 'Table Line ${i + 1}', 1220, 514 + i * 62, 176 - (i % 2) * 32, 12,
            proFillStyle(c[4], opacity: 0.8), rx: 6),
        proRect(art, 'Table Sub ${i + 1}', 1220, 534 + i * 62, 112, 9,
            proFillStyle(muted, opacity: 0.55), rx: 4),
        proRect(art, 'Table Status ${i + 1}', 1456, 520 + i * 62, 64, 24,
            proFillStyle(i.isEven ? c[1] : '#10B981', opacity: 0.28), rx: 12),
      ],
      proRect(art, 'Bottom Banner', 264, 894, 1284, 132,
          proGradientStyle([(0, c[1]), (1, c[2])], angle: 120), rx: 24),
      proText(type, 'Banner Kicker', 'NEW IN PRO', 300, 918, 300, 28,
          fontFamily: 'JetBrains Mono',
          fontSize: 16,
          fontWeight: '600',
          letterSpacing: 2,
          color: c[4]),
      proText(type, 'Banner Copy', '30 job-ready templates & 16 vector pattern fills', 300, 952, 900, 42,
          fontSize: 27,
          fontWeight: '600',
          color: c[4]),
      proButton(type, 'Banner CTA', 'Explore library', 1304, 936, 208, 50,
          fill: c[4], textColor: c[0], radius: 16, fontSize: 19),
    ],
  );
}

VectorDocument _formInputKit() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-brand-electric');
  final c = palette.colors;
  const fieldFill = '#F8FAFC';
  const border = '#CBD5E1';
  return proDocument(
    'Form & Input Kit — Auth Flow',
    1400,
    1000,
    background: '#F1F5F9',
    layers: [
      Layer(id: bg, name: 'Kit Backdrop'),
      Layer(id: art, name: 'Form Fields'),
      Layer(id: type, name: 'Form Copy'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Backdrop Fill', 0, 0, 1400, 1000,
          proGradientStyle([(0, '#EEF2FF'), (1, '#F8FAFC')], angle: 130)),
      proText(type, 'Form Kicker', 'FORM & INPUT KIT  /  AUTH FLOW', 60, 28, 900, 32,
          fontFamily: 'JetBrains Mono',
          fontSize: 19,
          fontWeight: '600',
          letterSpacing: 2.2,
          color: c[0]),
      proRect(art, 'Form Card', 60, 82, 760, 870,
          proFillStyle('#FFFFFF', stroke: true, strokeColor: '#E2E8F0', strokeWidth: 1.5),
          rx: 32),
      proText(type, 'Form Title', 'Create your account', 104, 126, 600, 62,
          fontFamily: 'Space Grotesk',
          fontSize: 46,
          fontWeight: '700',
          color: c[0]),
      proText(type, 'Form Sub', 'Start your 14-day Pro trial. No card required.', 106, 190, 600, 34,
          fontSize: 21,
          fontWeight: '500',
          color: '#475569'),
      for (var i = 0; i < 3; i++) ...[
        proText(
          type,
          'Field Label ${i + 1}',
          const ['Email address', 'Password', 'Workspace name'][i],
          104,
          260 + i * 142,
          460,
          30,
          fontSize: 19,
          fontWeight: '600',
          color: c[0],
        ),
        proRect(
          art,
          'Input Field ${i + 1}',
          104,
          298 + i * 142,
          672,
          72,
          proFillStyle(fieldFill, stroke: true, strokeColor: i == 0 ? c[1] : border, strokeWidth: i == 0 ? 2.5 : 1.5),
          rx: 16,
        ),
        proText(
          type,
          'Input Placeholder ${i + 1}',
          const ['alex@studio.com', 'At least 8 characters', 'Kroma Studio'][i],
          130,
          318 + i * 142,
          620,
          34,
          fontSize: 21,
          fontWeight: '500',
          color: i == 0 ? c[0] : '#64748B',
        ),
      ],
      proRect(art, 'Checkbox', 104, 704, 26, 26, proFillStyle(c[1]), rx: 8),
      proPath(
        art,
        'Checkmark',
        [
          Point(110, 718),
          Point(119, 727),
          Point(136, 708),
        ],
        style: proStrokeStyle(c[4], width: 3.5),
      ),
      proText(type, 'Checkbox Copy', 'I agree to the Terms & Privacy Policy', 144, 702, 520, 32,
          fontSize: 19,
          fontWeight: '500',
          color: '#475569'),
      proButton(type, 'Form Submit', 'Create account', 104, 774, 672, 72,
          fill: c[1], textColor: c[4], radius: 18, fontSize: 25),
      proText(type, 'Form Footer', 'Already have an account?  Sign in', 104, 874, 672, 30,
          fontSize: 19,
          fontWeight: '500',
          align: TextAlignType.center,
          color: c[1]),
      proRect(art, 'States Card', 860, 82, 480, 870,
          proFillStyle('#FFFFFF', stroke: true, strokeColor: '#E2E8F0', strokeWidth: 1.5),
          rx: 32),
      proText(type, 'States Title', 'Input states', 902, 126, 380, 48,
          fontFamily: 'Space Grotesk',
          fontSize: 35,
          fontWeight: '700',
          color: c[0]),
      for (var i = 0; i < 5; i++) ...[
        proText(
          type,
          'State Label ${i + 1}',
          const ['Default', 'Focus', 'Filled', 'Error', 'Disabled'][i],
          902,
          226 + i * 132,
          380,
          28,
          fontSize: 17,
          fontWeight: '600',
          color: i == 3 ? c[5] : '#475569',
        ),
        proRect(
          art,
          'State Field ${i + 1}',
          902,
          262 + i * 132,
          396,
          64,
          proFillStyle(i == 4 ? '#F1F5F9' : fieldFill, stroke: true, strokeColor: i == 1 ? c[1] : (i == 3 ? c[5] : border), strokeWidth: i == 1 || i == 3 ? 2.5 : 1.5),
          rx: 14,
        ),
        proText(
          type,
          'State Text ${i + 1}',
          const ['Placeholder', 'alex@studio.com', 'alex@kroma.studio', 'not-an-email', 'Disabled field'][i],
          926,
          280 + i * 132,
          352,
          32,
          fontSize: 19,
          fontWeight: '500',
          color: i == 4 ? '#94A3B8' : (i == 3 ? c[5] : c[0]),
        ),
      ],
      proText(type, 'Error Helper', 'Enter a valid email address.', 902, 904, 400, 28,
          fontSize: 17,
          fontWeight: '500',
          color: c[5]),
    ],
  );
}

VectorDocument _designTokensKit() {
  final bg = uid('layer');
  final art = uid('layer');
  final type = uid('layer');
  final palette = proPaletteById('pro-pal-pastel-studio');
  final c = palette.colors;
  const ink = '#374151';
  final labels = ['Rose', 'Blush', 'Mint', 'Sky', 'Peach', 'Slate Text'];
  return proDocument(
    'Design System Tokens — Foundations',
    1600,
    1100,
    background: '#F8FAFC',
    layers: [
      Layer(id: bg, name: 'Board Backdrop'),
      Layer(id: art, name: 'Tokens & Swatches'),
      Layer(id: type, name: 'Token Labels'),
    ],
    palettes: [palette],
    objects: [
      proRect(bg, 'Board Paper', 0, 0, 1600, 1100, proFillStyle('#F8FAFC')),
      proRect(bg, 'Top Accent', 0, 0, 1600, 16, proFillStyle(c[1])),
      proText(type, 'Tokens Kicker', 'DESIGN SYSTEM  /  FOUNDATIONS', 70, 50, 900, 36,
          fontFamily: 'JetBrains Mono',
          fontSize: 20,
          fontWeight: '600',
          letterSpacing: 2.4,
          color: ink),
      proText(type, 'Tokens Title', 'Design tokens, ready to use.', 64, 96, 1200, 88,
          fontFamily: 'Space Grotesk',
          fontSize: 68,
          fontWeight: '700',
          letterSpacing: -2,
          color: ink),
      proText(type, 'Tokens Sub', 'Color, type and component tokens for a calm, pastel product language.', 70, 186, 1200, 36,
          fontSize: 23,
          fontWeight: '500',
          color: '#6B7280'),
      for (var i = 0; i < 6; i++) ...[
        proRect(art, 'Color Token ${i + 1}', 70 + i * 246, 260, 220, 150,
            proFillStyle(c[i], stroke: true, strokeColor: '#E5E7EB', strokeWidth: 1.5),
            rx: 24),
        proText(type, 'Color Token Name ${i + 1}', labels[i], 78 + i * 246, 424, 200, 30,
            fontSize: 19,
            fontWeight: '600',
            color: ink),
        proText(type, 'Color Token Value ${i + 1}', c[i], 78 + i * 246, 454, 200, 26,
            fontFamily: 'JetBrains Mono',
            fontSize: 15,
            fontWeight: '500',
            color: '#6B7280'),
      ],
      proText(type, 'Type Section', 'TYPOGRAPHY SCALE', 70, 528, 500, 30,
          fontFamily: 'JetBrains Mono',
          fontSize: 17,
          fontWeight: '600',
          letterSpacing: 2,
          color: ink),
      proText(type, 'Type Display', 'Display 64', 70, 572, 760, 96,
          fontFamily: 'Space Grotesk',
          fontSize: 66,
          fontWeight: '700',
          color: ink),
      proText(type, 'Type Heading', 'Heading 40', 70, 678, 600, 62,
          fontFamily: 'Space Grotesk',
          fontSize: 41,
          fontWeight: '700',
          color: ink),
      proText(type, 'Type Body', 'Body 20 — Clear, friendly paragraphs for product copy and guides.', 70, 760, 780, 44,
          fontSize: 21,
          fontWeight: '500',
          color: '#4B5563'),
      proText(type, 'Type Caption', 'CAPTION 13  /  LABEL & META', 70, 818, 600, 26,
          fontFamily: 'JetBrains Mono',
          fontSize: 14,
          fontWeight: '600',
          letterSpacing: 1.6,
          color: '#6B7280'),
      proRect(art, 'Component Panel', 920, 520, 610, 506,
          proFillStyle('#FFFFFF', stroke: true, strokeColor: '#E5E7EB', strokeWidth: 1.5),
          rx: 30),
      proText(type, 'Component Heading', 'COMPONENTS', 956, 548, 300, 30,
          fontFamily: 'JetBrains Mono',
          fontSize: 17,
          fontWeight: '600',
          letterSpacing: 2,
          color: ink),
      proButton(type, 'Token Primary Button', 'Primary action', 956, 602, 258, 62,
          fill: c[3], textColor: ink, radius: 18, fontSize: 21),
      proButton(type, 'Token Secondary Button', 'Secondary', 1234, 602, 258, 62,
          fill: '#FFFFFF', textColor: ink, radius: 18, fontSize: 21, stroke: true, strokeColor: '#D1D5DB'),
      proRect(art, 'Token Input', 956, 700, 536, 66,
          proFillStyle('#F9FAFB', stroke: true, strokeColor: c[2], strokeWidth: 2),
          rx: 16),
      proText(type, 'Token Input Text', 'Input field / placeholder', 982, 718, 480, 34,
          fontSize: 20,
          fontWeight: '500',
          color: '#6B7280'),
      proRect(art, 'Token Toggle Track', 956, 814, 92, 46, proFillStyle(c[2]), rx: 23),
      proEllipse(art, 'Token Toggle Thumb', 1024, 837, 17, 17, proFillStyle(ink)),
      proText(type, 'Token Toggle Label', 'Toggle / enabled', 1072, 822, 300, 32,
          fontSize: 20,
          fontWeight: '600',
          color: ink),
      proRect(art, 'Token Badge 1', 956, 900, 126, 42, proFillStyle(c[1]), rx: 21),
      proText(type, 'Token Badge 1 Text', 'Badge', 966, 910, 106, 24,
          fontSize: 18,
          fontWeight: '600',
          align: TextAlignType.center,
          color: ink),
      proRect(art, 'Token Badge 2', 1098, 900, 160, 42, proFillStyle(c[3]), rx: 21),
      proText(type, 'Token Badge 2 Text', 'New in Pro', 1108, 910, 140, 24,
          fontSize: 18,
          fontWeight: '600',
          align: TextAlignType.center,
          color: ink),
      proRect(art, 'Token Pattern Swatch', 1274, 898, 218, 46,
          proPatternStyle('halftone-dots', ink, scale: 0.55), rx: 14),
    ],
  );
}

// ---------------------------------------------------------------------------
// Template catalog
// ---------------------------------------------------------------------------

final List<ProjectTemplate> proProjectTemplates = [
  // Sticker sheets (4)
  ProjectTemplate(
    id: 'pro-sticker-kawaii',
    title: 'Kawaii Doodle Sticker Sheet',
    category: TemplateCategory.illustration,
    proCategory: ProTemplateCategory.stickerSheets,
    categoryLabel: 'Sticker Sheet',
    description: '12 die-cut sticker layouts with cheerful doodle motifs and candy colors.',
    width: 1200,
    height: 1200,
    paletteId: 'pro-pal-candy-pop',
    createDocument: _kawaiiStickerSheet,
  ),
  ProjectTemplate(
    id: 'pro-sticker-retro',
    title: 'Retro Goods Sticker Sheet',
    category: TemplateCategory.illustration,
    proCategory: ProTemplateCategory.stickerSheets,
    categoryLabel: 'Sticker Sheet',
    description: 'Dark-ground badges, waves and badges for streetwear and merch drops.',
    width: 1200,
    height: 1200,
    paletteId: 'pro-pal-midnight-neon',
    createDocument: _retroStickerSheet,
  ),
  ProjectTemplate(
    id: 'pro-sticker-botanical',
    title: 'Botanical Study Sticker Sheet',
    category: TemplateCategory.illustration,
    proCategory: ProTemplateCategory.stickerSheets,
    categoryLabel: 'Sticker Sheet',
    description: 'Leaves, flowers and daisies on warm paper — perfect for stationery.',
    width: 1200,
    height: 1200,
    paletteId: 'pro-pal-botanical-ink',
    createDocument: _botanicalStickerSheet,
  ),
  ProjectTemplate(
    id: 'pro-sticker-streetwear',
    title: 'Streetwear Club Sticker Sheet',
    category: TemplateCategory.illustration,
    proCategory: ProTemplateCategory.stickerSheets,
    categoryLabel: 'Sticker Sheet',
    description: 'Bold type-ready stickers with bolts, stars, smiles and graffiti energy.',
    width: 1200,
    height: 1200,
    paletteId: 'pro-pal-risograph',
    createDocument: _streetwearStickerSheet,
  ),
  // Art prints with bleed (4)
  ProjectTemplate(
    id: 'pro-print-gallery',
    title: 'Gallery Art Print — A4 + Bleed',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.artPrints,
    categoryLabel: 'Art Print',
    description: 'A4 print with bleed and trim guides, layered dunes, sun and editorial type.',
    width: 1276,
    height: 1790,
    paletteId: 'pro-pal-midnight-neon',
    createDocument: _galleryPrint,
  ),
  ProjectTemplate(
    id: 'pro-print-botanical',
    title: 'Botanical Print — A3 + Bleed',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.artPrints,
    categoryLabel: 'Art Print',
    description: 'A3 archival-style botanical study with a soft leaf pattern and serif title.',
    width: 1790,
    height: 2516,
    paletteId: 'pro-pal-botanical-ink',
    createDocument: _botanicalPrint,
  ),
  ProjectTemplate(
    id: 'pro-print-retro',
    title: 'Retro Poster — 18×24 + Bleed',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.artPrints,
    categoryLabel: 'Art Print',
    description: '18×24 event poster with bleed, retro sun, hatch overlay and bold display type.',
    width: 1824,
    height: 2424,
    paletteId: 'pro-pal-risograph',
    createDocument: _retroPosterPrint,
  ),
  ProjectTemplate(
    id: 'pro-print-typography',
    title: 'Typography Manifesto — 8×10 + Bleed',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.artPrints,
    categoryLabel: 'Art Print',
    description: '8×10 quote print with bleed, inset border and high-contrast serif type.',
    width: 1236,
    height: 1536,
    paletteId: 'pro-pal-cafe-cream',
    createDocument: _typographyPrint,
  ),
  // Social (6)
  ProjectTemplate(
    id: 'pro-social-story-launch',
    title: 'Story Launch — New Drop',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.social,
    categoryLabel: 'Story',
    description: '1080×1920 launch story with gradient orb, headline and CTA.',
    width: 1080,
    height: 1920,
    paletteId: 'pro-pal-midnight-neon',
    createDocument: _storyLaunch,
  ),
  ProjectTemplate(
    id: 'pro-social-story-sale',
    title: 'Story Sale — Flash Offer',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.social,
    categoryLabel: 'Story',
    description: 'High-impact sale story with discount callout and coupon code area.',
    width: 1080,
    height: 1920,
    paletteId: 'pro-pal-terracotta-sun',
    createDocument: _storySale,
  ),
  ProjectTemplate(
    id: 'pro-social-carousel-cover',
    title: 'Carousel Cover — 3 Ways',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.social,
    categoryLabel: 'Carousel',
    description: 'Square carousel cover with oversized headline, orb artwork and swipe hint.',
    width: 1080,
    height: 1080,
    paletteId: 'pro-pal-midnight-neon',
    createDocument: _carouselCover,
  ),
  ProjectTemplate(
    id: 'pro-social-carousel-tips',
    title: 'Carousel Slide — Pro Tips',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.social,
    categoryLabel: 'Carousel',
    description: 'Square list slide with three numbered tip cards and a highlighted middle row.',
    width: 1080,
    height: 1080,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _carouselTips,
  ),
  ProjectTemplate(
    id: 'pro-social-carousel-cta',
    title: 'Carousel Slide — Save & Share',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.social,
    categoryLabel: 'Carousel',
    description: 'Closing slide with a bold save-this-post message and follow button.',
    width: 1080,
    height: 1080,
    paletteId: 'pro-pal-candy-pop',
    createDocument: _carouselCta,
  ),
  ProjectTemplate(
    id: 'pro-social-pin',
    title: 'Pinterest Pin — Studio Guide',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.social,
    categoryLabel: 'Pin',
    description: '1000×1500 how-to pin with three tip cards and a botanical pattern band.',
    width: 1000,
    height: 1500,
    paletteId: 'pro-pal-botanical-ink',
    createDocument: _pinterestPin,
  ),
  // Logo & brand (4)
  ProjectTemplate(
    id: 'pro-logo-grid',
    title: 'Logo Grid — Monogram System',
    category: TemplateCategory.illustration,
    proCategory: ProTemplateCategory.logoBrand,
    categoryLabel: 'Logo System',
    description: 'Six editable logo lockups on a presentation grid with labels.',
    width: 1400,
    height: 1000,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _logoGrid,
  ),
  ProjectTemplate(
    id: 'pro-brand-board',
    title: 'Brand Board — Identity System',
    category: TemplateCategory.illustration,
    proCategory: ProTemplateCategory.logoBrand,
    categoryLabel: 'Brand Board',
    description: 'Logo card, six-color palette, type hierarchy and brand voice panel.',
    width: 1600,
    height: 1000,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _brandBoard,
  ),
  ProjectTemplate(
    id: 'pro-app-icon-grid',
    title: 'App Icon Grid — 9 Directions',
    category: TemplateCategory.ui,
    proCategory: ProTemplateCategory.logoBrand,
    categoryLabel: 'App Icons',
    description: 'Nine 1024px icon directions using gradients, patterns and simple glyphs.',
    width: 1200,
    height: 1200,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _appIconGrid,
  ),
  ProjectTemplate(
    id: 'pro-business-card',
    title: 'Business Card — Front & Back',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.logoBrand,
    categoryLabel: 'Print Collateral',
    description: 'Front and back card layouts with markers, guides and contact block.',
    width: 1500,
    height: 900,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _businessCardSheet,
  ),
  // Labels & packaging (4)
  ProjectTemplate(
    id: 'pro-label-square',
    title: 'Square Product Label — Soap Bar',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.labelsPackaging,
    categoryLabel: 'Product Label',
    description: 'Square label with pattern header, seal, product title and barcode area.',
    width: 1000,
    height: 1000,
    paletteId: 'pro-pal-cafe-cream',
    createDocument: _squareProductLabel,
  ),
  ProjectTemplate(
    id: 'pro-label-coffee',
    title: 'Coffee Bag Label — Single Origin',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.labelsPackaging,
    categoryLabel: 'Coffee Label',
    description: 'Tall coffee pouch label with roast notes, origin copy and barcode.',
    width: 900,
    height: 1300,
    paletteId: 'pro-pal-cafe-cream',
    createDocument: _coffeeBagLabel,
  ),
  ProjectTemplate(
    id: 'pro-label-candle',
    title: 'Candle Jar Label — Wrap',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.labelsPackaging,
    categoryLabel: 'Wrap Label',
    description: 'Wide candle label with botanical sprig, scent notes and scent seal.',
    width: 1200,
    height: 800,
    paletteId: 'pro-pal-terracotta-sun',
    createDocument: _candleJarLabel,
  ),
  ProjectTemplate(
    id: 'pro-label-shipping',
    title: 'Shipping Box — Handle With Care',
    category: TemplateCategory.social,
    proCategory: ProTemplateCategory.labelsPackaging,
    categoryLabel: 'Packaging',
    description: 'Kraft shipping box layout with tape copy, fragile stamp and address label.',
    width: 1200,
    height: 900,
    paletteId: 'pro-pal-terracotta-sun',
    createDocument: _shippingLabel,
  ),
  // Presentation (4)
  ProjectTemplate(
    id: 'pro-presentation-cover',
    title: 'Pitch Deck Cover — 16:9',
    category: TemplateCategory.ui,
    proCategory: ProTemplateCategory.presentation,
    categoryLabel: 'Presentation',
    description: 'Bold 16:9 cover slide with gradient orb, title and tag pill.',
    width: 1920,
    height: 1080,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _pitchCover,
  ),
  ProjectTemplate(
    id: 'pro-presentation-roadmap',
    title: 'Roadmap Slide — 4 Quarters',
    category: TemplateCategory.ui,
    proCategory: ProTemplateCategory.presentation,
    categoryLabel: 'Presentation',
    description: 'Clean quarterly roadmap with milestone dots and four editable cards.',
    width: 1920,
    height: 1080,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _roadmapSlide,
  ),
  ProjectTemplate(
    id: 'pro-presentation-pricing',
    title: 'Pricing Slide — 3 Tiers',
    category: TemplateCategory.ui,
    proCategory: ProTemplateCategory.presentation,
    categoryLabel: 'Presentation',
    description: 'Three-plan pricing table with highlighted middle tier and feature bullets.',
    width: 1920,
    height: 1080,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _pricingSlide,
  ),
  ProjectTemplate(
    id: 'pro-presentation-case-study',
    title: 'Case Study Slide — Results',
    category: TemplateCategory.ui,
    proCategory: ProTemplateCategory.presentation,
    categoryLabel: 'Presentation',
    description: 'Dark results slide with three KPI cards, quote and accent orb.',
    width: 1920,
    height: 1080,
    paletteId: 'pro-pal-midnight-neon',
    createDocument: _caseStudySlide,
  ),
  // UI kits (4)
  ProjectTemplate(
    id: 'pro-ui-onboarding',
    title: 'Mobile Onboarding Kit — 3 Screens',
    category: TemplateCategory.ui,
    proCategory: ProTemplateCategory.uiKits,
    categoryLabel: 'UI Kit',
    description: 'Three phone frames showing create, customise and export onboarding steps.',
    width: 1600,
    height: 1200,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _mobileOnboardingKit,
  ),
  ProjectTemplate(
    id: 'pro-ui-dashboard',
    title: 'Dashboard Cards Kit — Analytics',
    category: TemplateCategory.ui,
    proCategory: ProTemplateCategory.uiKits,
    categoryLabel: 'UI Kit',
    description: 'Dark analytics dashboard with sidebar, stat cards, chart and activity table.',
    width: 1600,
    height: 1100,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _dashboardCardsKit,
  ),
  ProjectTemplate(
    id: 'pro-ui-form',
    title: 'Form & Input Kit — Auth Flow',
    category: TemplateCategory.ui,
    proCategory: ProTemplateCategory.uiKits,
    categoryLabel: 'UI Kit',
    description: 'Account form with input states, validation example and component notes.',
    width: 1400,
    height: 1000,
    paletteId: 'pro-pal-brand-electric',
    createDocument: _formInputKit,
  ),
  ProjectTemplate(
    id: 'pro-ui-tokens',
    title: 'Design System Tokens — Foundations',
    category: TemplateCategory.ui,
    proCategory: ProTemplateCategory.uiKits,
    categoryLabel: 'UI Kit',
    description: 'Pastel palette, type scale, buttons, inputs, toggles and badges in one board.',
    width: 1600,
    height: 1100,
    paletteId: 'pro-pal-pastel-studio',
    createDocument: _designTokensKit,
  ),
];



