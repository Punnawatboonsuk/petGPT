import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart'; // 1. นำเข้า Firebase Core
import 'firebase_options.dart'; // 2. นำเข้าไฟล์ตั้งค่าที่เราเพิ่งสร้าง

void main() async {
  // 3. จำเป็นต้องใส่บรรทัดนี้ เพื่อให้ Flutter พร้อมทำงานกับ Code ที่ต้องรอ (Async)
  WidgetsFlutterBinding.ensureInitialized();

  // 4. คำสั่งเริ่มระบบ Firebase โดยใช้ค่าจากไฟล์ firebase_options.dart
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 5. รันแอปตามปกติ
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pet Care App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const Scaffold(
        body: Center(
          // ถ้าเห็นข้อความนี้บนมือถือ แสดงว่าเชื่อมต่อสำเร็จ!
          child: Text(
            "Firebase Connected Successfully! 🎉", 
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}