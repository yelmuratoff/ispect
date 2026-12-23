import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/squircle.dart';
import 'package:ispect/src/common/widgets/bottom_sheet_header.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_alert_dialog.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_input.dart';
import 'package:ispect/src/core/res/constants/ispect_constants.dart';
import 'package:material_ui/material_ui.dart';

String formatCount(int value) {
  if (value >= 1000 && value % 1000 == 0) return '${value ~/ 1000}k';
  return value.toString();
}

class LimitTile extends StatelessWidget {
  const LimitTile({
    required this.label,
    required this.description,
    required this.icon,
    required this.value,
    required this.options,
    required this.formatter,
    required this.onChanged,
    super.key,
  });

  final String label;
  final String description;
  final IconData icon;
  final int value;
  final List<int> options;
  final String Function(int value) formatter;
  final ValueChanged<int> onChanged;

  Future<void> _openEditor(BuildContext context) async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _LimitEditorDialog(
        label: label,
        description: description,
        icon: icon,
        value: value,
        presets: options,
        formatter: formatter,
      ),
    );
    if (result != null && result != value) onChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = context.ispectPrimaryColor;
    final textColor = context.appTheme.textColor;

    return ISpectBorderedSurface(
      onTap: () => _openEditor(context),
      semanticsLabel: [label, formatter(value), description].join(', '),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: primaryColor),
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: context.appTheme.textTheme.labelLarge?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  description,
                  style: context.appTheme.textTheme.bodySmall?.copyWith(
                    color: textColor.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: ISpectSquircle.decoration(
              color: primaryColor.withValues(alpha: 0.1),
              radius: ISpectConstants.standardBorderRadius,
              side: BorderSide(color: primaryColor.withValues(alpha: 0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  formatter(value),
                  style: context.appTheme.textTheme.labelMedium?.copyWith(
                    color: primaryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Gap(4),
                Icon(Icons.edit_rounded, size: 14, color: primaryColor),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LimitEditorDialog extends StatefulWidget {
  const _LimitEditorDialog({
    required this.label,
    required this.description,
    required this.icon,
    required this.value,
    required this.presets,
    required this.formatter,
  });

  final String label;
  final String description;
  final IconData icon;
  final int value;
  final List<int> presets;
  final String Function(int value) formatter;

  @override
  State<_LimitEditorDialog> createState() => _LimitEditorDialogState();
}

class _LimitEditorDialogState extends State<_LimitEditorDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value.toString(),
  );
  bool _hasInvalidValue = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectPreset(int preset) {
    _controller.text = preset.toString();
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
    setState(() => _hasInvalidValue = false);
  }

  void _submit() {
    final raw = _controller.text.trim();
    final parsed = int.tryParse(raw);
    if (parsed == null || parsed < 0) {
      setState(() => _hasInvalidValue = true);
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    return ISpectAlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      actionsPadding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      title: ISpectDialogHeader(
        title: widget.label,
        subtitle: widget.description,
        icon: widget.icon,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ISpectTextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            hintText: l10n.limitZeroDisables,
            errorText: _hasInvalidValue ? l10n.limitInvalidValue : null,
            onSubmitted: (_) => _submit(),
          ),
          const Gap(12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in widget.presets)
                _PresetChip(
                  label: widget.formatter(preset),
                  selected: preset == int.tryParse(_controller.text.trim()),
                  onTap: () => _selectPreset(preset),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(l10n.apply)),
      ],
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primaryColor = context.ispectPrimaryColor;
    return ISpectBorderedSurface(
      onTap: onTap,
      semanticsLabel: label,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      backgroundColor: selected ? primaryColor.withValues(alpha: 0.12) : null,
      borderColor: selected ? primaryColor.withValues(alpha: 0.35) : null,
      child: Text(
        label,
        style: context.appTheme.textTheme.labelMedium?.copyWith(
          color: selected ? primaryColor : context.appTheme.textColor,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
