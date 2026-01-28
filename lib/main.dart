import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart'; // 1. นำเข้า Firebase Core
import 'firebase_options.dart'; // 2. นำเข้าไฟล์ตั้งค่าที่เราเพิ่งสร้าง
import 'screens/auth/auth_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'screens/home/homescreen.dart';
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pet Care App',
      theme: ThemeData(
        primarySwatch: Colors.orange, // เปลี่ยนสีธีมหน่อยให้เข้ากับสัตว์เลี้ยง
        useMaterial3: true,
      ),
      // จุดเปลี่ยนสำคัญอยู่ตรงนี้ครับ!
      home: const AuthWrapper(), 
    );
  }
}

// สร้าง Widget ตัวกลางสำหรับเช็คสถานะ
class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    // StreamBuilder จะคอยฟังการเปลี่ยนแปลงของ authStateChanges
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // 1. ถ้ากำลังโหลดข้อมูล (เช่น เช็คเน็ตอยู่)
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        // 2. ถ้ามีข้อมูล User (แปลว่าล็อกอินอยู่) -> ไปหน้า Home
        if (snapshot.hasData) {
          return const HomeScreen();
        }

        // 3. ถ้าไม่มีข้อมูล (ยังไม่ล็อกอิน) -> ไปหน้า Login
        return const AuthScreen();
      },
    );
  }
}


