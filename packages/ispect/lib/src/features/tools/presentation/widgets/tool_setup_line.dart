import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/copy_clipboard.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/core/res/constants/ispect_font_size.dart';
import 'package:material_ui/material_ui.dart';

/// Says what a tool that is not set up does and how to set it up.
class ToolSetupLine extends StatelessWidget {
  const ToolSetupLine({
    required this.description,
    required this.setup,
    super.key,
  });

  final String description;
  final List<String> setup;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(description),
      for (final (index, code) in setup.indexed) ...[
        const Gap(8),
        ISpectBorderedSurface(
          child: Material(
            type: MaterialType.transparency,
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    code,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: ISpectFontSize.body,
                    ),
                  ),
                ),
                Semantics(
                  identifier: 'ispect-tools-copy-setup-$index',
                  child: IconButton(
                    icon: const Icon(Icons.copy_rounded),
                    tooltip: context.ispectL10n.copy,
                    onPressed: () => copyClipboard(context, value: code),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ],
  );
}
