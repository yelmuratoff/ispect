import 'package:flutter/widgets.dart';

/// Gives a JSON screen below it a [banner] to show under its app bar.
class JsonScreenBanner extends InheritedWidget {
  const JsonScreenBanner({
    required this.banner,
    required super.child,
    super.key,
  });

  final Widget? banner;

  static Widget? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<JsonScreenBanner>()?.banner;

  @override
  bool updateShouldNotify(JsonScreenBanner oldWidget) =>
      !identical(banner, oldWidget.banner);
}
