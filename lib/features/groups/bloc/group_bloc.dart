import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:splitmitra/core/di/service_locator.dart';
import 'package:splitmitra/services/analytics_service.dart';
import '../models/group_model.dart';
import '../repository/group_repository.dart';
import 'group_event.dart';
import 'group_state.dart';

class GroupBloc extends Bloc<GroupEvent, GroupState> {
  final GroupRepository _groupRepository;
  StreamSubscription<List<GroupModel>>? _groupsSubscription;

  GroupBloc({required GroupRepository groupRepository})
    : _groupRepository = groupRepository,
      super(const GroupState()) {
    on<GroupsSubscriptionRequested>(_onSubscriptionRequested);
    on<GroupsUpdated>(_onGroupsUpdated);
    on<GroupsErrorOccurred>(_onErrorOccurred);
    on<GroupsResetRequested>(_onResetRequested);
    on<GroupCreateRequested>(_onCreateRequested);
  }

  Future<void> _onSubscriptionRequested(
    GroupsSubscriptionRequested event,
    Emitter<GroupState> emit,
  ) async {
    emit(state.copyWith(status: GroupStatus.loading));

    await _groupsSubscription?.cancel();
    _groupsSubscription = _groupRepository
        .getUserGroups(event.userId)
        .listen(
          (groups) => add(GroupsUpdated(groups)),
          onError: (_) => add(
            const GroupsErrorOccurred(),
          ), // dispatch event, don't emit directly
        );
  }

  void _onGroupsUpdated(GroupsUpdated event, Emitter<GroupState> emit) {
    emit(
      state.copyWith(
        status: GroupStatus.loaded,
        groups: event.groups.cast<GroupModel>(),
      ),
    );
  }

  void _onErrorOccurred(GroupsErrorOccurred event, Emitter<GroupState> emit) {
    emit(state.copyWith(status: GroupStatus.error));
  }

  void _onResetRequested(GroupsResetRequested event, Emitter<GroupState> emit) {
    emit(const GroupState());
  }

  Future<void> _onCreateRequested(
    GroupCreateRequested event,
    Emitter<GroupState> emit,
  ) async {
    // Remove duplicates and empty IDs.
    final memberIds = event.memberIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet();

    // Creator must be included.
    if (!memberIds.contains(event.createdBy) || memberIds.length < 2) {
      emit(
        state.copyWith(
          status: GroupStatus.error,
          errorMessage: 'A group must have at least one additional member.',
        ),
      );
      return;
    }

    emit(state.copyWith(status: GroupStatus.creating));

    try {
      await _groupRepository.createGroup(
        name: event.name,
        createdBy: event.createdBy,
        memberIds: memberIds.toList(),
        emoji: event.emoji,
      );

      emit(state.copyWith(status: GroupStatus.created));

      getIt<AnalyticsService>().logGroupCreated(memberCount: memberIds.length);
    } catch (e) {
      emit(
        state.copyWith(
          status: GroupStatus.error,
          errorMessage: 'Failed to create group. Please try again.',
        ),
      );
    }
  }

  /// Called on logout to stop listening before the auth session is gone
  Future<void> resetSubscription() async {
    await _groupsSubscription?.cancel();
    _groupsSubscription = null;
    add(const GroupsResetRequested());
  }

  @override
  Future<void> close() {
    _groupsSubscription?.cancel();
    return super.close();
  }
}
