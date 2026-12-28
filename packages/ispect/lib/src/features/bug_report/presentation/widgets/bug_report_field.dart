import 'package:flutter/services.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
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
    this.helperText,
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
  final String? helperText;
  final String? errorText;

  @override
  Widget build(BuildContext context) => Semantics(
    identifier: identifier,
    child: MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: context.appTheme.textColor,
            ),
          ),
          const Gap(8),
          TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            readOnly: readOnly,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: [LengthLimitingTextInputFormatter(_maxLength)],
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              helperText: helperText,
              helperMaxLines: 3,
              errorText: errorText,
              errorMaxLines: 3,
            ),
          ),
        ],
      ),
    ),
  );
}
