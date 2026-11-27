import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/merchant.dart';
import '../../../data/providers/repository_providers.dart';

class SessionState {
  const SessionState({this.restoring = false, this.error, this.session});

  final bool restoring;
  final Object? error;
  final Session? session;
}

class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    Future.microtask(restore);
    return const SessionState(restoring: true);
  }

  Future<void> restore() async {
    state = const SessionState(restoring: true);
    try {
      final session = await ref.read(authRepositoryProvider).restoreSession();
      state = SessionState(session: session);
    } catch (error) {
      state = SessionState(error: error);
    }
  }

  Future<void> requestOtp(String phone) =>
      ref.read(authRepositoryProvider).requestOtp(phone);

  Future<void> verifyOtp(String phone, String code) async {
    final session = await ref
        .read(authRepositoryProvider)
        .verifyOtp(phone, code);
    state = SessionState(session: session);
  }

  Future<void> refresh() async {
    final current = state.session;
    if (current == null) return;
    final next = await ref.read(authRepositoryProvider).refresh(current);
    state = SessionState(session: next);
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = const SessionState();
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);
