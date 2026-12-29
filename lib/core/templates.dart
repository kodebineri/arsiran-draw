import '../models/vector.dart';
import 'ids.dart';
import 'renderer.dart' show createDefaultGradient;
import 'sample_document.dart';

enum TemplateCategory { illustration, social, ui }

/// Job-specific libraries that require the Pro entitlement.
enum ProTemplateCategory {
  stickerSheets,
  artPrints,
  social,
  logoBrand,
  labelsPackaging,
  presentation,
  uiKits,
}

extension ProTemplateCategoryLabel on ProTemplateCategory {
  String get label => switch (this) {
        ProTemplateCategory.stickerSheets => 'Sticker Sheets',
        ProTemplateCategory.artPrints => 'Art Prints',
        ProTemplateCategory.social => 'Social',
        ProTemplateCategory.logoBrand => 'Logo & Brand',
        ProTemplateCategory.labelsPackaging => 'Labels & Packaging',
        ProTemplateCategory.presentation => 'Presentation',
        ProTemplateCategory.uiKits => 'UI Kits',
      };
}

class ProjectTemplate {
  const ProjectTemplate({
    required this.id,
    required this.title,
    required this.category,
    required this.categoryLabel,
    required this.description,
    required this.width,
    required this.height,
    required this.createDocument,
    this.proCategory,
    this.paletteId,
    this.packKey,
    this.packTitle,
    this.requiredEntitlement,
  });

  final String id;
  final String title;
  final TemplateCategory category;
  final String categoryLabel;
  final String description;
  final double width;
  final double height;
  final VectorDocument Function() createDocument;

  /// Non-null for Pro-only job templates. Free starter templates leave this
  /// null and keep using [TemplateCategory] filters.
  final ProTemplateCategory? proCategory;

  /// Curated palettes bundled into the template document (Pro templates).
  final String? paletteId;

  /// Non-null for templates from a downloaded add-on pack. Add-on packs are
  /// separate one-time products, not part of Arsiran Draw Pro.
  final String? packKey;

  /// Display title of the add-on pack that owns this template.
  final String? packTitle;

  /// RevenueCat entitlement that grants access to this add-on pack template.
  final String? requiredEntitlement;

  bool get isPro => proCategory != null;

  bool get isAddOnPack => packKey != null;
}

TextObject _text({
  required String layerId,
  required String name,
  required double x,
  required double y,
  required double width,
  required double height,
  required String content,
  required String fontFamily,
  required double fontSize,
  required String fontWeight,
  TextMode textMode = TextMode.point,
  TextAlignType textAlign = TextAlignType.left,
  double lineHeight = 1.25,
  double letterSpacing = 0,
  double padding = 4,
  bool frameFillEnabled = false,
  String frameFillColor = '#FFFFFF',
  double frameFillOpacity = 0,
  bool frameStrokeEnabled = false,
  String frameStrokeColor = '#000000',
  double frameStrokeWidth = 1,
  double frameRadius = 0,
  required String fillColor,
  double fillOpacity = 1,
}) =>
    TextObject(
      id: uid('obj'),
      name: name,
      layerId: layerId,
      visible: true,
      locked: false,
      textMode: textMode,
      x: x,
      y: y,
      width: width,
      height: height,
      content: content,
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: TextFontStyle.normal,
      textAlign: textAlign,
      lineHeight: lineHeight,
      letterSpacing: letterSpacing,
      padding: padding,
      frameFillEnabled: frameFillEnabled,
      frameFillColor: frameFillColor,
      frameFillOpacity: frameFillOpacity,
      frameStrokeEnabled: frameStrokeEnabled,
      frameStrokeColor: frameStrokeColor,
      frameStrokeWidth: frameStrokeWidth,
      frameRadius: frameRadius,
      style: defaultStyle.copyWith(
        fillColor: fillColor,
        fillOpacity: fillOpacity,
        strokeEnabled: false,
      ),
    );

RectObject _rect({
  required String layerId,
  required String name,
  required double x,
  required double y,
  required double width,
  required double height,
  double rx = 0,
  double rotation = 0,
  required ObjectStyle style,
}) =>
    RectObject(
      id: uid('obj'),
      name: name,
      layerId: layerId,
      visible: true,
      locked: false,
      style: style,
      x: x,
      y: y,
      width: width,
      height: height,
      rx: rx,
      rotation: rotation,
    );

EllipseObject _ellipse({
  required String layerId,
  required String name,
  required double cx,
  required double cy,
  required double rx,
  required double ry,
  double rotation = 0,
  required ObjectStyle style,
}) =>
    EllipseObject(
      id: uid('obj'),
      name: name,
      layerId: layerId,
      visible: true,
      locked: false,
      style: style,
      cx: cx,
      cy: cy,
      rx: rx,
      ry: ry,
      rotation: rotation,
    );

VectorDocument _editorialPosterTemplate() {
  final layerBg = uid('layer');
  final layerArt = uid('layer');
  final layerType = uid('layer');
  final grad = createDefaultGradient('#2563EB').copyWith(
    angle: 135,
    stops: [
      GradientStop(id: uid('stop'), offset: 0, color: '#1D4ED8', opacity: 1),
      GradientStop(id: uid('stop'), offset: 0.55, color: '#4F46E5', opacity: 1),
      GradientStop(id: uid('stop'), offset: 1, color: '#EC4899', opacity: 0.9),
    ],
  );

  return VectorDocument(
    id: uid('doc'),
    name: 'Bauhaus Poster',
    artboard: const Artboard(
      width: 800,
      height: 1120,
      backgroundColor: '#F4F1EA',
      transparentBackground: false,
    ),
    layers: [
      Layer(id: layerBg, name: 'Paper & Frame'),
      Layer(id: layerArt, name: 'Geometry'),
      Layer(id: layerType, name: 'Typography'),
    ],
    objects: [
      _rect(
        layerId: layerBg,
        name: 'Poster Card',
        x: 56,
        y: 56,
        width: 688,
        height: 1008,
        rx: 24,
        style: defaultStyle.copyWith(
          fillColor: '#111317',
          fillOpacity: 1,
          strokeEnabled: false,
        ),
      ),
      _ellipse(
        layerId: layerArt,
        name: 'Gradient Sphere',
        cx: 400,
        cy: 470,
        rx: 210,
        ry: 210,
        style: defaultStyle.copyWith(
          fillType: FillType.linear,
          fillGradient: grad,
          fillOpacity: 1,
          strokeEnabled: false,
        ),
      ),
      _rect(
        layerId: layerArt,
        name: 'Horizon Bar',
        x: 130,
        y: 520,
        width: 540,
        height: 92,
        rotation: -8,
        style: defaultStyle.copyWith(
          fillColor: '#F59E0B',
          fillOpacity: 0.9,
          strokeEnabled: false,
          blendMode: BlendModeType.screen,
        ),
      ),
      PolygonObject(
        id: uid('obj'),
        name: 'Accent Star',
        layerId: layerArt,
        visible: true,
        locked: false,
        style: defaultStyle.copyWith(
          fillColor: '#FDE047',
          fillOpacity: 0.95,
          strokeEnabled: false,
        ),
        cx: 585,
        cy: 260,
        radius: 56,
        innerRadius: 22,
        sides: 4,
        isStar: true,
        rotation: 12,
      ),
      _text(
        layerId: layerType,
        name: 'Headline',
        x: 112,
        y: 770,
        width: 560,
        height: 180,
        content: 'FORM & MOTION',
        fontFamily: 'Oswald',
        fontSize: 74,
        fontWeight: '700',
        lineHeight: 1.08,
        letterSpacing: 2,
        padding: 8,
        fillColor: '#F8FAFC',
      ),
      _text(
        layerId: layerType,
        name: 'Subtitle',
        x: 116,
        y: 880,
        width: 520,
        height: 90,
        textMode: TextMode.frame,
        content: 'VECTOR EXHIBITION EDITION  ·  STUDIO SERIES',
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 20,
        fontWeight: '500',
        lineHeight: 1.4,
        letterSpacing: 2.5,
        padding: 8,
        frameRadius: 8,
        fillColor: '#94A3B8',
      ),
    ],
  );
}

VectorDocument _socialSquareTemplate() {
  final layerBg = uid('layer');
  final layerContent = uid('layer');
  final grad = createDefaultGradient('#4F7DF3').copyWith(
    angle: 45,
    stops: [
      GradientStop(id: uid('stop'), offset: 0, color: '#0F172A', opacity: 1),
      GradientStop(id: uid('stop'), offset: 0.65, color: '#1E293B', opacity: 1),
      GradientStop(id: uid('stop'), offset: 1, color: '#312E81', opacity: 1),
    ],
  );

  return VectorDocument(
    id: uid('doc'),
    name: 'Social Launch Card',
    artboard: const Artboard(
      width: 1080,
      height: 1080,
      backgroundColor: '#0B1120',
      transparentBackground: false,
    ),
    layers: [
      Layer(id: layerBg, name: 'Backdrop'),
      Layer(id: layerContent, name: 'Card & Copy'),
    ],
    objects: [
      _rect(
        layerId: layerBg,
        name: 'Canvas Gradient',
        x: 60,
        y: 60,
        width: 960,
        height: 960,
        rx: 48,
        style: defaultStyle.copyWith(
          fillType: FillType.linear,
          fillGradient: grad,
          fillOpacity: 1,
          strokeEnabled: true,
          strokeColor: '#334155',
          strokeWidth: 2,
          strokeOpacity: 0.8,
        ),
      ),
      _ellipse(
        layerId: layerBg,
        name: 'Glow Accent',
        cx: 790,
        cy: 290,
        rx: 210,
        ry: 210,
        style: defaultStyle.copyWith(
          fillColor: '#4F7DF3',
          fillOpacity: 0.35,
          strokeEnabled: true,
          strokeColor: '#7DA2FF',
          strokeWidth: 2,
          strokeOpacity: 0.5,
        ),
      ),
      PolygonObject(
        id: uid('obj'),
        name: 'Hexagon Mark',
        layerId: layerContent,
        visible: true,
        locked: false,
        style: defaultStyle.copyWith(
          fillColor: '#38BDF8',
          fillOpacity: 0.9,
          strokeEnabled: false,
        ),
        cx: 220,
        cy: 240,
        radius: 68,
        innerRadius: 34,
        sides: 6,
        isStar: false,
        rotation: 15,
      ),
      _text(
        layerId: layerContent,
        name: 'Main Headline',
        x: 140,
        y: 440,
        width: 800,
        height: 280,
        textMode: TextMode.frame,
        content: 'Design crisp vector systems faster.',
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 78,
        fontWeight: '700',
        lineHeight: 1.16,
        letterSpacing: -1,
        padding: 12,
        frameRadius: 16,
        fillColor: '#FFFFFF',
      ),
      _rect(
        layerId: layerContent,
        name: 'Action Pill',
        x: 152,
        y: 780,
        width: 280,
        height: 76,
        rx: 20,
        style: defaultStyle.copyWith(
          fillColor: '#4F7DF3',
          fillOpacity: 1,
          strokeEnabled: false,
        ),
      ),
      _text(
        layerId: layerContent,
        name: 'Action Label',
        x: 208,
        y: 800,
        width: 180,
        height: 40,
        content: 'Explore Now',
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 28,
        fontWeight: '600',
        lineHeight: 1.2,
        fillColor: '#FFFFFF',
      ),
    ],
  );
}

VectorDocument _mobileWireframeTemplate() {
  final layerFrame = uid('layer');
  final layerUi = uid('layer');
  return VectorDocument(
    id: uid('doc'),
    name: 'Mobile App Screen',
    artboard: const Artboard(
      width: 430,
      height: 932,
      backgroundColor: '#F8FAFC',
      transparentBackground: false,
    ),
    layers: [
      Layer(id: layerFrame, name: 'Cards & Containers'),
      Layer(id: layerUi, name: 'UI Elements'),
    ],
    objects: [
      _rect(
        layerId: layerFrame,
        name: 'Hero Card',
        x: 28,
        y: 112,
        width: 374,
        height: 220,
        rx: 28,
        style: defaultStyle.copyWith(
          fillColor: '#1E293B',
          fillOpacity: 1,
          strokeEnabled: false,
        ),
      ),
      _rect(
        layerId: layerFrame,
        name: 'Stat Card Left',
        x: 28,
        y: 356,
        width: 177,
        height: 150,
        rx: 22,
        style: defaultStyle.copyWith(
          fillColor: '#FFFFFF',
          fillOpacity: 1,
          strokeEnabled: true,
          strokeColor: '#E2E8F0',
          strokeWidth: 2,
          strokeOpacity: 1,
        ),
      ),
      _rect(
        layerId: layerFrame,
        name: 'Stat Card Right',
        x: 225,
        y: 356,
        width: 177,
        height: 150,
        rx: 22,
        style: defaultStyle.copyWith(
          fillColor: '#FFFFFF',
          fillOpacity: 1,
          strokeEnabled: true,
          strokeColor: '#E2E8F0',
          strokeWidth: 2,
          strokeOpacity: 1,
        ),
      ),
      _rect(
        layerId: layerFrame,
        name: 'List Sheet',
        x: 28,
        y: 530,
        width: 374,
        height: 280,
        rx: 24,
        style: defaultStyle.copyWith(
          fillColor: '#FFFFFF',
          fillOpacity: 1,
          strokeEnabled: true,
          strokeColor: '#E2E8F0',
          strokeWidth: 2,
          strokeOpacity: 1,
        ),
      ),
      _text(
        layerId: layerUi,
        name: 'Screen Header',
        x: 30,
        y: 44,
        width: 240,
        height: 44,
        content: 'Overview',
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 30,
        fontWeight: '700',
        lineHeight: 1.2,
        letterSpacing: -0.5,
        fillColor: '#0F172A',
      ),
      _text(
        layerId: layerUi,
        name: 'Hero Title',
        x: 54,
        y: 150,
        width: 260,
        height: 80,
        content: 'Active Sprint',
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 28,
        fontWeight: '600',
        fillColor: '#FFFFFF',
      ),
      _ellipse(
        layerId: layerUi,
        name: 'Progress Ring',
        cx: 332,
        cy: 222,
        rx: 42,
        ry: 42,
        style: defaultStyle.copyWith(
          fillEnabled: false,
          strokeEnabled: true,
          strokeColor: '#4F7DF3',
          strokeWidth: 10,
        ),
      ),
    ],
  );
}

VectorDocument _widescreenSlideTemplate() {
  final layerBg = uid('layer');
  final layerFg = uid('layer');
  return VectorDocument(
    id: uid('doc'),
    name: 'Keynote Slide 16:9',
    artboard: const Artboard(
      width: 1920,
      height: 1080,
      backgroundColor: '#111827',
      transparentBackground: false,
    ),
    layers: [
      Layer(id: layerBg, name: 'Background Shapes'),
      Layer(id: layerFg, name: 'Title & Visuals'),
    ],
    objects: [
      _ellipse(
        layerId: layerBg,
        name: 'Accent Arc',
        cx: 1540,
        cy: 540,
        rx: 440,
        ry: 440,
        style: defaultStyle.copyWith(
          fillColor: '#4F7DF3',
          fillOpacity: 0.16,
          strokeEnabled: true,
          strokeColor: '#4F7DF3',
          strokeWidth: 3,
          strokeOpacity: 0.5,
        ),
      ),
      _ellipse(
        layerId: layerBg,
        name: 'Inner Ring',
        cx: 1540,
        cy: 540,
        rx: 270,
        ry: 270,
        style: defaultStyle.copyWith(
          fillColor: '#10B981',
          fillOpacity: 0.2,
          strokeEnabled: true,
          strokeColor: '#34D399',
          strokeWidth: 2,
          strokeOpacity: 0.7,
        ),
      ),
      _text(
        layerId: layerFg,
        name: 'Slide Headline',
        textMode: TextMode.frame,
        x: 150,
        y: 340,
        width: 960,
        height: 260,
        content: 'Quarterly Product Architecture',
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 96,
        fontWeight: '700',
        lineHeight: 1.12,
        letterSpacing: -2,
        padding: 12,
        frameRadius: 12,
        fillColor: '#F8FAFC',
      ),
      _text(
        layerId: layerFg,
        name: 'Slide Subtitle',
        x: 162,
        y: 635,
        width: 680,
        height: 54,
        content: 'Interactive Systems & Visual Identity',
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 34,
        fontWeight: '400',
        lineHeight: 1.3,
        fillColor: '#94A3B8',
      ),
    ],
  );
}

VectorDocument _logoBadgeTemplate() {
  final layerMark = uid('layer');
  return VectorDocument(
    id: uid('doc'),
    name: 'Geometric Brand Emblem',
    artboard: const Artboard(
      width: 1080,
      height: 1080,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    ),
    layers: [Layer(id: layerMark, name: 'Emblem Geometry')],
    objects: [
      _ellipse(
        layerId: layerMark,
        name: 'Outer Crest',
        cx: 540,
        cy: 540,
        rx: 320,
        ry: 320,
        style: defaultStyle.copyWith(
          fillColor: '#0F172A',
          fillOpacity: 1,
          strokeEnabled: false,
        ),
      ),
      _ellipse(
        layerId: layerMark,
        name: 'Inner Ring',
        cx: 540,
        cy: 540,
        rx: 256,
        ry: 256,
        style: defaultStyle.copyWith(
          fillEnabled: false,
          strokeEnabled: true,
          strokeColor: '#4F7DF3',
          strokeWidth: 10,
        ),
      ),
      PolygonObject(
        id: uid('obj'),
        name: 'Center Compass',
        layerId: layerMark,
        visible: true,
        locked: false,
        style: defaultStyle.copyWith(
          fillColor: '#FFFFFF',
          fillOpacity: 1,
          strokeEnabled: false,
        ),
        cx: 540,
        cy: 540,
        radius: 170,
        innerRadius: 68,
        sides: 4,
        isStar: true,
      ),
    ],
  );
}

final List<ProjectTemplate> projectTemplates = [
  ProjectTemplate(
    id: 'solstice-horizon',
    title: 'Solstice Horizon',
    category: TemplateCategory.illustration,
    categoryLabel: 'Illustration',
    description: 'Layered landscape with bezier waves, glowing sun, and blend modes.',
    width: 1080,
    height: 760,
    createDocument: createSampleDocument,
  ),
  ProjectTemplate(
    id: 'bauhaus-poster',
    title: 'Bauhaus Poster',
    category: TemplateCategory.social,
    categoryLabel: 'Poster & Print',
    description: 'Vertical print composition pairing linear gradients with display type.',
    width: 800,
    height: 1120,
    createDocument: _editorialPosterTemplate,
  ),
  ProjectTemplate(
    id: 'social-launch',
    title: 'Social Launch Card',
    category: TemplateCategory.social,
    categoryLabel: 'Social Square',
    description: 'High-contrast 1:1 launch card ready for typography and brand swaps.',
    width: 1080,
    height: 1080,
    createDocument: _socialSquareTemplate,
  ),
  ProjectTemplate(
    id: 'geometric-emblem',
    title: 'Brand Emblem',
    category: TemplateCategory.illustration,
    categoryLabel: 'Logo & Mark',
    description: 'Symmetrical badge starter for marks, crests, and icons.',
    width: 1080,
    height: 1080,
    createDocument: _logoBadgeTemplate,
  ),
  ProjectTemplate(
    id: 'mobile-screen',
    title: 'Mobile App Screen',
    category: TemplateCategory.ui,
    categoryLabel: 'UI Wireframe',
    description: 'Smartphone viewport with cards, typography, and ring indicator.',
    width: 430,
    height: 932,
    createDocument: _mobileWireframeTemplate,
  ),
  ProjectTemplate(
    id: 'keynote-slide',
    title: 'Keynote Slide',
    category: TemplateCategory.ui,
    categoryLabel: 'Presentation',
    description: 'Widescreen 16:9 presentation layout with geometric backdrop.',
    width: 1920,
    height: 1080,
    createDocument: _widescreenSlideTemplate,
  ),
  ProjectTemplate(
    id: 'blank-landscape',
    title: 'Blank Landscape',
    category: TemplateCategory.illustration,
    categoryLabel: 'Blank Preset',
    description: 'Clean white tablet canvas ready for freeform illustration.',
    width: 1280,
    height: 800,
    createDocument: () {
      final doc = createBlankDocument(1280, 800);
      return doc.copyWith(name: 'Landscape Canvas');
    },
  ),
  ProjectTemplate(
    id: 'blank-square',
    title: 'Blank Square',
    category: TemplateCategory.social,
    categoryLabel: 'Blank Preset',
    description: 'Clean 1080×1080 artboard for icons, badges, or social posts.',
    width: 1080,
    height: 1080,
    createDocument: () {
      final doc = createBlankDocument(1080, 1080);
      return doc.copyWith(name: 'Square Canvas');
    },
  ),
];

class CustomSizePreset {
  const CustomSizePreset(this.label, this.width, this.height);

  final String label;
  final double width;
  final double height;
}

const customSizePresets = [
  CustomSizePreset('Tablet Landscape', 1280, 800),
  CustomSizePreset('Tablet Portrait', 800, 1280),
  CustomSizePreset('Studio Standard', 1080, 760),
  CustomSizePreset('Square', 1080, 1080),
  CustomSizePreset('Mobile Screen', 430, 932),
  CustomSizePreset('HD', 1280, 720),
  CustomSizePreset('FHD', 1920, 1080),
  CustomSizePreset('2K', 2560, 1440),
  CustomSizePreset('4K', 3840, 2160),
  CustomSizePreset('8K', 7680, 4320),
];

class PaperSizePreset {
  const PaperSizePreset(this.label, this.widthMm, this.heightMm);

  final String label;
  final double widthMm;
  final double heightMm;
}

/// Common paper sizes stored in millimetres; converted to the active unit.
const paperSizePresets = [
  PaperSizePreset('A4', 210, 297),
  PaperSizePreset('A3', 297, 420),
  PaperSizePreset('A5', 148, 210),
  PaperSizePreset('B5', 176, 250),
  PaperSizePreset('Letter', 215.9, 279.4),
  PaperSizePreset('Legal', 215.9, 355.6),
  PaperSizePreset('A6', 105, 148),
  PaperSizePreset('Tabloid', 279.4, 431.8),
];
