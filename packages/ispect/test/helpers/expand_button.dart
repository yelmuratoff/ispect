import 'package:flutter_test/flutter_test.dart';
import 'package:ispect/src/common/widgets/ispect_expand_icon.dart';

Finder expandButton({required bool isExpanded}) => find.byWidgetPredicate(
  (widget) => widget is ISpectExpandIcon && widget.isExpanded == isExpanded,
);
