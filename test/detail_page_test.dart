import 'dart:async';

import 'package:bihua/core/application/app_settings_controller.dart';
import 'package:bihua/core/router/app_router.dart';
import 'package:bihua/features/detail/application/reference_data.dart';
import 'package:bihua/features/detail/presentation/detail_page.dart';
import 'package:bihua/features/detail/presentation/widgets/stroke_canvas.dart';
import 'package:bihua/features/dictionary/application/dictionary_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_dictionary_repository.dart';
import 'helpers/reference_overrides.dart';
import 'helpers/semantics_nodes.dart';

void main() {
  testWidgets('detail page play button toggles play state', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1200));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          ...detailReferenceOverrides(<String>['笔']),
        ],
        child: const MaterialApp(
          home: DetailPage(char: '笔'),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('暂停'), findsOneWidget);

    await tester.ensureVisible(find.text('暂停'));
    await tester.tap(find.text('暂停'), warnIfMissed: false);
    await tester.pump();

    expect(find.text('播放'), findsOneWidget);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('detail page shows info sections and voice button is tappable',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          ...detailReferenceOverrides(<String>['火']),
        ],
        child: const MaterialApp(
          home: DetailPage(char: '火'),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('基本信息'), findsOneWidget);
    expect(find.text('笔顺表：共4笔'), findsOneWidget);
    expect(find.text('汉字解释'), findsOneWidget);
    expect(find.text('组词举例'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.volume_up_rounded).first);
    await tester.pump();

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets(
      'detail page hides fabricated info fields and 常速 chip matches autoplay',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          ...detailReferenceOverrides(<String>['火']),
        ],
        child: const MaterialApp(
          home: DetailPage(char: '火'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 结构/造字法/繁体/五行没有可靠数据源，已移除，不允许再出现。
    expect(find.text('结构'), findsNothing);
    expect(find.text('造字法'), findsNothing);
    expect(find.text('繁体'), findsNothing);
    expect(find.text('五行'), findsNothing);
    // 真实字段保留（label 渲染为「笔画数：」带全角冒号）。
    expect(find.text('笔画数：'), findsOneWidget);
    expect(find.text('部首：'), findsOneWidget);

    // 自动播放以常速（1.0）启动，对应档位必须高亮。
    final normalChip = tester.widget<ChoiceChip>(
      find.ancestor(of: find.text('常速'), matching: find.byType(ChoiceChip))
          .first,
    );
    expect(normalChip.selected, isTrue,
        reason: '自动播放速度应与「常速」预设一致');

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('stroke table tile tap jumps the player to that stroke',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          ...detailReferenceOverrides(<String>['笔']),
        ],
        child: const MaterialApp(
          home: DetailPage(char: '笔'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final provider = DetailPage.lastPlayerProvider;
    expect(provider, isNotNull);
    final container =
        ProviderScope.containerOf(tester.element(find.byType(DetailPage)));

    // fake 字库没有 medianPoints，笔顺名会退化为「第N笔」，与瓦片标题
    // 文案重复，因此用 .first（标题在 name 之前，两者在同一个 InkWell 里）。
    await tester.ensureVisible(find.text('第2笔').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('第2笔').first, warnIfMissed: false);
    await tester.pump();

    final state = container.read(provider!);
    expect(state.currentStrokeIndex, 1, reason: '点击第 2 笔应跳到 index 1');
    expect(state.isPlaying, isFalse, reason: '跳转后应暂停');
    expect(state.progress, 1, reason: '跳转后该笔完整显示');

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('words/explanation show loading spinners while datasets pending',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          referenceForCharProvider('火')
              .overrideWith((ref) => Completer<CharReference>().future),
        ],
        child: const MaterialApp(
          home: DetailPage(char: '火'),
        ),
      ),
    );
    // 不能 pumpAndSettle：加载 spinner 是无限动画。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(CircularProgressIndicator), findsAtLeastNWidgets(2),
        reason: '组词与释义区应各自显示加载 spinner');
    // 未就绪时不得提前展示内置兜底词卡。
    expect(find.text('火山'), findsNothing);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('playback repaints only the main canvas', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 2200));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          ...detailReferenceOverrides(<String>['笔']),
        ],
        child: const MaterialApp(
          home: DetailPage(char: '笔'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final provider = DetailPage.lastPlayerProvider!;
    final container =
        ProviderScope.containerOf(tester.element(find.byType(DetailPage)));
    // 从头重放作为确定起点。推进全部走显式的 advance*()，不依赖真实计时器。
    container.read(provider.notifier).reset();
    container.read(provider.notifier).togglePlay();
    await tester.pump();

    final canvases = find.byType(StrokeCanvas);
    final canvasCount = canvases.evaluate().length;
    expect(canvasCount, 11, reason: '一个主画布 + 每笔一个缩略图');

    RenderRepaintBoundary boundaryOf(int i) =>
        tester.renderObject<RenderRepaintBoundary>(
          find
              .descendant(
                of: canvases.at(i),
                matching: find.byType(RepaintBoundary),
              )
              .first,
        );
    // 框架的重绘计数器：每次这个重绘边界重画都会 +1，先清零再统计。
    int repaintsOf(int i) {
      final boundary = boundaryOf(i);
      return boundary.debugSymmetricPaintCount +
          boundary.debugAsymmetricPaintCount;
    }

    var mainIndex = 0;
    for (var i = 1; i < canvasCount; i += 1) {
      if (tester.getSize(canvases.at(i)).width >
          tester.getSize(canvases.at(mainIndex)).width) {
        mainIndex = i;
      }
    }
    for (var i = 0; i < canvasCount; i += 1) {
      boundaryOf(i).debugResetMetrics();
    }
    // 页面级边界（路由内容的最外层 RepaintBoundary）：它一重画，整页都要重新录制。
    final pageBoundary = tester.renderObject<RenderRepaintBoundary>(
      find
          .ancestor(of: find.byType(DetailPage), matching: find.byType(RepaintBoundary))
          .first,
    );
    pageBoundary.debugResetMetrics();
    expect(pageBoundary.size.width, 430, reason: '确认拿到的是整页的边界');
    expect(canvases.hitTestable(), findsNWidgets(canvasCount),
        reason: '所有画布都应在屏内，否则计数没有意义');

    final sectionTitle = tester.element(find.text('基本信息'));
    var sectionTitleRebuilds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (identical(element, sectionTitle)) {
        sectionTitleRebuilds += 1;
      }
    };

    for (var step = 0; step < 5; step += 1) {
      container.read(provider.notifier).advanceSeconds(0.02);
      await tester.pump();
    }
    debugOnRebuildDirtyWidget = null;

    for (var i = 0; i < canvasCount; i += 1) {
      if (i == mainIndex) {
        expect(repaintsOf(i), 5, reason: '主画布每步都应重绘');
        continue;
      }
      expect(repaintsOf(i), 0, reason: '播放时笔顺表缩略图不应重绘（第 $i 个画布）');
    }
    expect(sectionTitleRebuilds, 0, reason: '播放不应重建页面其余部分');
    expect(
      pageBoundary.debugSymmetricPaintCount + pageBoundary.debugAsymmetricPaintCount,
      0,
      reason: '播放时整页图层不应重画（控制按钮的 Ink 每次重建都会触发）',
    );

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('each stroke table tile reads as one labelled button', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.binding.setSurfaceSize(const Size(430, 1400));
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            dictionaryRepositoryProvider
                .overrideWithValue(FakeDictionaryRepository()),
            ...detailReferenceOverrides(<String>['火']),
          ],
          child: const MaterialApp(
            home: DetailPage(char: '火'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 画布里的图形读不出来，整格并成一个节点：第几笔 + 名称 + 可点击。
      // fake 字库没有 medianPoints，笔画名退化为「第N笔」，不重复念。
      final tileLabels = semanticsNodes(
        tester,
        (data) =>
            data.label.startsWith('第') && data.hasAction(SemanticsAction.tap),
      ).map((data) => data.label);
      expect(tileLabels, <String>['第1笔', '第2笔', '第3笔', '第4笔']);

      await tester.binding.setSurfaceSize(null);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('cold-start back button on detail page navigates to home',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          ...detailReferenceOverrides(<String>['火']),
        ],
        child: const MaterialApp(
          home: DetailPage(char: '火'),
          onGenerateRoute: AppRouter.onGenerateRoute,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('火的笔顺详情'), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    expect(find.text('汉字举例'), findsOneWidget);
  });

  testWidgets('guide mode toggle cycles and updates appSettingsProvider',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          ...detailReferenceOverrides(<String>['火']),
        ],
        child: const MaterialApp(
          home: DetailPage(char: '火'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final container =
        ProviderScope.containerOf(tester.element(find.byType(DetailPage)));
    expect(container.read(appSettingsProvider).guideMode, GridGuideMode.tian);

    await tester.tap(find.byTooltip('切换书写格'));
    await tester.pump();
    expect(container.read(appSettingsProvider).guideMode, GridGuideMode.mi);
    expect(find.text('已切换为米字格'), findsOneWidget);

    await tester.tap(find.byTooltip('切换书写格'));
    await tester.pump();
    expect(container.read(appSettingsProvider).guideMode, GridGuideMode.none);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('settings sheet toggles loopPlay and share copies to clipboard',
      (tester) async {
    String? copiedText;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
      }
      return null;
    });

    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          ...detailReferenceOverrides(<String>['火']),
        ],
        child: const MaterialApp(
          home: DetailPage(char: '火'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('分享'));
    await tester.pump();
    expect(copiedText, contains('火'));
    expect(find.text('已复制分享内容'), findsOneWidget);

    await tester.tap(find.byTooltip('设置'));
    await tester.pumpAndSettle();
    expect(find.text('循环播放'), findsOneWidget);

    await tester.tap(find.text('循环播放'));
    await tester.pump();
    final container =
        ProviderScope.containerOf(tester.element(find.byType(DetailPage)));
    expect(container.read(appSettingsProvider).loopPlay, isTrue);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('multi-char search shows queue strip and switches characters',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          ...detailReferenceOverrides(<String>['笔', '顺']),
        ],
        child: const MaterialApp(
          onGenerateRoute: AppRouter.onGenerateRoute,
          home: DetailPage(char: '笔'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '笔顺');
    await tester.tap(find.byIcon(Icons.search_rounded).first);
    await tester.pumpAndSettle();

    expect(find.text('当前词组：'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, '顺'));
    await tester.pumpAndSettle();
    expect(find.text('顺的笔顺详情'), findsOneWidget);

    await tester.binding.setSurfaceSize(null);
  });

  testWidgets('every Ink background has a direct Material surface without opaque Container cover',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1400));
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          dictionaryRepositoryProvider
              .overrideWithValue(FakeDictionaryRepository()),
          ...detailReferenceOverrides(<String>['火']),
        ],
        child: const MaterialApp(
          home: DetailPage(char: '火'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final inks = find.byType(Ink);
    expect(inks, findsAtLeastNWidgets(4));

    for (final inkElement in inks.evaluate()) {
      var foundOpaqueContainerBeforeMaterial = false;
      inkElement.visitAncestorElements((ancestor) {
        final widget = ancestor.widget;
        if (widget is Material) {
          return false; // 到达画布宿主 Material，停止向上检查。
        }
        if (widget is Container && widget.decoration is BoxDecoration) {
          final dec = widget.decoration! as BoxDecoration;
          if (dec.color != null && dec.color!.a > 0) {
            foundOpaqueContainerBeforeMaterial = true;
            return false;
          }
        }
        return true;
      });
      expect(foundOpaqueContainerBeforeMaterial, isFalse,
          reason: 'Ink 背景不得被祖先不透明 Container 遮挡');
    }

    await tester.binding.setSurfaceSize(null);
  });
}
