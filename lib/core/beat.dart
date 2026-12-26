import 'dart:async';

import 'package:flutter/widgets.dart';

import 'store.dart';

/// Rebuilds twice a second, for countdowns and "8 min left" texts.
class Beat extends StatefulWidget {
  const Beat({super.key, required this.builder});

  final Widget Function(BuildContext context, DateTime now) builder;

  @override
  State<Beat> createState() => _BeatState();
}

class _BeatState extends State<Beat> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, GryffScope.read(context).now());
}
