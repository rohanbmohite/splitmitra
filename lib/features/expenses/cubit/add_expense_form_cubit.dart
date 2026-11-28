import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/core/utils/recurrence_helper.dart';
import 'package:splitmitra/features/expenses/cubit/add_expense_form_state.dart';
import 'package:splitmitra/features/expenses/models/expense_model.dart';
import 'package:splitmitra/features/expenses/repository/expense_repository.dart';
import 'package:splitmitra/features/notifications/repository/notification_repository.dart';
import 'package:splitmitra/services/analytics_service.dart';

class AddExpenseFormCubit extends Cubit<AddExpenseFormState> {
  final ExpenseRepository _expenseRepository;
  final NotificationRepository _notificationRepository;

  AddExpenseFormCubit({
    required ExpenseRepository expenseRepository,
    required NotificationRepository notificationRepository,
  }) : _expenseRepository = expenseRepository,
       _notificationRepository = notificationRepository,
       super(const AddExpenseFormState());

  static const _validSplitTypes = {'equal', 'custom'};
  static const _validFrequencies = {'weekly', 'monthly'};

  // Converts currency to integer paise to avoid floating-point comparison issues.
  int _toPaise(double amount) => (amount * 100).round();

  void initWithMembers(List<String> allMemberIds, String currentUserId) {
    final memberIds = allMemberIds.toSet().toList();
    final initialPayer = memberIds.contains(currentUserId)
        ? currentUserId
        : (memberIds.isNotEmpty ? memberIds.first : null);

    emit(
      AddExpenseFormState(
        paidBy: initialPayer,
        splitBetween: List.unmodifiable(memberIds),
      ),
    );
  }

  void selectCategory(String categoryId) {
    emit(state.copyWith(category: categoryId, clearErrorMessage: true));
  }

  void selectPaidBy(String userId) {
    emit(state.copyWith(paidBy: userId, clearErrorMessage: true));
  }

  void toggleSplitMember(String userId) {
    final current = List<String>.from(state.splitBetween);

    if (current.contains(userId)) {
      // Never allow the split to become empty.
      if (current.length == 1) return;
      current.remove(userId);
    } else {
      current.add(userId);
    }

    emit(
      state.copyWith(
        splitBetween: List.unmodifiable(current),
        clearErrorMessage: true,
      ),
    );
  }

  void setSplitType(String type) {
    if (!_validSplitTypes.contains(type)) return;

    emit(
      state.copyWith(
        splitType: type,
        customSplits: const {},
        clearErrorMessage: true,
      ),
    );
  }

  void setCustomSplitAmount(String userId, double amount) {
    if (!amount.isFinite || amount < 0) return;

    final updated = Map<String, double>.from(state.customSplits);
    updated[userId] = amount;

    emit(
      state.copyWith(
        customSplits: Map.unmodifiable(updated),
        clearErrorMessage: true,
      ),
    );
  }

  double get customSplitsSum =>
      state.customSplits.values.fold(0.0, (sum, value) => sum + value);

  void toggleRecurring(bool value) {
    emit(state.copyWith(isRecurring: value, clearErrorMessage: true));
  }

  void selectRecurrenceFrequency(String frequency) {
    if (!_validFrequencies.contains(frequency)) return;

    emit(
      state.copyWith(
        recurrenceFrequency: frequency,
        clearErrorMessage: true,
      ),
    );
  }

  Future<bool> submit({
    required String groupId,
    required String groupName,
    required String description,
    required double amount,
    required List<String> allMemberIds,
    required String actorName,
    required String actorUserId,
  }) async {
    // Protect against rapid repeated calls, even if the UI button is bypassed.
    if (state.isSubmitting) return false;

    final cleanedDescription = description.trim();
    final memberIds = allMemberIds.toSet().toList();

    if (cleanedDescription.isEmpty) {
      _emitValidationError('Please enter an expense description.');
      return false;
    }

    if (!amount.isFinite || amount <= 0) {
      _emitValidationError('Please enter a valid amount greater than ₹0.');
      return false;
    }

    if (state.paidBy == null || !memberIds.contains(state.paidBy)) {
      _emitValidationError('Please select a valid payer.');
      return false;
    }

    if (memberIds.isEmpty || state.splitBetween.isEmpty) {
      _emitValidationError('Please select at least one member to split.');
      return false;
    }

    if (state.splitBetween.any((id) => !memberIds.contains(id))) {
      _emitValidationError('The split contains an invalid member.');
      return false;
    }

    List<String> finalSplitBetween = List<String>.from(state.splitBetween);
    Map<String, double>? finalCustomSplits;

    if (state.splitType == 'custom') {
      final invalidAmounts = state.customSplits.values.any(
        (value) => !value.isFinite || value < 0,
      );
      final invalidCustomMemberIds = state.customSplits.keys.any(
        (id) => !memberIds.contains(id),
      );

      if (invalidAmounts || invalidCustomMemberIds) {
        _emitValidationError(
          'Custom split amounts must be valid and assigned to group members.',
        );
        return false;
      }

      // Only members receiving a positive share are included in a custom split.
      final positiveSplitIds = memberIds
          .where((id) => (state.customSplits[id] ?? 0) > 0)
          .toList();

      if (positiveSplitIds.isEmpty) {
        _emitValidationError('Please assign an amount to at least one member.');
        return false;
      }

      final customTotalPaise = memberIds.fold<int>(
        0,
        (sum, id) => sum + _toPaise(state.customSplits[id] ?? 0),
      );

      if (customTotalPaise != _toPaise(amount)) {
        final sum = customSplitsSum;
        _emitValidationError(
          'Custom split amounts (₹${sum.toStringAsFixed(2)}) must add up to the total (₹${amount.toStringAsFixed(2)}).',
        );
        return false;
      }

      finalSplitBetween = positiveSplitIds;
      finalCustomSplits = {
        for (final id in positiveSplitIds) id: state.customSplits[id]!,
      };
    }

    emit(state.copyWith(isSubmitting: true, clearErrorMessage: true));

    try {
      final expense = ExpenseModel(
        id: '',
        groupId: groupId,
        description: cleanedDescription,
        amount: amount,
        paidBy: state.paidBy!,
        splitBetween: finalSplitBetween,
        splitType: state.splitType,
        customSplits: finalCustomSplits,
        category: state.category,
        isRecurring: state.isRecurring,
        recurrenceFrequency: state.isRecurring
            ? state.recurrenceFrequency
            : null,
        nextDueDate: state.isRecurring
            ? RecurrenceHelper.calculateNextDueDate(
                state.recurrenceFrequency,
              )
            : null,
      );

      await _expenseRepository.addExpense(expense);

      // Analytics/notifications should not make a successfully saved expense
      // appear to have failed if these secondary operations throw.
      try {
        getIt<AnalyticsService>().logExpenseAdded(
          category: state.category,
          splitType: state.splitType,
          isRecurring: state.isRecurring,
        );
      } catch (_) {
        // Intentionally ignored: expense saving has already succeeded.
      }

      try {
        _notificationRepository.notifyNewExpense(
          memberIds: memberIds,
          excludeUserId: actorUserId,
          actorName: actorName,
          groupId: groupId,
          groupName: groupName,
          expenseId: '',
          description: cleanedDescription,
          amount: amount,
        );
      } catch (_) {
        // Intentionally ignored: notification failure shouldn't undo the expense.
      }

      emit(state.copyWith(isSubmitting: false, clearErrorMessage: true));
      return true;
    } catch (_) {
      emit(
        state.copyWith(
          isSubmitting: false,
          errorMessage: 'Failed to add expense. Please try again.',
        ),
      );
      return false;
    }
  }

  void _emitValidationError(String message) {
    emit(state.copyWith(errorMessage: message, isSubmitting: false));
  }
}
