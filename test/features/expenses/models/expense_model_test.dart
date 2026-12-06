import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:splitmitra/features/expenses/models/expense_model.dart';

// ignore: subtype_of_sealed_class
class _MockExpenseDocumentSnapshot extends Mock
    implements DocumentSnapshot<Map<String, dynamic>> {}

void main() {
  group('ExpenseModel.fromFireStore', () {
    test('parses all fields and converts numeric values and timestamps', () {
      final createdAt = DateTime(2026, 4, 12, 9);
      final nextDueDate = DateTime(2026, 5, 12, 9);
      final snapshot = _MockExpenseDocumentSnapshot();
      when(() => snapshot.id).thenReturn('expense-1');
      when(() => snapshot.data()).thenReturn({
        'groupId': 'group-1',
        'description': 'Dinner',
        'amount': 120,
        'paidBy': 'user-1',
        'splitBetween': ['user-1', 'user-2'],
        'splitType': 'custom',
        'customSplits': {'user-1': 40, 'user-2': 80},
        'category': 'food',
        'createdAt': Timestamp.fromDate(createdAt),
        'isRecurring': true,
        'recurrenceFrequency': 'monthly',
        'nextDueDate': Timestamp.fromDate(nextDueDate),
      });

      final expense = ExpenseModel.fromFireStore(snapshot);

      expect(expense.id, 'expense-1');
      expect(expense.groupId, 'group-1');
      expect(expense.description, 'Dinner');
      expect(expense.amount, 120.0);
      expect(expense.paidBy, 'user-1');
      expect(expense.splitBetween, ['user-1', 'user-2']);
      expect(expense.splitType, 'custom');
      expect(expense.customSplits, {'user-1': 40.0, 'user-2': 80.0});
      expect(expense.category, 'food');
      expect(expense.createdAt, createdAt);
      expect(expense.isRecurring, isTrue);
      expect(expense.recurrenceFrequency, 'monthly');
      expect(expense.nextDueDate, nextDueDate);
    });

    test('uses defaults when optional fields are absent', () {
      final snapshot = _MockExpenseDocumentSnapshot();
      when(() => snapshot.id).thenReturn('expense-2');
      when(() => snapshot.data()).thenReturn({});

      final expense = ExpenseModel.fromFireStore(snapshot);

      expect(expense.groupId, isEmpty);
      expect(expense.description, isEmpty);
      expect(expense.amount, 0.0);
      expect(expense.paidBy, isEmpty);
      expect(expense.splitBetween, isEmpty);
      expect(expense.splitType, 'equal');
      expect(expense.customSplits, isNull);
      expect(expense.category, 'general');
      expect(expense.createdAt, isNull);
      expect(expense.isRecurring, isFalse);
      expect(expense.recurrenceFrequency, isNull);
      expect(expense.nextDueDate, isNull);
    });
  });

  group('ExpenseModel.toFirestore', () {
    test(
      'serializes expense data and converts the due date to a timestamp',
      () {
        final nextDueDate = DateTime(2026, 5, 12, 9);
        final expense = ExpenseModel(
          id: 'expense-1',
          groupId: 'group-1',
          description: 'Dinner',
          amount: 120,
          paidBy: 'user-1',
          splitBetween: const ['user-1', 'user-2'],
          splitType: 'custom',
          customSplits: const {'user-1': 40, 'user-2': 80},
          category: 'food',
          isRecurring: true,
          recurrenceFrequency: 'monthly',
          nextDueDate: nextDueDate,
        );

        final data = expense.toFirestore();

        expect(data['groupId'], 'group-1');
        expect(data['description'], 'Dinner');
        expect(data['amount'], 120);
        expect(data['paidBy'], 'user-1');
        expect(data['splitBetween'], ['user-1', 'user-2']);
        expect(data['splitType'], 'custom');
        expect(data['customSplits'], {'user-1': 40, 'user-2': 80});
        expect(data['category'], 'food');
        expect(data['createdAt'], isA<FieldValue>());
        expect(data['isRecurring'], isTrue);
        expect(data['recurrenceFrequency'], 'monthly');
        expect(data['nextDueDate'], Timestamp.fromDate(nextDueDate));
      },
    );

    test('writes a null due date for a non-recurring expense', () {
      final expense = ExpenseModel(
        id: 'expense-1',
        groupId: 'group-1',
        description: 'Coffee',
        amount: 5,
        paidBy: 'user-1',
        splitBetween: const ['user-1'],
      );

      final data = expense.toFirestore();

      expect(data['isRecurring'], isFalse);
      expect(data['recurrenceFrequency'], isNull);
      expect(data['nextDueDate'], isNull);
    });
  });

  group('ExpenseModel.amountPerPerson', () {
    test('returns a custom share or zero for a missing custom share', () {
      final expense = ExpenseModel(
        id: 'expense-1',
        groupId: 'group-1',
        description: 'Dinner',
        amount: 120,
        paidBy: 'user-1',
        splitBetween: const ['user-1', 'user-2'],
        splitType: 'custom',
        customSplits: const {'user-1': 40},
      );

      expect(expense.amountPerPerson('user-1'), 40);
      expect(expense.amountPerPerson('user-2'), 0);
    });

    test('divides equally and returns zero when no members are included', () {
      final expense = ExpenseModel(
        id: 'expense-1',
        groupId: 'group-1',
        description: 'Dinner',
        amount: 120,
        paidBy: 'user-1',
        splitBetween: const ['user-1', 'user-2'],
      );
      final noMembers = ExpenseModel(
        id: 'expense-2',
        groupId: 'group-1',
        description: 'Dinner',
        amount: 120,
        paidBy: 'user-1',
        splitBetween: const [],
      );

      expect(expense.amountPerPerson('user-1'), 60);
      expect(noMembers.amountPerPerson('user-1'), 0);
    });
  });
}
