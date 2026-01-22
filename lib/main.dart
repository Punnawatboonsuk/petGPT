import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart'; // 1. นำเข้า Firebase Core
import 'firebase_options.dart'; // 2. นำเข้าไฟล์ตั้งค่าที่เราเพิ่งสร้าง
import 'screens/auth/auth_screen.dart';
void main() async {
  // 3. จำเป็นต้องใส่บรรทัดนี้ เพื่อให้ Flutter พร้อมทำงานกับ Code ที่ต้องรอ (Async)
  WidgetsFlutterBinding.ensureInitialized();

  // 4. คำสั่งเริ่มระบบ Firebase โดยใช้ค่าจากไฟล์ firebase_options.dart
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 5. รันแอปตามปกติ
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // ...
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // ...
      home: const AuthScreen(), // เปลี่ยนจาก Scaffold ธรรมดา เป็นหน้านี้
    );
  }
}