import 'package:ispect/ispect.dart';
import 'package:ispect_layout/ispect_layout.dart';
import 'package:material_ui/material_ui.dart';

import 'production_safety_diagnostics.dart' show exerciseDiagnosticsApis;

void main() {
  exerciseDiagnosticsApis();
  ISpect.run(
    () => runApp(const _ProductionSafetyProbe()),
  );
}

final class _ProductionSafetyProbe extends StatelessWidget {
  const _ProductionSafetyProbe();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: const SizedBox.shrink(),
      builder: (context, child) {
        final app = child ?? const SizedBox.shrink();
        final diagnostics = ISpectBuilder.wrap(
          options: ISpectOptions(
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
