import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? user;
  bool isLoading = true;

  AuthService() {
    _auth.authStateChanges().listen(_onAuthStateChanged);
  }

  Future<void> _onAuthStateChanged(User? firebaseUser) async {
    user = firebaseUser;
    isLoading = false;
    notifyListeners();

    if (user != null) {
      await _ensureUserInFirestore(user!);
    }
  }

  Future<void> _ensureUserInFirestore(User firebaseUser) async {
    final docRef = _db.collection('users').doc(firebaseUser.uid);
    final doc = await docRef.get();

    if (!doc.exists) {
      await docRef.set({
        'email': firebaseUser.email,
        'displayName': firebaseUser.displayName ?? '',
        'role': 'customer',
        'phone': '',
        'wishlist': [],
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // =================== ADMIN CHECK ===================
  Future<bool> adminExists() async {
    final query = await _db.collection('users').where('role', isEqualTo: 'admin').get();
    return query.docs.isNotEmpty;
  }

  Future<bool> isAdmin(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists) return false;
    return doc.data()?['role'] == 'admin';
  }

  // =================== REGISTER ADMIN ===================
  Future<String?> registerAdmin(
      String email, String password, String displayName,
      {required String phone}) async {
    try {
      if (await adminExists()) return "Admin account already exists";

      final result = await _auth.createUserWithEmailAndPassword(
          email: email, password: password);
      final newUser = result.user!;
      await newUser.updateDisplayName(displayName);

      await _db.collection('users').doc(newUser.uid).set({
        'email': email,
        'displayName': displayName,
        'role': 'admin',
        'phone': phone,
        'createdAt': FieldValue.serverTimestamp(),
      });

      user = newUser;
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      return handleFirebaseError(e);
    } catch (e) {
      return "Unexpected error: $e";
    }
  }

  // =================== REGISTER CUSTOMER ===================
  Future<String?> registerCustomer(
      String email, String password, String displayName, String phone) async {
    try {
      final result = await _auth.createUserWithEmailAndPassword(
          email: email, password: password);
      final newUser = result.user!;
      await newUser.updateDisplayName(displayName);

      await _db.collection('users').doc(newUser.uid).set({
        'email': email,
        'displayName': displayName,
        'role': 'customer',
        'phone': phone,
        'points': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      user = newUser;
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      return handleFirebaseError(e);
    } catch (e) {
      return "Unexpected error: $e";
    }
  }
// =================== CHECK IF LOGGED IN ===================
bool isLoggedIn() {
  return user != null;
}

  // =================== SIGN IN ===================
  Future<User?> signIn(String email, String password) async {
    try {
      final cred =
          await _auth.signInWithEmailAndPassword(email: email, password: password);
      user = cred.user;
      notifyListeners();
      return user;
    } on FirebaseAuthException catch (e) {
      print('Login error: ${e.code}');
      return null;
    } catch (e) {
      print('Unexpected login error: $e');
      return null;
    }
  }

  // =================== SIGN OUT ===================
  Future<void> signOut() async {
    await _auth.signOut();
    user = null;
    notifyListeners();
  }

  // =================== GET PROFILE ===================
  Future<DocumentSnapshot<Map<String, dynamic>>> getProfile() async {
    final uid = _auth.currentUser!.uid;
    return _db.collection('users').doc(uid).get();
  }

  // =================== UPDATE PROFILE ===================
  Future<void> updateUser(Map<String, dynamic> data) async {
    final uid = _auth.currentUser!.uid;
    await _db.collection('users').doc(uid).update(data);
  }

  // =================== ERROR HANDLER ===================
  String handleFirebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'The email address is not valid.';
      case 'user-disabled':
        return 'This user account has been disabled.';
      case 'user-not-found':
        return 'No account found for that email.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'email-already-in-use':
        return 'This email is already registered.';
      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';
      default:
        return e.message ?? 'An unknown error occurred.';
    }
  }

  // =================== BACKWARD-COMPATIBILITY ALIASES ===================
  Future<String?> register(String email, String password, String name,
      {String phone = ''}) async {
    return registerCustomer(email, password, name, phone);
  }

  Future<User?> login(String email, String password) async {
    return signIn(email, password);
  }
}
