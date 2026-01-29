import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart'; // แสดงผล Markdown สวยๆ
import 'package:image_picker/image_picker.dart';
import '../../services/ai_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
class ChatScreen extends StatefulWidget {
  final String petId;
  final String petName; // รับชื่อน้องมาโชว์ที่หัวข้อ

  const ChatScreen({super.key, required this.petId, required this.petName});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final AiService _aiService = AiService();
  final TextEditingController _textCtrl = TextEditingController();
  final List<Map<String, dynamic>> _messages = []; // เก็บประวัติแชทเพื่อโชว์ในหน้าจอ
  bool _isLoading = true; // เริ่มมาโหลดก่อนเลย (เตรียมสมอง AI)
  File? _selectedImage;

  @override
  void initState() {
    super.initState();
    _initializeChat();
  }

  // เริ่มต้นเตรียมข้อมูลให้น้อง AI
  Future<void> _initializeChat() async {
    try {
      await _aiService.initChatSession(widget.petId);
      
      // เพิ่มข้อความต้อนรับจากระบบ
      setState(() {
        _messages.add({
          'role': 'ai',
          'text': 'สวัสดีครับ ผมคือผู้ช่วย AI ของน้อง ${widget.petName} มีเรื่องสุขภาพหรือการดูแลน้องปรึกษาผมได้เลยครับ (แต่ถ้าอาการหนัก อย่าลืมพาน้องไปหาหมอนะครับ)',
        });
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _messages.add({'role': 'error', 'text': 'เชื่อมต่อ AI ไม่สำเร็จ: $e'});
        _isLoading = false;
      });
    }
  }

  // ฟังก์ชันส่งข้อความ
  Future<void> _sendMessage() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty && _selectedImage == null) return;

    // 1. โชว์ข้อความฝั่งเราก่อน
    setState(() {
      _messages.add({
        'role': 'user',
        'text': text,
        'image': _selectedImage, // เก็บรูปไว้โชว์ด้วย
      });
      _isLoading = true; // หมุนๆ รอ AI ตอบ
    });

    _textCtrl.clear();
    final imageToSend = _selectedImage; // เก็บตัวแปรไว้ส่ง
    setState(() => _selectedImage = null); // เคลียร์รูปในจอ

    // 2. ส่งให้ AI คิด
    final response = await _aiService.sendMessage(text, image: imageToSend);

    // 3. โชว์คำตอบ AI
    setState(() {
      _messages.add({
        'role': 'ai',
        'text': response ?? 'ขออภัย ระบบขัดข้อง',
      });
      _isLoading = false;
    });
  }

  // เลือกรูป
  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => _selectedImage = File(picked.path));
    }
  }

  // ฟังก์ชันสรุปและบันทึก Note
  Future<void> _summarizeAndSaveNote() async {
    if (_messages.isEmpty) return;

    // โชว์ Loading
    showDialog(
      context: context, 
      barrierDismissible: false,
      builder: (c) => const Center(child: CircularProgressIndicator())
    );

    try {
      // 1. ให้ AI สรุปข้อมูล
      final summary = await _aiService.summarizeChat(_messages);
      
      // ปิด Loading
      if (mounted) Navigator.pop(context);

      if (summary == null) return;

      // 2. เด้ง Dialog ให้ User ตรวจสอบ/แก้ไขก่อนบันทึก
      TextEditingController titleCtrl = TextEditingController(text: "สรุปคำแนะนำจาก AI");
      TextEditingController contentCtrl = TextEditingController(text: summary);

      if (!mounted) return;
      
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("บันทึกคำแนะนำ 📌"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: "หัวข้อ", hintText: "เช่น อาการท้องเสีย"),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: contentCtrl,
                decoration: const InputDecoration(labelText: "รายละเอียด", border: OutlineInputBorder()),
                maxLines: 4,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context), 
              child: const Text("ยกเลิก")
            ),
            ElevatedButton(
              onPressed: () async {
                // 3. บันทึกลง Firestore (collection 'notes' ของน้อง)
                final user = FirebaseAuth.instance.currentUser;
                if (user != null) {
                  await FirebaseFirestore.instance
                      .collection('users').doc(user.uid)
                      .collection('pets').doc(widget.petId)
                      .collection('notes')
                      .add({
                        'title': titleCtrl.text,
                        'content': contentCtrl.text,
                        'color': 0xFFBBDEFB, // สีฟ้าอ่อน (ค่าสีแบบ int) หรือจะสุ่มสีเอาก็ได้
                        'createdAt': FieldValue.serverTimestamp(),
                      });
                  
                  if (mounted) {
                    Navigator.pop(context); // ปิด Dialog
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("บันทึกเรียบร้อย! AI จะจำเรื่องนี้ได้ในครั้งหน้า"))
                    );
                  }
                }
              },
              child: const Text("บันทึก"),
            ),
          ],
        ),
      );

    } catch (e) {
      if (mounted) Navigator.pop(context); // ปิด Loading ถ้า Error
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("เกิดข้อผิดพลาด: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('คุยกับผู้ช่วยของ ${widget.petName}'),
        actions: [
          // ปุ่มบันทึกสรุป
          IconButton(
            icon: const Icon(Icons.save_as, color: Colors.deepPurple),
            tooltip: "สรุปและบันทึก",
            onPressed: _messages.length > 1 ? _summarizeAndSaveNote : null, // ถ้ายังไม่คุย ปุ่มจะกดไม่ได้
          ),
        ],
      ),
      body: Column(
        children: [
          // --- ส่วนรายการข้อความ (Chat List) ---
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                final isUser = msg['role'] == 'user';
                
                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.all(12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                    decoration: BoxDecoration(
                      color: isUser ? Colors.blue[100] : Colors.grey[200],
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ถ้ามีรูป ให้โชว์รูปด้วย
                        if (msg['image'] != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8.0),
                            child: Image.file(msg['image'] as File, height: 150, fit: BoxFit.cover),
                          ),
                        // ข้อความ (ใช้ Markdown เพื่อความสวยงาม)
                        isUser 
                          ? Text(msg['text'], style: const TextStyle(fontSize: 16))
                          : MarkdownBody(data: msg['text']),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // --- Loading Indicator ---
          if (_isLoading) const LinearProgressIndicator(),

          // --- ส่วนพิมพ์ข้อความ (Input Area) ---
          Container(
            padding: const EdgeInsets.all(10),
            color: Colors.white,
            child: Column(
              children: [
                // แสดงรูปเล็กๆ ถ้ามีการเลือกค้างไว้
                if (_selectedImage != null)
                  Row(
                    children: [
                      Stack(
                        children: [
                          Image.file(_selectedImage!, height: 60, width: 60, fit: BoxFit.cover),
                          Positioned(
                            right: 0, top: 0,
                            child: InkWell(
                              onTap: () => setState(() => _selectedImage = null),
                              child: const CircleAvatar(radius: 10, backgroundColor: Colors.red, child: Icon(Icons.close, size: 12, color: Colors.white)),
                            ),
                          )
                        ],
                      ),
                      const SizedBox(width: 10),
                      const Text("กำลังจะส่งรูปนี้ให้ AI..."),
                    ],
                  ),
                
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.add_photo_alternate, color: Colors.blue),
                      onPressed: _isLoading ? null : _pickImage,
                    ),
                    Expanded(
                      child: TextField(
                        controller: _textCtrl,
                        decoration: const InputDecoration(
                          hintText: 'ถามอาการ หรือขอคำแนะนำ...',
                          border: InputBorder.none,
                        ),
                        enabled: !_isLoading,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.send, color: Colors.blue),
                      onPressed: _isLoading ? null : _sendMessage,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}