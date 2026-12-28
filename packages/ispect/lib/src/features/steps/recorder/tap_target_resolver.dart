import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoButton,
        CupertinoCheckbox,
        CupertinoContextMenuAction,
        CupertinoDialogAction,
        CupertinoListTile,
        CupertinoRadio,
        CupertinoSlider,
        CupertinoSwitch,
        CupertinoTextField;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// What a tap landed on, described without any text of the host app.
@immutable
final class TapTarget {
  const TapTarget({
    required this.widget,
    required this.enabled,
    this.elementId,
  });

  final String widget;
  final String? elementId;
  final bool enabled;
}

/// Finds the control under a point of the host app.
final class TapTargetResolver {
  const TapTargetResolver();

  /// The control at [globalPosition] below [root], or null when nothing there
  /// reacts to a tap.
  TapTarget? resolve(BuildContext root, Offset globalPosition) {
    final target = hitTest(root, globalPosition);
    return target == null ? null : describe(root, target);
  }

  /// The front-most render object at [globalPosition] below [root].
  RenderObject? hitTest(BuildContext root, Offset globalPosition) {
    final box = root.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final result = BoxHitTestResult();
    box.hitTest(result, position: box.globalToLocal(globalPosition));
    for (final entry in result.path) {
      if (entry.target case final RenderObject target) return target;
    }
    return null;
  }

  /// The control that owns [target], or null when it reacts to no tap.
  TapTarget? describe(BuildContext root, RenderObject target) {
    final ancestors = _pathTo(root, target);
    final start = ancestors.indexWhere(_isInteractive);
    if (start < 0) return null;

    (String, bool)? control;
    String? key;
    String? identifier;
    var isInk = false;
    for (final element in ancestors.skip(start)) {
      if (element is MultiChildRenderObjectElement) break;
      final widget = element.widget;
      if (widget is SlottedMultiChildRenderObjectWidget &&
          ancestors[start].widget is! EditableText) {
        break;
      }
      control = _controlOf(widget, control?.$2 ?? true) ?? control;
      if (widget.key case ValueKey<String>(:final value)) key ??= value;
      if (widget is Semantics) {
        final value = widget.properties.identifier;
        if (value != null && value.isNotEmpty) identifier ??= value;
      }
      if (widget is InkResponse) isInk = true;
    }

    return TapTarget(
      widget: control?.$1 ?? _fallbackName(ancestors[start].widget, isInk),
      enabled: control?.$2 ?? true,
      elementId: key ?? identifier,
    );
  }

  /// The elements from the one rendering [target] up to the child of [root].
  List<Element> _pathTo(BuildContext root, RenderObject target) {
    final path = <Element>[];
    var found = false;

    void visit(Element element) {
      if (found) return;
      path.add(element);
      if (element is RenderObjectElement &&
          identical(element.renderObject, target)) {
        found = true;
        return;
      }
      element.visitChildElements(visit);
      if (!found) path.removeLast();
    }

    root.visitChildElements(visit);
    return path.reversed.toList();
  }

  bool _isInteractive(Element element) {
    final widget = element.widget;
    return switch (widget) {
      RawGestureDetector() =>
        widget.gestures.containsKey(TapGestureRecognizer) ||
            widget.gestures.containsKey(LongPressGestureRecognizer),
      ModalBarrier() => widget.dismissible,
      ButtonStyleButton() ||
      Slider() ||
      CupertinoSlider() ||
      EditableText() => true,
      _ => _isPlatformView(widget),
    };
  }

  bool _isPlatformView(Widget widget) =>
      widget is AndroidView ||
      widget is UiKitView ||
      widget is AppKitView ||
      widget is HtmlElementView ||
      widget is PlatformViewLink ||
      widget is PlatformViewSurface ||
      widget is AndroidViewSurface;

  String _fallbackName(Widget primitive, bool isInk) {
    if (_isPlatformView(primitive)) return 'PlatformView';
    if (primitive is ModalBarrier) return 'ModalBarrier';
    if (primitive is EditableText) return 'EditableText';
    return isInk ? 'InkWell' : 'GestureDetector';
  }

  /// Names are spelled out so that they survive obfuscation.
  (String, bool)? _controlOf(Widget widget, bool inner) => switch (widget) {
    FloatingActionButton(:final onPressed) => (
      'FloatingActionButton',
      onPressed != null,
    ),
    FilledButton(:final enabled) => ('FilledButton', enabled),
    ElevatedButton(:final enabled) => ('ElevatedButton', enabled),
    OutlinedButton(:final enabled) => ('OutlinedButton', enabled),
    TextButton(:final enabled) => ('TextButton', enabled),
    BackButton() => ('BackButton', true),
    CloseButton() => ('CloseButton', true),
    DrawerButton() => ('DrawerButton', true),
    IconButton(:final onPressed) => ('IconButton', onPressed != null),
    MenuItemButton(:final onPressed) => ('MenuItemButton', onPressed != null),
    SubmenuButton() => ('SubmenuButton', inner),
    CheckboxMenuButton() => ('CheckboxMenuButton', inner),
    RadioMenuButton() => ('RadioMenuButton', inner),
    CheckedPopupMenuItem(:final enabled) => ('CheckedPopupMenuItem', enabled),
    PopupMenuItem(:final enabled) => ('PopupMenuItem', enabled),
    PopupMenuButton(:final enabled) => ('PopupMenuButton', enabled),
    DropdownButton() => ('DropdownButton', true),
    ListTile(:final enabled) => ('ListTile', enabled),
    CheckboxListTile() => ('CheckboxListTile', inner),
    SwitchListTile() => ('SwitchListTile', inner),
    RadioListTile() => ('RadioListTile', inner),
    Switch(:final onChanged) => ('Switch', onChanged != null),
    Checkbox(:final onChanged) => ('Checkbox', onChanged != null),
    Radio() => ('Radio', true),
    Slider(:final onChanged) => ('Slider', onChanged != null),
    TextFormField(:final enabled) => ('TextFormField', enabled),
    TextField(:final enabled) => ('TextField', enabled ?? true),
    SearchBar() => ('SearchBar', true),
    ActionChip(:final onPressed) => ('ActionChip', onPressed != null),
    ChoiceChip(:final onSelected) => ('ChoiceChip', onSelected != null),
    FilterChip(:final onSelected) => ('FilterChip', onSelected != null),
    InputChip(:final isEnabled) => ('InputChip', isEnabled),
    Chip() => ('Chip', true),
    NavigationDestination(:final enabled) => ('NavigationDestination', enabled),
    CupertinoButton(:final enabled) => ('CupertinoButton', enabled),
    CupertinoSwitch(:final onChanged) => ('CupertinoSwitch', onChanged != null),
    CupertinoCheckbox(:final onChanged) => (
      'CupertinoCheckbox',
      onChanged != null,
    ),
    CupertinoRadio() => ('CupertinoRadio', true),
    CupertinoSlider(:final onChanged) => ('CupertinoSlider', onChanged != null),
    CupertinoTextField(:final enabled) => ('CupertinoTextField', enabled),
    CupertinoListTile() => ('CupertinoListTile', true),
    CupertinoDialogAction(:final onPressed) => (
      'CupertinoDialogAction',
      onPressed != null,
    ),
    CupertinoContextMenuAction() => ('CupertinoContextMenuAction', true),
    _ => null,
  };
}
