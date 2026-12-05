import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_profile.dart';
import 'auth_repository.dart';

/// Firebase Auth handles credentials. Firestore holds the profile names in
/// `users/{uid}` as { firstName, lastName, email }. `memberSince` comes from
/// the account creation time Firebase already records.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  // Set while register() runs, so a profile read triggered by the new
  // sign-in waits for the Firestore write instead of racing it.
  Completer<void>? _registering;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  @override
  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return await profileFor(credential.user!);
    } on FirebaseAuthException catch (e) {
      throw AuthenticationException(_authMessage(e));
    }
  }

  @override
  Future<UserProfile> register({
    required String firstName,
    required String lastName,
    required String email,
    required String password,
  }) async {
    final done = Completer<void>();
    _registering = done;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user!;
      final profile = UserProfile(
        id: user.uid,
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        email: email.trim(),
        memberSince: user.metadata.creationTime,
      );

      try {
        await _users.doc(user.uid).set({
          'firstName': profile.firstName,
          'lastName': profile.lastName,
          'email': profile.email,
        });
      } on FirebaseException catch (e) {
        // The account exists, so don't fail registration. profileFor() falls
        // back to an email-only profile until the names can be saved.
        debugPrint('Could not save profile for ${user.uid}: ${e.code}');
      }
      return profile;
    } on FirebaseAuthException catch (e) {
      throw AuthenticationException(_authMessage(e));
    } finally {
      _registering = null;
      done.complete();
    }
  }

  @override
  Future<void> requestPasswordReset({required String email}) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      // Don't reveal which emails have accounts.
      if (e.code == 'user-not-found') return;
      throw AuthenticationException(_authMessage(e));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  /// Loads the profile for a signed-in Firebase user. Not part of
  /// [AuthRepository]; the app uses it to show the profile after sign-in.
  Future<UserProfile> profileFor(User user) async {
    final pending = _registering;
    if (pending != null) await pending.future;

    Map<String, dynamic>? data;
    try {
      data = (await _users.doc(user.uid).get()).data();
    } on FirebaseException catch (e) {
      debugPrint('Could not load profile for ${user.uid}: ${e.code}');
    }

    return UserProfile(
      id: user.uid,
      firstName: (data?['firstName'] as String?) ?? '',
      lastName: (data?['lastName'] as String?) ?? '',
      email: (data?['email'] as String?) ?? user.email ?? '',
      memberSince: user.metadata.creationTime,
    );
  }

  String _authMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email or password is incorrect.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'Choose a password with at least 6 characters.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a few minutes and try again.';
      case 'network-request-failed':
        return 'No connection. Check your internet and try again.';
      case 'operation-not-allowed':
        return 'Email sign-in is not enabled for this app.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }
}