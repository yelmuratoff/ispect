import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:material_ui/material_ui.dart';

/// A line of setup code with a button that copies it.
class BugReportSetupLine extends StatelessWidget {
  const BugReportSetupLine({
    required this.line,
    required this.identifier,
    super.key,
  });

  final String line;
  final String identifier;

  @override
  Widget build(BuildContext context) => ISpectBorderedSurface(
    child: Material(
      type: MaterialType.transparency,
      child: Row(
        children: [
          Expanded(
            child: Text(
              line,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: ISpectFontSize.body,
                color: context.appTheme.textColor,
              ),
            ),
          ),
          Semantics(
            identifier: identifier,
            child: IconButton(
              icon: const Icon(Icons.copy_rounded),
              tooltip: context.ispectL10n.copy,
              onPressed: () => copyClipboard(context, value: line),
            ),
          ),
        ],
      ),
    ),
  );
}
