import 'package:firebase_auth/firebase_auth.dart';
// import 'package:google_sign_in/google_sign_in.dart'; // ถ้าจะใช้ Logout Google ต้องมีอันนี้

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // เหลือแค่นี้พอครับ!
  
  // ฟังก์ชันออกจากระบบ (Logout)
  Future<void> signOut() async {
    // ถ้าใช้ Google Sign In ด้วย ควรเพิ่ม GoogleSignIn().signOut() ตรงนี้
    await _auth.signOut();
  }

  // เช็คว่าตอนนี้ล็อกอินอยู่ไหม
  User? get currentUser => _auth.currentUser;
  
  // Stream สำหรับ AuthWrapper ใน main.dart (เผื่ออยากย้าย logic มาไว้ที่นี่)
  Stream<User?> get authStateChanges => _auth.authStateChanges();
}