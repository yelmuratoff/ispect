import 'package:flutter/services.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/models/ispect_bug_report.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_input.dart';
import 'package:material_ui/material_ui.dart';

/// A multiline field whose label stays visible and wraps.
class BugReportField extends StatelessWidget {
  const BugReportField({
    required this.identifier,
    required this.label,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.readOnly,
    this.isSingleLine = false,
    this.hintText,
    this.errorText,
    super.key,
  });

  static const _maxLength = 4000;

  final String identifier;
  final String label;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final bool readOnly;
  final bool isSingleLine;
  final String? hintText;
  final String? errorText;

  @override
  Widget build(BuildContext context) => Semantics(
    identifier: identifier,
    child: MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BugReportFieldLabel(label),
          const Gap(8),
          TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            readOnly: readOnly,
            minLines: isSingleLine ? 1 : 2,
            maxLines: isSingleLine ? 1 : 5,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [
              LengthLimitingTextInputFormatter(
                isSingleLine ? ISpectBugReport.maxLineLength : _maxLength,
              ),
            ],
            decoration: ispectInputDecoration(
              context,
              hintText: hintText,
              errorText: errorText,
              fillColor:
                  context.ispectThemeBackground ??
                  context.appTheme.scaffoldBackgroundColor,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The label above a field of the form.
class BugReportFieldLabel extends StatelessWidget {
  const BugReportFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontWeight: FontWeight.w700,
      color: context.appTheme.textColor,
    ),
  );
}
