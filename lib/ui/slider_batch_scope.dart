import 'package:material_ui/material_ui.dart';
import 'app_palette.dart';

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

/// A numeric readout next to a slider that can be tapped to type an exact
/// value. The parent receives the raw submitted text so it can parse units.
class EditableValueText extends StatefulWidget {
  const EditableValueText({
    super.key,
    required this.display,
    required this.onSubmitted,
    this.displayKey,
    this.inputKey,
    this.textStyle,
  });

  final String display;
  final ValueChanged<String> onSubmitted;
  final Key? displayKey;
  final Key? inputKey;
  final TextStyle? textStyle;

  @override
  State<EditableValueText> createState() => _EditableValueTextState();
}

class _EditableValueTextState extends State<EditableValueText> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _editing = false;

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _startEditing() {
    _controller.text = widget.display;
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
    setState(() => _editing = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing) _focusNode.requestFocus();
    });
  }

  void _commit() {
    if (!_editing) return;
    final text = _controller.text.trim();
    setState(() => _editing = false);
    widget.onSubmitted(text);
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = widget.textStyle ??
        TextStyle(
          fontSize: 12,
          color: ArsiranPalette.primaryText,
          fontFamily: 'JetBrains Mono',
        );
    if (_editing) {
      return SizedBox(
        width: 92,
        height: 28,
        child: TextField(
          key: widget.inputKey ?? const ValueKey('slider-value-input'),
          controller: _controller,
          focusNode: _focusNode,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          textInputAction: TextInputAction.done,
          textAlign: TextAlign.right,
          style: baseStyle,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: ArsiranPalette.adapt(const Color(0x40000000)),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 6,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: ArsiranPalette.accent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: BorderSide(color: ArsiranPalette.accent, width: 1.5),
            ),
          ),
          onSubmitted: (_) => _commit(),
          onTapOutside: (_) => _commit(),
        ),
      );
    }
    return Tooltip(
      message: 'Click to edit value',
      child: InkWell(
        key: widget.displayKey,
        onTap: _startEditing,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(widget.display, style: baseStyle),
        ),
      ),
    );
  }
}
