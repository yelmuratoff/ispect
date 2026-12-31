import 'package:flutter/services.dart';
import 'package:ispect_layout/src/labels.dart';
import 'package:ispect_layout/src/widgets/components/property_widgets.dart';
import 'package:ispect_layout/src/widgets/inspector_chrome.dart';
import 'package:material_ui/material_ui.dart';

import 'color_scheme_inspector.dart';
import 'utils.dart';

/// Shows the picked [color] with a copy action, the contrast of white and
/// black text on it, and the roles of [hostScheme] that hold the same color.
///
/// The roles appear here rather than in the live picker overlay so that it
/// doesn't reflow during pixel hunting. Texts and colors come from [labels]
/// and [chrome], or from the surroundings of [context] when they are null.
void showColorPickerResultSnackbar({
  required BuildContext context,
  required Color color,
  ColorScheme? hostScheme,
  InspectorLabels? labels,
  ThemeData? chrome,
}) {
  final texts = labels ?? InspectorChrome.labelsOf(context);
  final hex = colorToDisplayHex(color);
  final roles = hostScheme == null
      ? const <String>[]
      : ColorSchemeInspector.matchingTokens(color, hostScheme);

  showInspectorMessage(
    context,
    chrome: chrome,
    duration: const Duration(seconds: 6),
    action: (
      label: texts.copy,
      onPressed: () {
        Clipboard.setData(ClipboardData(text: hex));
        HapticFeedback.lightImpact();
      },
    ),
    content: _PickedColorSummary(
      color: color,
      hex: hex,
      roles: roles,
      labels: texts,
    ),
  );
}

class _PickedColorSummary extends StatelessWidget {
  const _PickedColorSummary({
    required this.color,
    required this.hex,
    required this.roles,
    required this.labels,
  });

  final Color color;
  final String hex;
  final List<String> roles;
  final InspectorLabels labels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          spacing: 8,
          children: [
            ColorDot(color),
            Flexible(
              child: Text(
                hex,
                textDirection: TextDirection.ltr,
                style: theme.textTheme.titleSmall,
              ),
            ),
          ],
        ),
        if (color.a == 1)
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                '${labels.whiteText} '
                '${describeContrast(color, Colors.white)}',
                style: muted,
              ),
              Text(
                '${labels.blackText} '
                '${describeContrast(color, Colors.black)}',
                style: muted,
              ),
            ],
          ),
        if (roles.isNotEmpty)
          Text('${labels.themeColor}: ${roles.join(', ')}', style: muted),
      ],
    );
  }
}
