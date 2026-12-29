import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:ispect_native/ispect_native.dart';
import 'package:ispectify/ispectify.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final logger = ISpectLogger();
  final native = ISpectNative();
  unawaited(native.start(logger));
  runApp(LastLaunch(native: native));
}

class LastLaunch extends StatefulWidget {
  const LastLaunch({required this.native, super.key});

  final ISpectNative native;

  @override
  State<LastLaunch> createState() => _LastLaunchState();
}

class _LastLaunchState extends State<LastLaunch> {
  late final Future<LaunchEnd?> _end = widget.native.lastLaunch();

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: FutureBuilder<LaunchEnd?>(
        future: _end,
        builder: (context, snapshot) =>
            Text(snapshot.data?.kind.id ?? 'The last launch ended normally'),
      ),
    ),
  );
}
