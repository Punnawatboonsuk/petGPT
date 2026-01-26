import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart'; // เลือกไฟล์
import 'package:firebase_storage/firebase_storage.dart'; // เก็บไฟล์
import 'package:cloud_firestore/cloud_firestore.dart'; // เก็บข้อมูล
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart'; // เปิดลิ้งค์

class PetDocumentsScreen extends StatefulWidget {
  final String petId; // รับแค่ ID น้องมา

  const PetDocumentsScreen({super.key, required this.petId});

  @override
  State<PetDocumentsScreen> createState() => _PetDocumentsScreenState();
}

class _PetDocumentsScreenState extends State<PetDocumentsScreen> {
  bool _isUploading = false;

  // ฟังก์ชันเลือกและอัปโหลดไฟล์
  Future<void> _pickAndUploadFile() async {
    // 1. เลือกไฟล์
    FilePickerResult? result = await FilePicker.platform.pickFiles();

    if (result != null) {
      setState(() => _isUploading = true);
      
      try {
        // ไฟล์ที่เลือก
        File file = File(result.files.single.path!);
        String fileName = result.files.single.name;
        String fileExt = result.files.single.extension ?? 'file';
        
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) return;

        // 2. อัปโหลดขึ้น Storage
        // Path: pets/{uid}/{petId}/files/{filename}
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('pets/${user.uid}/${widget.petId}/documents/$fileName');
        
        await storageRef.putFile(file);
        String downloadUrl = await storageRef.getDownloadURL();

        // 3. บันทึกข้อมูลลง Firestore
        await FirebaseFirestore.instance
            .collection('users').doc(user.uid)
            .collection('pets').doc(widget.petId)
            .collection('documents') // Sub-collection ใหม่
            .add({
              'name': fileName,
              'url': downloadUrl,
              'type': ['jpg', 'png', 'jpeg'].contains(fileExt.toLowerCase()) ? 'image' : 'doc',
              'uploadedAt': FieldValue.serverTimestamp(),
            });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('อัปโหลดสำเร็จ!')));
        }

      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('เกิดข้อผิดพลาด: $e')));
        }
      } finally {
        if (mounted) setState(() => _isUploading = false);
      }
    }
  }

  // ฟังก์ชันลบไฟล์
  Future<void> _deleteFile(String docId, String fileName) async {
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ลบไฟล์?'),
        content: Text('ต้องการลบ $fileName ใช่หรือไม่?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ยกเลิก')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('ลบ', style: TextStyle(color: Colors.red))),
        ],
      )
    ) ?? false;

    if (confirm) {
      final user = FirebaseAuth.instance.currentUser;
      // 1. ลบจาก Firestore
      await FirebaseFirestore.instance
          .collection('users').doc(user!.uid)
          .collection('pets').doc(widget.petId)
          .collection('documents').doc(docId)
          .delete();
      
      // 2. ลบไฟล์จริงจาก Storage (ถ้าต้องการทำแบบสมบูรณ์ต้องลบด้วย แต่เพื่อความง่ายข้ามไปก่อนได้)
      // การลบใน Storage ต้องระบุ Path ให้เป๊ะๆ ซึ่งเราไม่ได้เก็บ Path ไว้ในตัวอย่างนี้
    }
  }

  // ฟังก์ชันเปิดไฟล์
  // ฟังก์ชันเปิดไฟล์ (ฉบับปรับปรุง)
  Future<void> _openFile(String url) async {
    try {
      final Uri uri = Uri.parse(url);
      
      // สั่งเปิดด้วย "External Application" (Browser/PDF Viewer ของเครื่อง) ทันที
      // โดยไม่ต้องเช็ค canLaunchUrl ให้เสียเวลา
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw 'ไม่สามารถเปิดไฟล์ได้';
      }
    } catch (e) {
      // ถ้าเปิดไม่ได้ ให้แสดงข้อความแจ้งเตือนด้านล่าง
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาดในการเปิดไฟล์: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text("แฟ้มเอกสารของน้อง 📁")),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isUploading ? null : _pickAndUploadFile,
        icon: _isUploading 
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
            : const Icon(Icons.upload_file),
        label: Text(_isUploading ? "กำลังอัปโหลด..." : "เพิ่มไฟล์"),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users').doc(user!.uid)
            .collection('pets').doc(widget.petId)
            .collection('documents')
            .orderBy('uploadedAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
             return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.folder_open, size: 80, color: Colors.grey),
                  SizedBox(height: 10),
                  Text("ยังไม่มีเอกสาร", style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          return ListView.builder(
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var data = snapshot.data!.docs[index];
              var docId = data.id;
              var fileData = data.data() as Map<String, dynamic>;

              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: fileData['type'] == 'image' ? Colors.orange[100] : Colors.blue[100],
                    child: Icon(
                      fileData['type'] == 'image' ? Icons.image : Icons.description,
                      color: fileData['type'] == 'image' ? Colors.orange : Colors.blue,
                    ),
                  ),
                  title: Text(fileData['name'] ?? 'ไม่มีชื่อไฟล์', maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text("แตะเพื่อเปิดดู"),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete, color: Colors.grey),
                    onPressed: () => _deleteFile(docId, fileData['name']),
                  ),
                  onTap: () => _openFile(fileData['url']),
                ),
              );
            },
          );
        },
      ),
    );
  }
}