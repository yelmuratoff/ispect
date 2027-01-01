import 'dart:async';

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/features/bug_report/controllers/bug_report_controller.dart';
import 'package:ispect/src/features/bug_report/presentation/widgets/bug_report_field.dart';
import 'package:material_ui/material_ui.dart';

/// The fields that the app adds to the form.
class BugReportCustomFields extends StatefulWidget {
  const BugReportCustomFields({required this.controller, super.key});

  final BugReportController controller;

  @override
  State<BugReportCustomFields> createState() => BugReportCustomFieldsState();
}

class BugReportCustomFieldsState extends State<BugReportCustomFields> {
  final _texts = <String, TextEditingController>{};
  final _focusNodes = <String, FocusNode>{};
  final _keys = <String, GlobalKey>{};

  @override
  void dispose() {
    for (final text in _texts.values) {
      text.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// Scrolls to the first field without the value it needs.
  void showMissing() {
    final controller = widget.controller;
    for (final field in controller.customFields) {
      if (!controller.isMissing(field)) continue;
      final focusNode = _focusNodes[field.id];
      focusNode == null
          ? FocusScope.of(context).unfocus()
          : focusNode.requestFocus();
      if (_keys[field.id]?.currentContext case final fieldContext?) {
        unawaited(Scrollable.ensureVisible(fieldContext));
      }
      return;
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final field in widget.controller.customFields) ...[
        KeyedSubtree(
          key: _keys.putIfAbsent(field.id, GlobalKey.new),
          child: switch (field) {
            ISpectReportText() => _TextField(
              controller: widget.controller,
              field: field,
              text: _texts.putIfAbsent(
                field.id,
                () => TextEditingController(
                  text: widget.controller.fieldValue(field),
                ),
              ),
              focusNode: _focusNodes.putIfAbsent(field.id, FocusNode.new),
            ),
            ISpectReportChoice() => _ChoiceField(
              controller: widget.controller,
              field: field,
            ),
          },
        ),
        const Gap(16),
      ],
    ],
  );
}

String _identifierOf(ISpectReportField field) =>
    'ispect-bug-report-field-${field.id}';

class _TextField extends StatelessWidget {
  const _TextField({
    required this.controller,
    required this.field,
    required this.text,
    required this.focusNode,
  });

  final BugReportController controller;
  final ISpectReportText field;
  final TextEditingController text;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    return BugReportField(
      identifier: _identifierOf(field),
      label: field.label,
      controller: text,
      focusNode: focusNode,
      readOnly: controller.isSending,
      isSingleLine: true,
      hintText: field.hint,
      helperText: field.isRequired ? null : l10n.bugReportOptional,
      errorText: controller.isMissing(field)
          ? l10n.bugReportFieldRequired
          : null,
      onChanged: (value) => controller.setFieldValue(field, value),
    );
  }
}

class _ChoiceField extends StatelessWidget {
  const _ChoiceField({required this.controller, required this.field});

  final BugReportController controller;
  final ISpectReportChoice field;

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final identifier = _identifierOf(field);
    final selected = controller.fieldValue(field);
    final isMissing = controller.isMissing(field);
    return Semantics(
      identifier: identifier,
      container: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BugReportFieldLabel(field.label),
          const Gap(8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (index, option) in field.options.indexed)
                Semantics(
                  identifier: '$identifier-$index',
                  child: ChoiceChip(
                    label: Text(option),
                    selected: option == selected,
                    materialTapTargetSize: context.ispectTapTargetSize,
                    onSelected: controller.isSending
                        ? null
                        : (isSelected) => controller.setFieldValue(
                            field,
                            isSelected ? option : '',
                          ),
                  ),
                ),
            ],
          ),
          if (isMissing || !field.isRequired)
            Semantics(
              liveRegion: isMissing,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text(
                  isMissing
                      ? l10n.bugReportFieldRequired
                      : l10n.bugReportOptional,
                  style: context.appTheme.textTheme.bodySmall?.copyWith(
                    color: isMissing
                        ? context.appTheme.colorScheme.error
                        : context.ispectMutedColor,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
