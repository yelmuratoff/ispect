import 'package:flutter/widgets.dart';

/// Keeps focus where it is while any node has no size yet, and follows reading
/// order after.
///
/// Flutter web can send view focus between the first build and the first
/// layout, and [ReadingOrderTraversalPolicy] throws on a node without a size.
final class LayoutAwareTraversalPolicy extends ReadingOrderTraversalPolicy {
  @override
  Iterable<FocusNode> sortDescendants(
    Iterable<FocusNode> descendants,
    FocusNode currentNode,
  ) {
    final nodes = descendants.toList();
    if (nodes.every(_isLaidOut)) {
      return super.sortDescendants(nodes, currentNode);
    }
    final focused = nodes.where((node) => node.hasFocus).toList();
    return focused.isEmpty ? nodes : focused;
  }

  static bool _isLaidOut(FocusNode node) {
    final renderObject = node.context?.findRenderObject();
    return renderObject is! RenderBox || renderObject.hasSize;
  }
}
