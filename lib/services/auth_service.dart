import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  // ฟังก์ชันสมัครสมาชิก (Register)
  Future<User?> registerWithEmail(String email, String password) async {
    try {
      // Step 1: สร้างบัญชีใน Auth (รับบัตรผ่าน)
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? user = result.user;

      if (user != null) {
        // Step 2: สร้าง "แฟ้มประวัติ" ใน Firestore ทันที!
        // ใช้ uid จาก Auth เป็นชื่อ Document เพื่อให้เชื่อมโยงกันง่าย
        await _db.collection('users').doc(user.uid).set({
          'email': email,
          'createdAt': FieldValue.serverTimestamp(), // เก็บวันที่สมัคร
          'displayName': 'User', // ตั้งชื่อเล่นเริ่มต้นไปก่อน
          // ยังไม่ต้องสร้าง 'pets' ตรงนี้ก็ได้ เดี๋ยวไปสร้างตอนกดเพิ่มสัตว์เลี้ยง
        });
      }

      return user;
    } on FirebaseAuthException catch (e) {
      rethrow;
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