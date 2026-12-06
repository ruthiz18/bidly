import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import '../repositories/auth_repository.dart';

/// Push notifications: asks permission, stores this phone's token on the
/// user's profile, and keeps it fresh. A Cloud Function sends the messages.
/// Every call is best-effort: push must never break the app.
class PushService {
  PushService(this._auth);

  final AuthRepository _auth;
  StreamSubscription<String>? _refresh;
  String? _token;
  String? _uid;

  Future<void> start(String uid) async {
    try {
      _uid = uid;
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // ignore: deprecated_member_use
      _token = await messaging.getToken();
      if (_token != null) await _auth.saveFcmToken(uid, _token!);
      await _refresh?.cancel();
      // ignore: deprecated_member_use
      _refresh = messaging.onTokenRefresh.listen((t) async {
        _token = t;
        final u = _uid;
        if (u != null) {
          try {
            await _auth.saveFcmToken(u, t);
          } catch (_) {}
        }
      });
    } catch (_) {
      // No Google Play services, web without config, etc.
    }
  }

  /// Call before signing out so the old user stops getting this phone's pushes.
  Future<void> stop() async {
    final uid = _uid;
    final token = _token;
    _uid = null;
    await _refresh?.cancel();
    _refresh = null;
    if (uid != null && token != null) {
      try {
        await _auth.removeFcmToken(uid, token);
      } catch (_) {}
    }
  }
}
