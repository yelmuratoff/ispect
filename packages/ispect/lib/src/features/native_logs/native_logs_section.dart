import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/features/native_logs/native_logs_controller.dart';
import 'package:ispect/src/features/network_rules/presentation/widgets/network_rule_switch.dart';
import 'package:material_ui/material_ui.dart';

/// The switch of native logs and the action that reads the system log.
class NativeLogsSection extends StatefulWidget {
  const NativeLogsSection({required this.source, super.key});

  final NativeLogSource source;

  @override
  State<NativeLogsSection> createState() => _NativeLogsSectionState();
}

class _NativeLogsSectionState extends State<NativeLogsSection>
    with AutomaticKeepAliveClientMixin {
  late NativeLogsController _controller = NativeLogsController(widget.source);

  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(NativeLogsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.source, widget.source)) return;
    _controller.dispose();
    _controller = NativeLogsController(widget.source);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final l10n = context.ispectL10n;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NetworkRuleSwitch(
              identifier: 'ispect-tools-native-logs',
              title: l10n.nativeLogs,
              subtitle: l10n.nativeLogsDesc,
              value: _controller.isCapturing,
              onChanged: (on) => _controller.setCapture(enabled: on),
            ),
            if (_controller.hasCaptureFailed) ...[
              const Gap(4),
              Semantics(
                liveRegion: true,
                child: Text(
                  l10n.nativeLogsStartFailed,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ],
            if (_controller.canReadSystemLog) ...[
              const Gap(8),
              _ReadSystemLogRow(controller: _controller),
            ],
          ],
        );
      },
    );
  }
}

class _ReadSystemLogRow extends StatelessWidget {
  const _ReadSystemLogRow({required this.controller});

  final NativeLogsController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final count = controller.readCount;
    final status = controller.hasReadFailed
        ? l10n.systemLogReadFailed
        : count == null
        ? null
        : l10n.systemLogAdded(count);
    return ISpectBorderedSurface(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          identifier: 'ispect-tools-read-system-log',
          button: true,
          child: ListTile(
            leading: const Icon(Icons.manage_search_rounded),
            title: Text(l10n.readSystemLog),
            subtitle: status == null
                ? null
                : Semantics(liveRegion: true, child: Text(status)),
            trailing: controller.isReading
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
            onTap: controller.isReading ? null : controller.readSystemLog,
          ),
        ),
      ),
    );
  }
}
