import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect_layout/ispect_layout.dart';
import 'package:ispect_native/ispect_native.dart';
import 'package:material_ui/material_ui.dart';

import 'production_safety_diagnostics.dart' show exerciseDiagnosticsApis;

void main() {
  exerciseDiagnosticsApis();
  final native = ISpectNative();
  ISpect.run(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      unawaited(native.start(ISpect.logger));
      runApp(_ProductionSafetyProbe(native: native));
    },
  );
}

final class _ProductionSafetyProbe extends StatelessWidget {
  const _ProductionSafetyProbe({required this.native});

  final ISpectNative native;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: const SizedBox.shrink(),
      builder: (context, child) {
        final app = child ?? const SizedBox.shrink();
        final diagnostics = ISpectBuilder.wrap(
          options: ISpectOptions(
            launchEnds: native,
            nativeLogs: native,
            displayOverrides: true,
            controls: [
              ISpectToggleControl(
                id: 'release-probe',
                label: 'release-probe',
                read: () => false,
                write: (_) {},
              ),
            ],
            storages: [_ProbeStorage()],
            onOpenLink: (_) {},
          ),
          child: app,
        );
        return Inspector(
          isEnabled: true,
          child: diagnostics,
        );
      },
    );
  }
}

final class _ProbeStorage extends ISpectStorage {
  _ProbeStorage()
      : super(id: 'release-probe', name: 'release-probe', allowsChanges: true);

  final Map<String, Object> _values = {'release-probe': 1};

  @override
  Future<List<String>> keys() async => _values.keys.toList();

  @override
  Future<Object?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, Object value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}
