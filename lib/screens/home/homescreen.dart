import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '/services/auth_service.dart';
import '/screens/pet/add_pet_screen.dart';
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // ดึงข้อมูล User คนปัจจุบันออกมา
    final user = FirebaseAuth.instance.currentUser;
    final authService = AuthService();

    return Scaffold(
      appBar: AppBar(
        title: const Text("รายการสัตว์เลี้ยง"),
        actions: [
          // ปุ่ม Logout
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await authService.signOut();
              // ไม่ต้องสั่ง Navigate.pop นะครับ เดี๋ยว main.dart จัดการเอง
            },
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.pets, size: 80, color: Colors.orange),
            const SizedBox(height: 20),
            const Text(
              "ยินดีต้อนรับเจ้าของสัตว์เลี้ยง!",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Text(
              "เข้าสู่ระบบโดย: ${user?.email}", // แสดง Email เพื่อเช็คความถูกต้อง
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 30),
            ElevatedButton.icon(
              onPressed: () {Navigator.push(context,MaterialPageRoute(builder: (context) => const AddPetScreen()),);},
              icon: const Icon(Icons.add),
              label: const Text("เพิ่มสัตว์เลี้ยงตัวใหม่"),
            )
          ],
        ),
      ),
    );
  }
}