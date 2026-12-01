// Structural performance probe, not a phone FPS benchmark.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:class_manager/state/app_state.dart';
import 'package:class_manager/widgets/glass.dart';
import 'package:class_manager/widgets/glass_backdrop.dart';

void main() {
  testWidgets(
    '固定Android玻璃列表的拖动重建与共享模糊统计',
    (tester) async {
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final state = AppState.memory();
      final controller = ScrollController();
      addTearDown(controller.dispose);
      var taps = 0;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: state,
          child: MaterialApp(
            scrollBehavior: const MaterialScrollBehavior().copyWith(
              overscroll: false,
            ),
            home: Scaffold(
              backgroundColor: const Color(0xFF707070),
              body: BackdropGroup(
                child: ListView(
                  controller: controller,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(1800),
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (var i = 0; i < 4; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: LiquidGlass(
                          key: ValueKey('perf_card_$i'),
                          showShadow: false,
                          onTap: () => taps++,
                          child: SizedBox(height: 400, child: Text('卡片 $i')),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      var builds = 0;
      final previous = debugOnRebuildDirtyWidget;
      debugOnRebuildDirtyWidget = (element, builtOnce) {
        previous?.call(element, builtOnce);
        if (element.widget is GlassBackdrop) builds++;
      };
      addTearDown(() => debugOnRebuildDirtyWidget = previous);
      final gesture = await tester.startGesture(const Offset(150, 330));
      await tester.pump();
      for (var i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, -8));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      final dragBuilds = builds;
      expect(controller.offset, greaterThan(150));
      expect(taps, 0);
      final filters = find.byType(BackdropFilter);
      final keys = <BackdropKey>{};
      var independent = 0;
      for (var i = 0; i < filters.evaluate().length; i++) {
        final render = tester.renderObject<RenderBackdropFilter>(filters.at(i));
        if (render.backdropKey == null) {
          independent++;
        } else {
          keys.add(render.backdropKey!);
        }
      }
      final report = {
        'dragFrames': 30,
        'glassBackdropBuildsDuringDrag': dragBuilds,
        'nativeFilters': filters.evaluate().length,
        'independentFilters': independent,
        'sharedBackdropInputs': keys.length,
        'potentialBlurPasses': independent + keys.length,
      };
      const run = String.fromEnvironment(
        'GLASS_PERF_RUN',
        defaultValue: 'current',
      );
      if (run != 'before') {
        expect(dragBuilds, 0);
        expect(independent, 0);
        expect(keys.length, 1);
      }
      await tester.runAsync(() async {
        await File(
          '.packaging/glass-performance-$run.json',
        ).writeAsString(const JsonEncoder.withIndent('  ').convert(report));
      });
      controller.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('perf_card_0')));
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
