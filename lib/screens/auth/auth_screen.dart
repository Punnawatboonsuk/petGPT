import 'package:flutter/material.dart';
import '/services/auth_service.dart'; // import ไฟล์ service ที่เราสร้างเมื่อกี้

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  // ตัวแปรสำหรับรับค่าจากช่องกรอกข้อความ
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  
  // เรียกใช้ Service
  final AuthService _authService = AuthService();

  // สถานะหน้าจอ
  bool _isLogin = true; // true = หน้า Login, false = หน้า Register
  bool _isLoading = false; // เอาไว้หมุนๆ เวลาโหลด

  // ฟังก์ชันเมื่อกดปุ่ม Submit
  void _submitForm() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณากรอกข้อมูลให้ครบ')),
      );
      return;
    }

    setState(() => _isLoading = true); // เริ่มโหลด

    try {
      if (_isLogin) {
        // --- ส่วน Login ---
        await _authService.loginWithEmail(
          _emailController.text.trim(),
          _passwordController.text.trim(),
        );
      } else {
        // --- ส่วน Register ---
        await _authService.registerWithEmail(
          _emailController.text.trim(),
          _passwordController.text.trim(),
        );
      }
      
      // ถ้าผ่านฉลุย
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_isLogin ? 'ยินดีต้อนรับกลับ!' : 'สมัครสมาชิกสำเร็จ!')),
        );
        // TODO: ตรงนี้เดี๋ยวเราจะใส่คำสั่งให้เปลี่ยนหน้าไปหน้า Home
        // Navigator.of(context).pushReplacement(MaterialPageRoute(...));
      }

    } catch (e) {
      // ถ้ามี Error (เช่น รหัสผิด)
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('เกิดข้อผิดพลาด: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false); // หยุดโหลด
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isLogin ? 'เข้าสู่ระบบ' : 'สมัครสมาชิกใหม่')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // --- ช่องกรอก Email ---
            TextField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: 'อีเมล',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 10),

            // --- ช่องกรอก Password ---
            TextField(
              controller: _passwordController,
              decoration: const InputDecoration(
                labelText: 'รหัสผ่าน',
                border: OutlineInputBorder(),
              ),
              obscureText: true, // ปิดบังตัวอักษร
            ),
            const SizedBox(height: 20),

            // --- ปุ่มกด Submit ---
            _isLoading
                ? const CircularProgressIndicator() // ถ้าโหลดอยู่ให้หมุนๆ
                : ElevatedButton(
                    onPressed: _submitForm,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50), // ปุ่มเต็มความกว้าง
                    ),
                    child: Text(_isLogin ? 'เข้าสู่ระบบ' : 'สมัครสมาชิก'),
                  ),

            // --- ปุ่มสลับโหมด Login/Register ---
            TextButton(
              onPressed: () {
                setState(() {
                  _isLogin = !_isLogin; // สลับค่า true/false
                });
              },
              child: Text(_isLogin
                  ? 'ยังไม่มีบัญชี? สมัครสมาชิก'
                  : 'มีบัญชีแล้ว? เข้าสู่ระบบ'),
            ),
          ],
        ),
      ),
    );
  }
}