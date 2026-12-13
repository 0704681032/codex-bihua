import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

/// Semantics data of every node in the semantics tree that satisfies [test],
/// in render-tree order.
///
/// Call `tester.ensureSemantics()` first; the tree is only built when a
/// semantics handle is alive.
List<SemanticsData> semanticsNodes(
  WidgetTester tester,
  bool Function(SemanticsData data) test,
) {
  final seen = <SemanticsNode>{};
  final nodes = <SemanticsData>[];
  for (final object in tester.allRenderObjects) {
    final node = object.debugSemantics;
    // Several render objects can share one node (merged subtrees).
    if (node == null || !seen.add(node)) {
      continue;
    }
    final data = node.getSemanticsData();
    if (test(data)) {
      nodes.add(data);
    }
  }
  return nodes;
}

/// The name a screen reader announces for [data]: its tooltip if it has one,
/// otherwise its label.
String announcedName(SemanticsData data) =>
    data.tooltip.isNotEmpty ? data.tooltip : data.label;
