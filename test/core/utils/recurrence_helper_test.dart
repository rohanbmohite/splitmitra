import 'package:flutter_test/flutter_test.dart';
import 'package:splitmitra/core/utils/recurrence_helper.dart';

void main() {
  group('RecurrenceHelper.calculateNextDueDate', () {
    final base = DateTime(2026, 1, 15);

    test('weekly adds seven days', () {
      expect(
        RecurrenceHelper.calculateNextDueDate('weekly', base),
        DateTime(2026, 1, 22),
      );
    });

    test('monthly moves to the same day next month', () {
      expect(
        RecurrenceHelper.calculateNextDueDate('monthly', base),
        DateTime(2026, 2, 15),
      );
    });

    test('monthly rolls over the year in December', () {
      expect(
        RecurrenceHelper.calculateNextDueDate('monthly', DateTime(2026, 12, 3)),
        DateTime(2027, 1, 3),
      );
    });

    test('unknown frequency returns the base date', () {
      expect(RecurrenceHelper.calculateNextDueDate('yearly', base), base);
    });
  });

  group('RecurrenceHelper.isDue', () {
    test('null date is never due', () {
      expect(RecurrenceHelper.isDue(null), isFalse);
    });

    test('past date is due', () {
      expect(RecurrenceHelper.isDue(DateTime(2000)), isTrue);
    });

    test('future date is not due', () {
      expect(
        RecurrenceHelper.isDue(DateTime.now().add(const Duration(days: 1))),
        isFalse,
      );
    });
  });
}
