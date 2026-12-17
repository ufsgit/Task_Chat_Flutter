import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Instant pointer-down scale feedback following Apple's "kill latency" rule.
/// Uses [Listener] so it never interferes with child tap or scroll gestures.
class ApplePressScale extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  final bool enabled;

  const ApplePressScale({
    super.key,
    required this.child,
    this.pressedScale = 0.97,
    this.enabled = true,
  });

  @override
  State<ApplePressScale> createState() => _ApplePressScaleState();
}

class _ApplePressScaleState extends State<ApplePressScale> {
  bool _isPressed = false;
  Offset? _downPosition;

  void _setPressed(bool value) {
    if (!widget.enabled || _isPressed == value) return;
    setState(() {
      _isPressed = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        _downPosition = event.position;
        _setPressed(true);
      },
      onPointerMove: (event) {
        if (!_isPressed || _downPosition == null) return;
        if ((event.position - _downPosition!).distance > kTouchSlop) {
          _downPosition = null;
          _setPressed(false);
        }
      },
      onPointerUp: (_) {
        _downPosition = null;
        _setPressed(false);
      },
      onPointerCancel: (_) {
        _downPosition = null;
        _setPressed(false);
      },
      child: AnimatedScale(
        scale: (_isPressed && widget.enabled && !reduceMotion)
            ? widget.pressedScale
            : 1.0,
        duration: reduceMotion
            ? Duration.zero
            : Duration(milliseconds: _isPressed ? 80 : 200),
        curve: _isPressed ? Curves.easeOut : Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
