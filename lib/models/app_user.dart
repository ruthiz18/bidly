import 'package:cloud_firestore/cloud_firestore.dart';

/// A person in Bidly. Stored at users/{uid}.
class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.createdAt,
    this.photoUrl,
  });

  /// Profile picture (Cloudinary URL), or null when none was uploaded.
  final String? photoUrl;

  /// Same user with a new photo ([null] removes it).
  AppUser withPhoto(String? url) => AppUser(
    uid: uid,
    name: name,
    email: email,
    role: role,
    createdAt: createdAt,
    photoUrl: url,
  );

  AppUser withName(String newName) => AppUser(
    uid: uid,
    name: newName,
    email: email,
    role: role,
    createdAt: createdAt,
    photoUrl: photoUrl,
  );

  final String uid;
  final String name;
  final String email;

  /// 'buyer' or 'seller' (chosen at sign up).
  final String role;
  final DateTime? createdAt;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return AppUser(
      uid: doc.id,
      name: d['name'] as String? ?? '',
      email: d['email'] as String? ?? '',
      role: d['role'] as String? ?? 'buyer',
      createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
      photoUrl: (d['photoUrl'] as String?)?.isEmpty ?? true
          ? null
          : d['photoUrl'] as String,
    );
  }

  /// The uid is the document id, so it is not stored as a field.
  Map<String, dynamic> toMap() => {
    'name': name,
    'email': email,
    'role': role,
    'createdAt': createdAt == null
        ? FieldValue.serverTimestamp()
        : Timestamp.fromDate(createdAt!),
  };
}
