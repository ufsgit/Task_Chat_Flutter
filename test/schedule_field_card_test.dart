import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_chat/update_status/services/status_update_helper.dart';
import 'package:task_chat/update_status/widgets/calender_field_card.dart';

void main() {
  testWidgets('ScheduleFieldCard allows selecting year from dropdown menu', (tester) async {
    String? selectedDate;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ScheduleFieldCard(
              dateText: '10/24/2024',
              onDateChanged: (val) => selectedDate = val,
            ),
          ),
        ),
      ),
    );

    // Expand the calendar card by tapping the date container (DD/MM/YYYY UI display)
    await tester.tap(find.text('24/10/2024'));
    await tester.pumpAndSettle();

    // Verify current month and year button
    expect(find.text('October'), findsOneWidget);
    expect(find.widgetWithText(PopupMenuButton<int>, '2024'), findsOneWidget);

    // Tap on the Year dropdown button to open year list
    final yearButton = find.widgetWithText(PopupMenuButton<int>, '2024');
    await tester.tap(yearButton);
    await tester.pumpAndSettle();

    // Select 2027 from the dropdown list (future date)
    final year2027Item = find.text('2027').last;
    expect(year2027Item, findsOneWidget);
    await tester.tap(year2027Item);
    await tester.pumpAndSettle();

    // Verify calendar updated to 2027
    expect(find.widgetWithText(PopupMenuButton<int>, '2027'), findsOneWidget);

    // Tap 'Set Date' to confirm
    await tester.tap(find.text('Set Date'));
    await tester.pumpAndSettle();

    expect(selectedDate, '10/24/2027');
  });

  testWidgets('ScheduleFieldCard does not allow confirming a past date', (tester) async {
    String? selectedDate;
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final pastText =
        '${yesterday.month.toString().padLeft(2, '0')}/${yesterday.day.toString().padLeft(2, '0')}/${yesterday.year}';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ScheduleFieldCard(
              dateText: pastText,
              onDateChanged: (val) => selectedDate = val,
            ),
          ),
        ),
      ),
    );

    final displayPast =
        '${yesterday.day.toString().padLeft(2, '0')}/${yesterday.month.toString().padLeft(2, '0')}/${yesterday.year}';
    await tester.tap(find.text(displayPast));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Set Date'));
    await tester.pumpAndSettle();

    expect(selectedDate, isNull);
  });

  test('isScheduleDateInPast rejects past dates and allows today or future', () {
    final now = DateTime(2026, 12, 14, 17, 0);
    expect(isScheduleDateInPast('12/13/2026', now: now), isTrue);
    expect(isScheduleDateInPast('13/12/2026', now: now), isTrue);
    expect(isScheduleDateInPast('2026-12-13', now: now), isTrue);
    expect(isScheduleDateInPast('12/14/2026', now: now), isFalse);
    expect(isScheduleDateInPast('12/15/2026', now: now), isFalse);
    expect(isScheduleDateInPast('2026-12-15', now: now), isFalse);
  });
}
