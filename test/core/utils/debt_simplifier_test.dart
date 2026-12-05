import 'package:flutter_test/flutter_test.dart';
import 'package:splitmitra/core/utils/debt_simplifier.dart';
import 'package:splitmitra/features/expenses/models/expense_model.dart';

ExpenseModel _expense({
  required double amount,
  required String paidBy,
  required List<String> splitBetween,
  String splitType = 'equal',
  Map<String, double>? customSplits,
}) {
  return ExpenseModel(
    id: 'e',
    groupId: 'g',
    description: 'test',
    amount: amount,
    paidBy: paidBy,
    splitBetween: splitBetween,
    splitType: splitType,
    customSplits: customSplits,
  );
}

void main() {
  group('DebtSimplifier.calculateNetBalances', () {
    test('equal split credits payer and debits each member', () {
      final balances = DebtSimplifier.calculateNetBalances(
        [
          _expense(amount: 300, paidBy: 'a', splitBetween: ['a', 'b', 'c']),
        ],
        ['a', 'b', 'c'],
      );

      expect(balances['a'], closeTo(200, 0.001));
      expect(balances['b'], closeTo(-100, 0.001));
      expect(balances['c'], closeTo(-100, 0.001));
    });

    test('custom split uses the provided shares', () {
      final balances = DebtSimplifier.calculateNetBalances(
        [
          _expense(
            amount: 100,
            paidBy: 'a',
            splitBetween: ['a', 'b'],
            splitType: 'custom',
            customSplits: {'a': 30, 'b': 70},
          ),
        ],
        ['a', 'b'],
      );

      expect(balances['a'], closeTo(70, 0.001));
      expect(balances['b'], closeTo(-70, 0.001));
    });

    test('net balances always sum to zero', () {
      final balances = DebtSimplifier.calculateNetBalances(
        [
          _expense(amount: 90, paidBy: 'a', splitBetween: ['a', 'b', 'c']),
          _expense(amount: 45, paidBy: 'b', splitBetween: ['b', 'c']),
          _expense(amount: 10, paidBy: 'c', splitBetween: ['a', 'c']),
        ],
        ['a', 'b', 'c'],
      );

      final total = balances.values.fold<double>(0, (s, v) => s + v);
      expect(total, closeTo(0, 0.001));
    });

    test('members with no expenses have zero balance', () {
      final balances = DebtSimplifier.calculateNetBalances([], ['a', 'b']);
      expect(balances, {'a': 0.0, 'b': 0.0});
    });
  });

  group('DebtSimplifier.simplifyDebts', () {
    test('returns no transactions when everyone is settled', () {
      expect(DebtSimplifier.simplifyDebts({'a': 0, 'b': 0.005}), isEmpty);
    });

    test('settles one debtor with one creditor', () {
      final tx = DebtSimplifier.simplifyDebts({'a': 50, 'b': -50});

      expect(tx, hasLength(1));
      expect(tx.single.fromUserId, 'b');
      expect(tx.single.toUserId, 'a');
      expect(tx.single.amount, 50);
    });

    test('transactions fully settle all balances', () {
      final balances = {'a': 120.0, 'b': -20.0, 'c': -60.0, 'd': -40.0};
      final tx = DebtSimplifier.simplifyDebts(balances);

      final remaining = Map<String, double>.from(balances);
      for (final t in tx) {
        remaining[t.fromUserId] = remaining[t.fromUserId]! + t.amount;
        remaining[t.toUserId] = remaining[t.toUserId]! - t.amount;
      }
      for (final v in remaining.values) {
        expect(v, closeTo(0, 0.01));
      }
      // Greedy matching needs at most (members - 1) transactions.
      expect(tx.length, lessThanOrEqualTo(balances.length - 1));
    });

    test('amounts are rounded to two decimals', () {
      final tx = DebtSimplifier.simplifyDebts({
        'a': 33.333333,
        'b': -33.333333,
      });
      expect(tx.single.amount, 33.33);
    });
  });
}
