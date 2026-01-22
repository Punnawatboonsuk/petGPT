import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // ฟังก์ชันสมัครสมาชิก (Register)
  Future<User?> registerWithEmail(String email, String password) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } on FirebaseAuthException catch (e) {
      // จัดการ Error เช่น อีเมลซ้ำ, รหัสผ่านสั้นไป
      print('Error Register: ${e.message}');
      rethrow; // โยน Error กลับไปให้หน้า UI แสดงผล
    }
  }

  // ฟังก์ชันเข้าสู่ระบบ (Login)
  Future<User?> loginWithEmail(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } on FirebaseAuthException catch (e) {
      print('Error Login: ${e.message}');
      rethrow;
    }
  }

  // ฟังก์ชันออกจากระบบ (Logout)
  Future<void> signOut() async {
    await _auth.signOut();
  }

  // เช็คว่าตอนนี้ล็อกอินอยู่ไหม
  User? get currentUser => _auth.currentUser;
}