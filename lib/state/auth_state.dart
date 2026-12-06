import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../repositories/auth_repository.dart';
import '../services/push_service.dart';

/// One source of truth for who is signed in.
class AuthState extends ChangeNotifier {
  AuthState(this._repo) : _push = PushService(_repo) {
    _sub = _repo.authStateChanges().listen(_onAuthChanged);
  }

  final AuthRepository _repo;
  final PushService _push;
  StreamSubscription<String?>? _sub;

  bool _initialised = false; // false until Firebase tells us the first answer
  String? _uid;
  AppUser? _user;
  bool _busy = false;
  String? _error;

  bool get initialised => _initialised;
  bool get isSignedIn => _uid != null;
  String? get uid => _uid;
  AppUser? get user => _user;
  bool get busy => _busy;
  String? get error => _error;

  Future<void> _onAuthChanged(String? uid) async {
    _uid = uid;
    if (uid == null) {
      _user = null;
    } else {
      final fetched = await _safeFetch(uid);
      // At signup the auth event beats the profile write; don't clobber it.
      if (uid == _uid) _user = fetched ?? _user;
      unawaited(_push.start(uid));
    }
    _initialised = true;
    notifyListeners();
  }

  Future<AppUser?> _safeFetch(String uid) async {
    try {
      return await _repo.fetchUser(uid);
    } catch (_) {
      return null; // profile is optional for the gate; screens handle null
    }
  }

  /// Returns true on success; on failure [error] holds a readable message.
  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) => _run(() async {
    _user = await _repo.signUp(
      name: name,
      email: email,
      password: password,
      role: role,
    );
  });

  Future<bool> logIn({required String email, required String password}) =>
      _run(() => _repo.logIn(email: email, password: password));

  Future<void> logOut() async {
    await _push.stop();
    await _repo.logOut();
  }

  /// Returns null on success, else a readable error. Needs the Cloud Function.
  Future<String?> signOutEverywhere() async {
    try {
      await _push.stop();
      await _repo.signOutEverywhere();
      return null;
    } catch (_) {
      return 'Could not sign out of all devices. Check your connection and that the backend is deployed.';
    }
  }

  /// Sends a reset link. Returns null on success, else a readable error.
  Future<String?> sendPasswordReset(String email) async {
    try {
      await _repo.sendPasswordReset(email);
      return null;
    } catch (e) {
      return AuthRepository.messageFor(e);
    }
  }

  bool get emailVerified => _repo.emailVerified;

  Future<bool> resendVerification() async {
    try {
      await _repo.sendVerificationEmail();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Checks with Firebase whether the email link was clicked.
  Future<bool> refreshVerified() async {
    try {
      final v = await _repo.refreshVerified();
      notifyListeners();
      return v;
    } catch (_) {
      return false;
    }
  }

  /// Returns null on success, else a readable error.
  Future<String?> updateName(String name) async {
    final uid = _uid;
    final current = _user;
    if (uid == null) return 'You are signed out.';
    try {
      await _repo.updateName(uid, name);
      if (current != null) _user = current.withName(name.trim());
      notifyListeners();
      return null;
    } catch (e) {
      return AuthRepository.messageFor(e);
    }
  }

  /// Returns null on success, else a readable error.
  Future<String?> deleteAccount(String password) async {
    try {
      await _push.stop();
      await _repo.deleteAccount(password);
      return null;
    } catch (e) {
      return AuthRepository.messageFor(e);
    }
  }

  /// Sets or removes the profile picture. Returns true on success.
  Future<bool> setPhoto(String? url) async {
    final uid = _uid;
    final current = _user;
    if (uid == null) return false;
    try {
      await _repo.updatePhoto(uid, url);
      if (current != null) _user = current.withPhoto(url);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  Future<bool> _run(Future<void> Function() action) async {
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      _error = AuthRepository.messageFor(e);
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
