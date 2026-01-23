import 'dart:io'; // สำหรับจัดการไฟล์รูป
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart'; // ตัวเลือกรูป
import 'package:firebase_storage/firebase_storage.dart'; // ที่เก็บรูป
import 'package:cloud_firestore/cloud_firestore.dart'; // ฐานข้อมูล
import 'package:firebase_auth/firebase_auth.dart'; // ยืนยันตัวตน

class AddPetScreen extends StatefulWidget {
  const AddPetScreen({super.key});

  @override
  State<AddPetScreen> createState() => _AddPetScreenState();
}

class _AddPetScreenState extends State<AddPetScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _speciesController = TextEditingController(); // เช่น หมา, แมว
  final _breedController = TextEditingController(); // สายพันธุ์
  final _ageController = TextEditingController();
  final _weightController = TextEditingController();

  File? _selectedImage; // ตัวแปรเก็บไฟล์รูปที่เลือกจากเครื่อง
  bool _isLoading = false;

  // ฟังก์ชันเลือกรูป
  Future<void> _pickImage() async {
    final picker = ImagePicker();
    // เลือกจาก Gallery
    final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 50);

    if (pickedFile != null) {
      setState(() {
        _selectedImage = File(pickedFile.path);
      });
    }
  }

  // ฟังก์ชันบันทึกข้อมูล
  Future<void> _savePet() async {
    if (!_formKey.currentState!.validate()) return; // เช็คว่ากรอกครบไหม
    if (_selectedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('กรุณาเลือกรูปโปรไฟล์ให้น้องด้วยครับ')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // 1. อัปโหลดรูปไปที่ Firebase Storage
      // ตั้งชื่อไฟล์ให้ไม่ซ้ำ: pets/user_id/timestamp.jpg
      final String fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('pets/${user.uid}/$fileName');
      
      await storageRef.putFile(_selectedImage!);
      final imageUrl = await storageRef.getDownloadURL(); // ได้ลิ้งค์รูปมาใช้งาน

      // 2. บันทึกข้อมูลลง Firestore (Sub-collection)
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('pets')
          .add({
        'name': _nameController.text,
        'species': _speciesController.text, // สุนัข/แมว
        'breed': _breedController.text,
        'age': int.tryParse(_ageController.text) ?? 0,
        'weight': double.tryParse(_weightController.text) ?? 0.0,
        'imageUrl': imageUrl, // เก็บลิ้งค์รูป
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        Navigator.pop(context); // ปิดหน้านี้ กลับไปหน้า Home
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('เพิ่มน้องเรียบร้อยแล้ว!')),
        );
      }
    } catch (e) {
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('เกิดข้อผิดพลาด: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("เพิ่มสัตว์เลี้ยงตัวใหม่")),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView( // เผื่อคีย์บอร์ดบัง
              padding: const EdgeInsets.all(16.0),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    // --- ส่วนเลือกรูปภาพ ---
                    GestureDetector(
                      onTap: _pickImage,
                      child: CircleAvatar(
                        radius: 60,
                        backgroundColor: Colors.grey[300],
                        backgroundImage: _selectedImage != null
                            ? FileImage(_selectedImage!)
                            : null,
                        child: _selectedImage == null
                            ? const Icon(Icons.camera_alt, size: 40, color: Colors.grey)
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text("แตะเพื่อเลือกรูปโปรไฟล์"),
                    const SizedBox(height: 20),

                    // --- ฟอร์มกรอกข้อมูล ---
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(labelText: 'ชื่อน้อง *'),
                      validator: (value) => value!.isEmpty ? 'กรุณากรอกชื่อ' : null,
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _speciesController,
                            decoration: const InputDecoration(labelText: 'ชนิด (เช่น สุนัข, แมว)'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _breedController,
                            decoration: const InputDecoration(labelText: 'สายพันธุ์'),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _ageController,
                            decoration: const InputDecoration(labelText: 'อายุ (ปี)'),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _weightController,
                            decoration: const InputDecoration(labelText: 'น้ำหนัก (กก.)'),
                            keyboardType: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),
                    
                    // --- ปุ่มบันทึก ---
                    ElevatedButton(
                      onPressed: _savePet,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                      ),
                      child: const Text('บันทึกข้อมูล'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}