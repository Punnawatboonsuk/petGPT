import 'package:flutter/material.dart';
import 'package:firebase_ui_auth/firebase_ui_auth.dart'; // พระเอกใหม่
import 'package:firebase_ui_oauth_google/firebase_ui_oauth_google.dart'; // สำหรับ Google
import 'package:cloud_firestore/cloud_firestore.dart'; // สำหรับเก็บข้อมูล User
import 'package:firebase_auth/firebase_auth.dart' hide EmailAuthProvider; // hide เพื่อไม่ให้ชื่อชนกัน

class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  // ฟังก์ชันสร้างข้อมูลผู้ใช้ใน Firestore (ทำงานแทนโค้ดเก่าใน AuthService)
  Future<void> _createUserDocument(User user) async {
    final userDoc = FirebaseFirestore.instance.collection('users').doc(user.uid);
    final docSnapshot = await userDoc.get();

    // ถ้ายังไม่มีเอกสาร (แปลว่าเป็น User ใหม่จริงๆ) ค่อยสร้าง
    if (!docSnapshot.exists) {
      await userDoc.set({
        'email': user.email,
        'displayName': user.displayName ?? 'User',
        'photoURL': user.photoURL,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SignInScreen(
      // 1. ระบุวิธีล็อกอิน (Email + Google)
      providers: [
        EmailAuthProvider(), // ล็อกอินด้วยอีเมล
        GoogleProvider(clientId: "853422172838-5d9bi3e72tiv2jaui2ibivugmg51tioj.apps.googleusercontent.com"), // ⚠️ ใส่ Client ID ที่นี่ (ถ้า Android ปกติไม่ต้องใส่ก็ได้ แต่มักจะ Error เลยแนะนำให้ใส่ Web Client ID จาก Console)
      ],
      
      // 2. ปรับแต่งหน้าตา (ใส่โลโก้)
      headerBuilder: (context, constraints, shrinkOffset) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: AspectRatio(
            aspectRatio: 1,
            // เปลี่ยนเป็นรูปโลโก้ของคุณ (ถ้ามี) หรือ Icon
            child: Icon(Icons.pets, size: 100, color: Colors.orange), 
          ),
        );
      },

      // 3. จัดการเหตุการณ์เมื่อล็อกอิน/สมัครเสร็จ
      actions: [
        // กรณีสมัครสมาชิกใหม่ (Register) -> ให้สร้างข้อมูลลง Firestore
        AuthStateChangeAction<UserCreated>((context, state) {
          final user = state.credential.user;
          if (user != null) {
            _createUserDocument(user);
          }
          // ไม่ต้องสั่ง Navigator เพราะ AuthWrapper ใน main.dart จะทำงานเอง
        }),

        // กรณีล็อกอินสำเร็จ (Sign In) -> เช็ค Firestore เผื่อไว้ (สำหรับ Google Login)
        AuthStateChangeAction<SignedIn>((context, state) {
           final user = state.user;
           if (user != null) {
             _createUserDocument(user);
           }
        }),

        ForgotPasswordAction((context, email) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ForgotPasswordScreen(
                email: email, // ส่งอีเมลที่เขาพิมพ์ค้างไว้ไปด้วย (ถ้ามี)
                headerMaxExtent: 200,
                // ตกแต่งหน้าลืมรหัสผ่านได้ตรงนี้
                headerBuilder: (context, constraints, shrinkOffset) {
                  return const Padding(
                    padding: EdgeInsets.all(20),
                    child: Icon(Icons.lock_reset, size: 100, color: Colors.orange),
                  );
                },
              ),
            ),
          );
        }),
      ],
    );
  }
}