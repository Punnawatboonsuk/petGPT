import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  Future<void> _changePassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;
    final oldPassword = _oldPasswordController.text.trim();
    final newPassword = _newPasswordController.text.trim();

    if (user != null && email != null) {
      try {
        // 1. สร้าง Credential จากรหัสเก่าที่ User กรอก
        AuthCredential credential = EmailAuthProvider.credential(
          email: email,
          password: oldPassword,
        );

        // 2. Re-authenticate: เช็คว่ารหัสเก่าถูกไหม?
        await user.reauthenticateWithCredential(credential);

        // 3. ถ้าผ่าน -> สั่งเปลี่ยนรหัส
        await user.updatePassword(newPassword);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('เปลี่ยนรหัสผ่านสำเร็จ!')),
          );
          Navigator.pop(context); // ปิดหน้านี้กลับไปหน้า Home
        }
      } on FirebaseAuthException catch (e) {
        String errorMessage = 'เกิดข้อผิดพลาด';
        if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
          errorMessage = 'รหัสผ่านเก่าไม่ถูกต้อง';
        } else if (e.code == 'weak-password') {
          errorMessage = 'รหัสผ่านใหม่ต้องมีความยาว 6 ตัวขึ้นไป';
        }
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMessage), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("เปลี่ยนรหัสผ่าน")),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _oldPasswordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: "รหัสผ่านเดิม"),
                validator: (val) => val!.isEmpty ? 'กรุณากรอกรหัสเดิม' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _newPasswordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: "รหัสผ่านใหม่"),
                validator: (val) => val!.length < 6 ? 'รหัสต้องมี 6 ตัวขึ้นไป' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _confirmPasswordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: "ยืนยันรหัสผ่านใหม่"),
                validator: (val) {
                  if (val != _newPasswordController.text) return 'รหัสผ่านไม่ตรงกัน';
                  return null;
                },
              ),
              const SizedBox(height: 20),
              _isLoading 
                  ? const CircularProgressIndicator()
                  : ElevatedButton(
                      onPressed: _changePassword,
                      child: const Text("ยืนยันการเปลี่ยนรหัส"),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}