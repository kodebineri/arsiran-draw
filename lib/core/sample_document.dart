import '../models/vector.dart';
import 'ids.dart';
import 'renderer.dart' show createDefaultGradient;

final ObjectStyle defaultStyle = ObjectStyle(
  fillEnabled: true,
  fillType: FillType.solid,
  fillColor: '#4F7DF3',
  fillOpacity: 0.9,
  fillGradient: createDefaultGradient('#4F7DF3'),
  strokeEnabled: true,
  strokeColor: '#0F172A',
  strokeWidth: 3,
  strokeOpacity: 1,
  strokeCap: StrokeCapType.round,
  strokeJoin: StrokeJoinType.round,
  strokeDash: StrokeDashType.solid,
  opacity: 1,
  blendMode: BlendModeType.normal,
);

VectorDocument createBlankDocument([double width = 1080, double height = 760]) {
  final layerId = uid('layer');
  return VectorDocument(
    id: uid('doc'),
    name: 'Untitled Artwork',
    artboard: Artboard(
      width: width,
      height: height,
      backgroundColor: '#FFFFFF',
      transparentBackground: false,
    ),
    layers: [
      Layer(id: layerId, name: 'Layer 1'),
    ],
    objects: const [],
  );
}

AnchorNode _node(String id, double x, double y, {Point? inH, Point? outH, NodeHandleMode? mode}) =>
    AnchorNode(
      id: id,
      x: x,
      y: y,
      inHandle: inH,
      outHandle: outH,
      mode: mode ?? NodeHandleMode.corner,
    );

VectorDocument createSampleDocument() {
  final layerBg = uid('layer');
  final layerCurves = uid('layer');
  final layerAccents = uid('layer');

  return VectorDocument(
    id: uid('doc'),
    name: 'Solstice Horizon',
    artboard: const Artboard(
      width: 1080,
      height: 760,
      backgroundColor: '#F8FAFC',
      transparentBackground: false,
    ),
    layers: [
      Layer(id: layerBg, name: 'Backdrop & Sun'),
      Layer(id: layerCurves, name: 'Bezier Hills'),
      Layer(
        id: layerAccents,
        name: 'Translucent Geometry',
        opacity: 0.95,
      ),
    ],
    objects: [
      RectObject(
        id: uid('obj'),
        name: 'Sky Frame',
        layerId: layerBg,
        visible: true,
        locked: false,
        style: defaultStyle.copyWith(
          fillColor: '#0F172A',
          fillOpacity: 1,
          strokeEnabled: false,
        ),
        x: 90,
        y: 70,
        width: 900,
        height: 620,
        rx: 32,
      ),
      EllipseObject(
        id: uid('obj'),
        name: 'Solar Halo',
        layerId: layerBg,
        visible: true,
        locked: false,
        style: defaultStyle.copyWith(
          fillColor: '#F59E0B',
          fillOpacity: 0.22,
          strokeEnabled: false,
          opacity: 1,
        ),
        cx: 650,
        cy: 270,
        rx: 145,
        ry: 145,
      ),
      EllipseObject(
        id: uid('obj'),
        name: 'Solar Core',
        layerId: layerBg,
        visible: true,
        locked: false,
        style: defaultStyle.copyWith(
          fillColor: '#F97316',
          fillOpacity: 0.92,
          strokeEnabled: false,
        ),
        cx: 650,
        cy: 270,
        rx: 84,
        ry: 84,
      ),
      PathObject(
        id: uid('obj'),
        name: 'Distant Ridge Curve',
        layerId: layerCurves,
        visible: true,
        locked: false,
        closed: true,
        style: defaultStyle.copyWith(
          fillColor: '#2563EB',
          fillOpacity: 0.72,
          strokeEnabled: true,
          strokeColor: '#93C5FD',
          strokeWidth: 2,
          strokeOpacity: 0.5,
        ),
        nodes: [
          _node(uid('n'), 90, 470, outH: const Point(140, -90)),
          _node(uid('n'), 430, 375,
              inH: const Point(-110, -35),
              outH: const Point(130, 40),
              mode: NodeHandleMode.smooth),
          _node(uid('n'), 760, 420,
              inH: const Point(-95, 25),
              outH: const Point(110, -30),
              mode: NodeHandleMode.smooth),
          _node(uid('n'), 990, 390, inH: const Point(-70, 35)),
          _node(uid('n'), 990, 690),
          _node(uid('n'), 90, 690),
        ],
      ),
      PathObject(
        id: uid('obj'),
        name: 'Foreground Wave',
        layerId: layerCurves,
        visible: true,
        locked: false,
        closed: true,
        style: defaultStyle.copyWith(
          fillColor: '#1E3A8A',
          fillOpacity: 0.85,
          strokeEnabled: true,
          strokeColor: '#60A5FA',
          strokeWidth: 2.5,
          strokeOpacity: 0.45,
        ),
        nodes: [
          _node(uid('n'), 90, 540, outH: const Point(160, 70)),
          _node(uid('n'), 520, 515,
              inH: const Point(-140, 45),
              outH: const Point(150, -50),
              mode: NodeHandleMode.smooth),
          _node(uid('n'), 990, 510, inH: const Point(-120, -40)),
          _node(uid('n'), 990, 690),
          _node(uid('n'), 90, 690),
        ],
      ),
      PathObject(
        id: uid('obj'),
        name: 'Orbital Ribbon',
        layerId: layerAccents,
        visible: true,
        locked: false,
        closed: false,
        style: defaultStyle.copyWith(
          fillEnabled: false,
          strokeEnabled: true,
          strokeColor: '#38BDF8',
          strokeWidth: 6,
          strokeOpacity: 0.85,
        ),
        nodes: [
          _node(uid('n'), 210, 270, outH: const Point(85, -110)),
          _node(uid('n'), 515, 185,
              inH: const Point(-95, -25),
              outH: const Point(110, 30),
              mode: NodeHandleMode.smooth),
          _node(uid('n'), 845, 245, inH: const Point(-80, 75)),
        ],
      ),
      PolygonObject(
        id: uid('obj'),
        name: 'North Star',
        layerId: layerAccents,
        visible: true,
        locked: false,
        style: defaultStyle.copyWith(
          fillColor: '#FDE047',
          fillOpacity: 0.9,
          strokeEnabled: false,
        ),
        cx: 310,
        cy: 210,
        radius: 36,
        innerRadius: 13,
        sides: 4,
        isStar: true,
      ),
      EllipseObject(
        id: uid('obj'),
        name: 'Glass Prism Orb',
        layerId: layerAccents,
        visible: true,
        locked: false,
        style: defaultStyle.copyWith(
          fillColor: '#EC4899',
          fillOpacity: 0.35,
          strokeEnabled: true,
          strokeColor: '#F9A8D4',
          strokeWidth: 2,
          strokeOpacity: 0.7,
          blendMode: BlendModeType.screen,
        ),
        cx: 410,
        cy: 430,
        rx: 72,
        ry: 72,
      ),
    ],
  );
}
