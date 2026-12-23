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
    ref.listen(sessionExpiryProvider, (_, _) => _signedOut());
    Future.microtask(restore);
    return const SessionState(restoring: true);
  }

  /// Settings and lists depend on who is signed in.
  void _apply(SessionState next) {
    state = next;
    ref.invalidate(appConfigProvider);
    ref.read(dataRevisionProvider.notifier).bump();
  }

  void _signedOut() {
    state = const SessionState();
    ref.read(restartProvider)();
  }

  Future<void> restore() async {
    state = const SessionState(restoring: true);
    try {
      final session = await ref.read(authRepositoryProvider).restoreSession();
      if (ref.mounted) _apply(SessionState(session: session));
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
    _apply(SessionState(session: session));
  }

  /// The merchant signed in on the website and this app collected the session.
  void completeBrowserSignIn(Session session) =>
      _apply(SessionState(session: session));

  Future<void> refresh() async {
    final current = state.session;
    if (current == null) return;
    final next = await ref.read(authRepositoryProvider).refresh(current);
    _apply(SessionState(session: next));
  }

  /// Deletes on the server. The screen says so before [finishDeletion] leaves.
  Future<void> deleteAccount() async {
    final current = state.session;
    if (current == null) return;
    final push = ref.read(pushServiceProvider);
    await ref.read(authRepositoryProvider).deleteAccount(current);
    await push.stop();
  }

  void finishDeletion() => _signedOut();

  Future<void> signOut() async {
    final push = ref.read(pushServiceProvider);
    await ref.read(authRepositoryProvider).signOut();
    await push.stop();
    if (ref.mounted) _signedOut();
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);

/// Set when someone asked to register: once the number is verified, the
/// registration form opens.
class RegisterIntent extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final registerIntentProvider = NotifierProvider<RegisterIntent, bool>(
  RegisterIntent.new,
);
