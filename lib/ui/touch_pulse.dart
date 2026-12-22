import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

const double kTouchPulseDiameter = 68;

/// A looping touch-location indicator shown while a press-and-hold gesture is
/// being recognized (long-press context menu or hold-to-drag in the layers view).
class TouchPulseIndicator extends StatefulWidget {
  const TouchPulseIndicator({
    super.key,
    this.diameter = kTouchPulseDiameter,
  });

  final double diameter;

  @override
  State<TouchPulseIndicator> createState() => _TouchPulseIndicatorState();
}

class _TouchPulseIndicatorState extends State<TouchPulseIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: widget.diameter,
        height: widget.diameter,
        child: CustomPaint(painter: _TouchPulsePainter(_controller)),
      ),
    );
  }
}

class _TouchPulsePainter extends CustomPainter {
  _TouchPulsePainter(this.animation) : super(repaint: animation);

  final Animation<double> animation;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = size.shortestSide / 2;
    final t = animation.value;

    // Soft touch halo.
    canvas.drawCircle(
      center,
      maxRadius,
      Paint()..color = ArsiranPalette.adapt(Color(0x1F4F7DF3)),
    );

    // Two staggered expanding rings.
    for (var i = 0; i < 2; i++) {
      final phase = (t + i * 0.5) % 1.0;
      final radius = 6 + phase * (maxRadius - 6);
      final opacity = (1.0 - phase).clamp(0.0, 1.0);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = Color.fromARGB(
            (opacity * 220).round(),
            125,
            162,
            255,
          ),
      );
    }

    // Finger anchor dot.
    canvas.drawCircle(
      center,
      15,
      Paint()..color = ArsiranPalette.adapt(Color(0x334F7DF3)),
    );
    canvas.drawCircle(
      center,
      7,
      Paint()..color = ArsiranPalette.adapt(Color(0xFF7DA2FF)),
    );
    canvas.drawCircle(
      center,
      7,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = ArsiranPalette.adapt(Color(0xCCFFFFFF)),
    );
  }

  @override
  bool shouldRepaint(_TouchPulsePainter oldDelegate) => false;
}
