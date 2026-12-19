import 'package:flutter/material.dart';

/// Android may keep the last IME inset when the activity returns without
/// its keyboard. Leave the route and editing controller in place. Ignore
/// only the old bottom inset until metrics clear or typing starts again.
class KeyboardRecovery extends StatefulWidget {
  const KeyboardRecovery({super.key, required this.child});
  final Widget child;

  @override
  State<KeyboardRecovery> createState() => _KeyboardRecoveryState();
}

class _KeyboardRecoveryState extends State<KeyboardRecovery>
    with WidgetsBindingObserver {
  bool _stale = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeListener(_focusChanged);
    super.dispose();
  }

  bool get _editing {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx != null &&
        ctx.mounted &&
        (ctx.widget is EditableText ||
            ctx.findAncestorWidgetOfExactType<EditableText>() != null);
  }

  void _focusChanged() {
    if (_stale && _editing) _reset();
  }

  void _reset() {
    FocusManager.instance.removeListener(_focusChanged);
    setState(() => _stale = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Transient loss of focus (e.g. a keyboard picker) is not a background trip.
    if (state != AppLifecycleState.hidden &&
        state != AppLifecycleState.paused) {
      return;
    }
    if (_stale || View.of(context).viewInsets.bottom == 0 || !_editing) return;
    FocusManager.instance.primaryFocus?.unfocus();
    FocusManager.instance.addListener(_focusChanged);
    setState(() => _stale = true);
  }

  @override
  void didChangeMetrics() {
    if (_stale && View.of(context).viewInsets.bottom == 0) _reset();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Keep the subtree stable, including the Navigator and its open dialog.
    return MediaQuery(
      data: !_stale
          ? media
          : media.copyWith(
              viewInsets: media.viewInsets.copyWith(bottom: 0),
              padding: media.padding.copyWith(bottom: media.viewPadding.bottom),
            ),
      child: widget.child,
    );
  }
}
