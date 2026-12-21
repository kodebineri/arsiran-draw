import 'package:material_ui/material_ui.dart';

/// Provides live-drag batching hooks to sliders without threading controller
/// callbacks through every slider wrapper.
class SliderBatchScope extends InheritedWidget {
  const SliderBatchScope({
    super.key,
    required this.onStart,
    required this.onEnd,
    required super.child,
  });

  final VoidCallback onStart;
  final VoidCallback onEnd;

  static SliderBatchScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SliderBatchScope>();

  @override
  bool updateShouldNotify(covariant SliderBatchScope oldWidget) => false;
}

/// A [Slider] that keeps its own drag value so the thumb follows the pointer
/// smoothly even while the parent tree is not rebuilding, and batches undo
/// history through [SliderBatchScope].
class BatchedSlider extends StatefulWidget {
  const BatchedSlider({
    super.key,
    this.sliderKey,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onDragValueChanged,
    this.divisions,
  });

  final Key? sliderKey;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  /// Reports the live drag value so sibling labels/readouts can update without
  /// rebuilding the whole parent panel. Receives null when dragging ends.
  final ValueChanged<double?>? onDragValueChanged;
  final int? divisions;

  @override
  State<BatchedSlider> createState() => _BatchedSliderState();
}

class _BatchedSliderState extends State<BatchedSlider> {
  SliderBatchScope? _scope;
  double? _dragValue;
  bool _dragging = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = SliderBatchScope.maybeOf(context);
  }

  @override
  void dispose() {
    if (_dragging) {
      _dragging = false;
      final scope = _scope;
      WidgetsBinding.instance.addPostFrameCallback((_) => scope?.onEnd());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scope = _scope;
    final safeMax = widget.max <= widget.min ? widget.min + 0.001 : widget.max;
    final value = (_dragValue ?? widget.value).clamp(widget.min, safeMax);
    return Slider(
      key: widget.sliderKey,
      value: value,
      min: widget.min,
      max: safeMax,
      divisions: widget.divisions,
      onChangeStart: (v) {
        if (!_dragging) {
          setState(() {
            _dragging = true;
            _dragValue = v;
          });
          scope?.onStart();
        }
        widget.onDragValueChanged?.call(v);
      },
      onChanged: (v) {
        if (!_dragging) {
          setState(() {
            _dragging = true;
            _dragValue = v;
          });
          scope?.onStart();
        } else {
          setState(() => _dragValue = v);
        }
        widget.onDragValueChanged?.call(v);
        widget.onChanged(v);
      },
      onChangeEnd: (v) {
        if (_dragging) {
          setState(() {
            _dragging = false;
            _dragValue = null;
          });
          widget.onDragValueChanged?.call(null);
          scope?.onEnd();
        } else {
          widget.onDragValueChanged?.call(null);
        }
      },
    );
  }
}
