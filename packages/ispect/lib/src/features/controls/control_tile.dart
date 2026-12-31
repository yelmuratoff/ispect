import 'dart:async';
import 'dart:math' as math;

import 'package:ispect/ispect.dart';
import 'package:ispect/src/common/extensions/context.dart';
import 'package:ispect/src/common/utils/desktop_metrics.dart';
import 'package:ispect/src/common/widgets/gap/gap.dart';
import 'package:ispect/src/common/widgets/ispect_bordered_surface.dart';
import 'package:ispect/src/common/widgets/ispect_input.dart';
import 'package:ispect/src/features/controls/controls_controller.dart';
import 'package:material_ui/material_ui.dart';

/// One control of the app with its current value.
class ControlTile extends StatelessWidget {
  const ControlTile({
    required this.control,
    required this.controller,
    super.key,
  });

  final ISpectControl control;
  final ControlsController controller;

  String get _identifier => 'ispect-tools-control-${control.id}';

  @override
  Widget build(BuildContext context) {
    final state = controller.stateOf(control.id);
    final l10n = context.ispectL10n;
    final failure = switch (state.failure) {
      ControlFailure.read => l10n.controlReadFailed,
      ControlFailure.write => l10n.controlWriteFailed,
      ControlFailure.run => l10n.controlRunFailed,
      null => null,
    };
    return ISpectBorderedSurface(
      backgroundColor: context.ispectCardColor,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _body(context, state),
            if (state.isBusy) ...[
              const Gap(8),
              LinearProgressIndicator(semanticsLabel: control.label),
            ],
            if (failure != null) ...[const Gap(8), _ErrorLine(failure)],
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, ControlState state) {
    final control = this.control;
    final value = state.value;
    final enabled = !state.isBusy && value != null;
    switch (control) {
      case ISpectToggleControl():
        return Semantics(
          identifier: _identifier,
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(control.label),
            subtitle: _description(),
            value: value == true,
            onChanged: enabled
                ? (on) => unawaited(controller.write(control.id, on))
                : null,
          ),
        );
      case ISpectChoiceControl():
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._header(context),
            if (value != null && !control.choices.contains(value)) ...[
              Text(controller.valueText(control, value)),
              const Gap(8),
            ],
            Wrap(
              spacing: 8,
              children: [
                for (final (index, choice) in control.choices.indexed)
                  Semantics(
                    identifier: '$_identifier-$index',
                    child: ChoiceChip(
                      label: Text(controller.valueText(control, choice)),
                      selected: choice == value,
                      showCheckmark: true,
                      materialTapTargetSize: context.ispectTapTargetSize,
                      onSelected: enabled
                          ? (_) =>
                                unawaited(controller.write(control.id, choice))
                          : null,
                    ),
                  ),
              ],
            ),
          ],
        );
      case ISpectNumberControl():
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._header(context),
            _NumberField(
              identifier: _identifier,
              control: control,
              value: value is num ? value : null,
              enabled: enabled,
              onChanged: (next) async {
                await controller.write(control.id, next);
                final actual = controller.stateOf(control.id).value;
                return actual is num ? actual : null;
              },
            ),
          ],
        );
      case ISpectActionControl():
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._header(context),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Semantics(
                identifier: '$_identifier-run',
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    minimumSize: context.ispectMinButtonSize,
                    backgroundColor:
                        context.appTheme.colorScheme.secondaryContainer,
                    foregroundColor:
                        context.appTheme.colorScheme.onSecondaryContainer,
                  ),
                  onPressed: state.isBusy
                      ? null
                      : () => unawaited(controller.run(control.id)),
                  child: Text(
                    context.ispectL10n.controlRun,
                    semanticsLabel:
                        '${context.ispectL10n.controlRun}: ${control.label}',
                  ),
                ),
              ),
            ),
          ],
        );
    }
  }

  Widget? _description() {
    final description = control.description;
    return description == null ? null : Text(description);
  }

  List<Widget> _header(BuildContext context) => [
    Semantics(header: true, child: Text(control.label)),
    if (control.description case final description?) ...[
      const Gap(4),
      Text(description, style: Theme.of(context).textTheme.bodySmall),
    ],
    const Gap(8),
  ];
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.error;
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, size: 18, color: color),
          const Gap(8),
          Expanded(
            child: Text(message, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}

class _NumberField extends StatefulWidget {
  const _NumberField({
    required this.identifier,
    required this.control,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String identifier;
  final ISpectNumberControl control;
  final num? value;
  final bool enabled;

  /// Writes the number and returns what the app reads back.
  final Future<num?> Function(num) onChanged;

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final _text = TextEditingController(text: _valueText);
  final _focus = FocusNode();
  bool _invalid = false;
  bool _writing = false;

  String get _valueText => widget.value?.toString() ?? '';

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(_NumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value == oldWidget.value) return;
    _text.text = _valueText;
    _invalid = false;
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChanged)
      ..dispose();
    _text.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (!_focus.hasFocus) _submit();
  }

  void _submit() {
    final text = _text.text.trim();
    if (_writing) return;
    if (!widget.enabled || text == _valueText) {
      if (_invalid) setState(() => _invalid = false);
      return;
    }
    final number = num.tryParse(text.replaceAll(',', '.'));
    final valid = number != null && number.isFinite && _inRange(number);
    setState(() => _invalid = !valid);
    if (valid) unawaited(_write(number));
  }

  Future<void> _write(num number) async {
    if (_writing) return;
    _writing = true;
    final num? actual;
    try {
      actual = await widget.onChanged(number);
    } finally {
      _writing = false;
    }
    if (!mounted) return;
    setState(() {
      _text.text = actual?.toString() ?? '';
      _invalid = false;
    });
  }

  bool _inRange(num number) {
    final ISpectNumberControl(:min, :max) = widget.control;
    return (min == null || number >= min) && (max == null || number <= max);
  }

  void _step(num value, num step) {
    final ISpectNumberControl(:min, :max) = widget.control;
    final digits = math.max(_decimals(value), _decimals(step));
    var next = value + step;
    if (next is double) next = double.parse(next.toStringAsFixed(digits));
    if (min != null && next < min) next = min;
    if (max != null && next > max) next = max;
    _text.text = _valueText;
    setState(() => _invalid = false);
    unawaited(_write(next));
  }

  static int _decimals(num number) {
    final text = number.toString();
    final point = text.indexOf('.');
    return point < 0 ? 0 : math.min(text.length - point - 1, 15);
  }

  String? _error(BuildContext context) {
    if (!_invalid) return null;
    final l10n = context.ispectL10n;
    final ISpectNumberControl(:min, :max) = widget.control;
    if (min != null && max != null) return l10n.controlRange('$min', '$max');
    if (min != null) return l10n.controlMin('$min');
    if (max != null) return l10n.controlMax('$max');
    return l10n.controlEnterNumber;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.ispectL10n;
    final ISpectNumberControl(:min, :max, :step) = widget.control;
    final value = widget.value;
    final enabled = widget.enabled && value != null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          identifier: '${widget.identifier}-minus',
          child: IconButton(
            tooltip: '${l10n.controlDecrease}: ${widget.control.label}',
            icon: const Icon(Icons.remove_rounded),
            onPressed: enabled && (min == null || value > min)
                ? () => _step(value, -step)
                : null,
          ),
        ),
        const Gap(8),
        Expanded(
          child: Semantics(
            identifier: '${widget.identifier}-field',
            label: widget.control.label,
            child: TextField(
              controller: _text,
              focusNode: _focus,
              enabled: enabled,
              textAlign: TextAlign.center,
              keyboardType: const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              decoration: ispectInputDecoration(
                context,
                suffixText: widget.control.unit,
                errorText: _error(context),
              ),
              onSubmitted: (_) => _submit(),
            ),
          ),
        ),
        const Gap(8),
        Semantics(
          identifier: '${widget.identifier}-plus',
          child: IconButton(
            tooltip: '${l10n.controlIncrease}: ${widget.control.label}',
            icon: const Icon(Icons.add_rounded),
            onPressed: enabled && (max == null || value < max)
                ? () => _step(value, step)
                : null,
          ),
        ),
      ],
    );
  }
}
