import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:material_ui/material_ui.dart';

/// A network rule or preset with its switch and row actions.
class NetworkRuleSwitch extends StatelessWidget {
  const NetworkRuleSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
    this.identifier,
    this.subtitle,
    this.pin,
    this.onEdit,
    this.onRemove,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? identifier;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? pin;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => ISpectBorderedSurface(
    backgroundColor: context.ispectCardColor,
    padding: EdgeInsets.zero,
    child: Material(
      type: MaterialType.transparency,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              identifier: identifier,
              child: SwitchListTile(
                title: Text(title),
                subtitle: subtitle == null ? null : Text(subtitle!),
                value: value,
                onChanged: onChanged,
              ),
            ),
          ),
          if (pin != null || onEdit != null || onRemove != null)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (pin != null) pin!,
                if (onEdit != null)
                  IconButton(
                    icon: const Icon(Icons.edit_rounded),
                    tooltip: context.ispectL10n.networkRuleEdit,
                    onPressed: onEdit,
                  ),
                if (onRemove != null)
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded),
                    tooltip: context.ispectL10n.networkRuleRemove,
                    onPressed: onRemove,
                  ),
              ],
            ),
        ],
      ),
    ),
  );
}
