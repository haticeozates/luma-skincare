import 'package:flutter/material.dart';

/// Builder for sheets and dialogs that own text controllers. The controllers are
/// disposed only when the route's widgets leave the tree, i.e. after the closing
/// animation — disposing when the route's future completes is too early.
WidgetBuilder disposingBuilder(
  List<ChangeNotifier> owned,
  WidgetBuilder builder,
) {
  return (_) => _DisposeOnUnmount(owned: owned, builder: builder);
}

class _DisposeOnUnmount extends StatefulWidget {
  const _DisposeOnUnmount({required this.owned, required this.builder});

  final List<ChangeNotifier> owned;
  final WidgetBuilder builder;

  @override
  State<_DisposeOnUnmount> createState() => _DisposeOnUnmountState();
}

class _DisposeOnUnmountState extends State<_DisposeOnUnmount> {
  @override
  void dispose() {
    for (final item in widget.owned) {
      item.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
