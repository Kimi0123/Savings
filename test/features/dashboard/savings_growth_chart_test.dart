import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:broke_travelers/app/theme/app_theme.dart';
import 'package:broke_travelers/features/dashboard/domain/entities/balance_history_point.dart';
import 'package:broke_travelers/features/dashboard/presentation/widgets/savings_growth_chart.dart';
import 'package:broke_travelers/shared/models/money.dart';

Widget _buildChart({
  required List<BalanceHistoryPoint> points,
  ThemeData? theme,
  double textScaleFactor = 1.0,
  Size surfaceSize = const Size(390, 844),
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(
        size: surfaceSize,
        textScaler: TextScaler.linear(textScaleFactor),
        disableAnimations: disableAnimations,
      ),
      child: Scaffold(
        body: SingleChildScrollView(child: SavingsGrowthChart(points: points)),
      ),
    ),
  );
}

final List<BalanceHistoryPoint> _defaultPoints = [
  BalanceHistoryPoint(
    month: DateTime(2026, 9),
    verifiedBalanceAtMonthEnd: Money.rupees(2800),
    isCurrentMonth: false,
  ),
  BalanceHistoryPoint(
    month: DateTime(2026, 10),
    verifiedBalanceAtMonthEnd: Money.rupees(5200),
    isCurrentMonth: false,
  ),
  BalanceHistoryPoint(
    month: DateTime(2026, 11),
    verifiedBalanceAtMonthEnd: Money.rupees(7300),
    isCurrentMonth: true,
  ),
];

void main() {
  group('SavingsGrowthChart mapper unit tests', () {
    test(
      'balanceHistoryToBarGroups produces correct plotted values in rupees',
      () {
        final groups = balanceHistoryToBarGroups(
          _defaultPoints,
          Colors.green,
          Colors.green.withAlpha(191),
        );

        expect(groups.length, equals(3));

        // Bar 0: Sep 2800
        expect(groups[0].x, equals(0));
        expect(groups[0].barRods.first.toY, equals(2800.0));

        // Bar 1: Oct 5200
        expect(groups[1].x, equals(1));
        expect(groups[1].barRods.first.toY, equals(5200.0));

        // Bar 2: Nov 7300 (to date)
        expect(groups[2].x, equals(2));
        expect(groups[2].barRods.first.toY, equals(7300.0));
      },
    );

    test('computeMaxY adds ~15% headroom using integer math', () {
      // 7300 rupees = 730000 paisa. 15% of 730000 is 109500 paisa.
      // 730000 + 109500 = 839500 paisa -> 8395.0.
      final maxY = computeMaxY(_defaultPoints);
      expect(maxY, equals(8395.0));
      expect(maxY, greaterThan(7300.0));
    });

    test('computeMaxY handles all-zero history and empty list', () {
      expect(computeMaxY([]), equals(1.0));

      final zeroPoints = [
        BalanceHistoryPoint(
          month: DateTime(2026, 11),
          verifiedBalanceAtMonthEnd: const Money.zero(),
          isCurrentMonth: true,
        ),
      ];
      expect(computeMaxY(zeroPoints), equals(1.0));
    });

    test('computeMaxY handles single point correctly', () {
      final singlePoint = [
        BalanceHistoryPoint(
          month: DateTime(2026, 11),
          verifiedBalanceAtMonthEnd: Money.rupees(1000),
          isCurrentMonth: true,
        ),
      ];
      // 1000 rupees = 100000 paisa. 15% is 15000 -> 115000 -> 1150.0.
      expect(computeMaxY(singlePoint), equals(1150.0));
    });

    test(
      'balanceTooltipText formats Sep, Oct, Nov correctly with (to date) suffix',
      () {
        // Sep: regular past month
        expect(
          balanceTooltipText(_defaultPoints[0]),
          equals('September 2026\nNPR 2,800'),
        );

        // Oct: regular past month
        expect(
          balanceTooltipText(_defaultPoints[1]),
          equals('October 2026\nNPR 5,200'),
        );

        // Nov: active period month with "(to date)" suffix
        expect(
          balanceTooltipText(_defaultPoints[2]),
          equals('November 2026\nNPR 7,300 (to date)'),
        );
      },
    );
  });

  group('SavingsGrowthChart widget tests', () {
    testWidgets(
      'renders with default history, shows title, caption, and month labels',
      (WidgetTester tester) async {
        await tester.pumpWidget(_buildChart(points: _defaultPoints));
        await tester.pumpAndSettle();

        expect(find.text('Savings growth'), findsOneWidget);
        expect(
          find.text('Month-end verified balance · Nov to date'),
          findsOneWidget,
        );
        expect(find.text('Sep'), findsOneWidget);
        expect(find.text('Oct'), findsOneWidget);
        expect(find.text('Nov*'), findsOneWidget);
      },
    );

    testWidgets('semantics label contains the three amounts in words', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildChart(points: _defaultPoints));
      await tester.pumpAndSettle();

      final semantics = tester.getSemantics(find.byType(SavingsGrowthChart));
      final label = semantics.label;

      expect(label, contains('Savings growth'));
      expect(label, contains('September: NPR 2,800'));
      expect(label, contains('October: NPR 5,200'));
      expect(label, contains('November to date: NPR 7,300'));
    });

    testWidgets('displays empty state message when points list is empty', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_buildChart(points: const []));
      await tester.pumpAndSettle();

      expect(find.text('Savings growth'), findsOneWidget);
      expect(find.text('No history yet'), findsOneWidget);
    });

    testWidgets('renders with disableAnimations true without error', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        _buildChart(points: _defaultPoints, disableAnimations: true),
      );
      await tester.pumpAndSettle();

      expect(find.text('Savings growth'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'renders without overflow on 360x640 at 2.0 text scale in Light theme',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _buildChart(
            points: _defaultPoints,
            theme: AppTheme.light,
            textScaleFactor: 2.0,
            surfaceSize: const Size(360, 640),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Savings growth'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders without overflow on 360x640 at 2.0 text scale in Dark theme',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _buildChart(
            points: _defaultPoints,
            theme: AppTheme.dark,
            textScaleFactor: 2.0,
            surfaceSize: const Size(360, 640),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Savings growth'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
