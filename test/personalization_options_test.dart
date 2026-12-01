import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:class_manager/screens/personalization_screen.dart';
import 'package:class_manager/models/app_settings.dart';
import 'package:class_manager/state/app_state.dart';

/// 个性化页新增项：显示网格开关、个人姓名输入。
void main() {
  Future<AppState> pumpPersonalization(
    WidgetTester tester, {
    AppSettings? settings,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = AppState.memory();
    if (settings != null) state.settings = settings;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: state,
        child: const MaterialApp(home: PersonalizationScreen()),
      ),
    );
    await tester.pump();
    return state;
  }

  testWidgets('日程卡片设置紧随个人姓名，排在主题颜色之前', (tester) async {
    await pumpPersonalization(tester);
    tester.view.devicePixelRatio = 1;
    await tester.pumpAndSettle();
    final name = tester.getTopLeft(find.text('个人姓名')).dy;
    final cards = tester.getTopLeft(find.text('日程卡片信息')).dy;
    final theme = tester.getTopLeft(find.text('主题颜色')).dy;
    expect(cards, greaterThan(name));
    expect(cards, lessThan(theme));
    expect(tester.takeException(), isNull);
  });

  testWidgets('显示网格开关可切换', (WidgetTester tester) async {
    final state = await pumpPersonalization(tester);

    await tester.scrollUntilVisible(
      find.text('显示网格'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(PersonalizationScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('显示网格'), findsOneWidget);
    expect(state.settings.showGrid, isTrue, reason: '默认显示网格');

    // 按标题定位开关（大卡片第一行）
    final gridSwitch = find.descendant(
      of: find
          .ancestor(of: find.text('显示网格'), matching: find.byType(Row))
          .first,
      matching: find.byType(Switch),
    );
    await tester.tap(gridSwitch);
    await tester.pump();
    expect(state.settings.showGrid, isFalse);

    await tester.tap(gridSwitch);
    await tester.pump();
    expect(state.settings.showGrid, isTrue);
  });

  testWidgets('个人姓名可输入并保存', (WidgetTester tester) async {
    final state = await pumpPersonalization(tester);

    expect(find.text('个人姓名'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '闫梓萱');
    await tester.pump();
    expect(state.settings.userName, '闫梓萱');
  });

  testWidgets('旧设置无类型列表时点击液态玻璃开关可正常开启关闭', (tester) async {
    final state = await pumpPersonalization(
      tester,
      settings: AppSettings(
        liquidGlass: false,
        agendaCustomCategories: null,
        cardBlur: 0,
        userName: '保留姓名',
      ),
    );
    final toggle = find.descendant(
      of: find
          .ancestor(of: find.text('液态玻璃'), matching: find.byType(Row))
          .first,
      matching: find.byType(Switch),
    );
    await tester.scrollUntilVisible(
      find.text('液态玻璃'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(PersonalizationScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(state.settings.liquidGlass, isTrue);
    expect(state.settings.agendaCustomCategories, isEmpty);
    expect(state.settings.userName, '保留姓名');
    expect(state.settings.cardBlur, 0);
    expect(tester.takeException(), isNull);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(state.settings.liquidGlass, isFalse);
    expect(tester.takeException(), isNull);
  });
}
