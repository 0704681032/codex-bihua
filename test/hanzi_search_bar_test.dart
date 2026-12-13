import 'package:bihua/core/widgets/hanzi_search_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/semantics_nodes.dart';

void main() {
  testWidgets('the icon-only search bar buttons are named for screen readers',
      (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            // Without a callback the button is disabled and has no tap action.
            body: HanziSearchBar(
              controller: TextEditingController(),
              onSearchTap: () {},
              onCameraTap: () {},
            ),
          ),
        ),
      );

      final tappable =
          semanticsNodes(tester, (data) => data.hasAction(SemanticsAction.tap));
      final names = tappable.map(announcedName);

      expect(names, containsAll(<String>['查询', '拍照识字']));
    } finally {
      handle.dispose();
    }
  });
}
