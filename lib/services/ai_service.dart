import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AiService {
  // ⚠️ ข้อควรระวัง: ในแอปจริงควรเก็บ Key ในไฟล์ .env
  static const String _apiKey = 'AIzaSyA_zHzBQBKml1Vv9z30fKgCswj5eF3ux-I'; 

  // ✅ เปลี่ยน 1: ใช้ late (แปลว่าจะมีค่าแน่นอน ไม่เป็น null)
  late GenerativeModel _model;
  
  ChatSession? _chatSession; // อันนี้ยังต้อง nullable เพราะจะเริ่มก็ต่อเมื่อเลือกน้อง

  // ✅ เปลี่ยน 2: สร้าง Constructor เพื่อเตรียมสมองทันทีที่เรียกใช้ Class
  AiService() {
    _model = GenerativeModel(
      model: 'gemini-2.5-flash', 
      apiKey: _apiKey,
      // ใส่ System Prompt แบบทั่วไปไว้ก่อนเลย (สำหรับ Fun Fact)
      systemInstruction: Content.system('คุณคือผู้ช่วยดูแลสัตว์เลี้ยง ให้เกร็ดความรู้สั้นๆ'),
    );
  }

  // ฟังก์ชันเตรียมสมอง AI (แบบเจาะจงน้องสัตว์เลี้ยง)
  Future<void> initChatSession(String petId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final petDoc = await FirebaseFirestore.instance
        .collection('users').doc(user.uid)
        .collection('pets').doc(petId)
        .get();

    if (!petDoc.exists) throw Exception("ไม่พบข้อมูลสัตว์เลี้ยง");
    final data = petDoc.data()!;

    final notesQuery = await FirebaseFirestore.instance
        .collection('users').doc(user.uid)
        .collection('pets').doc(petId)
        .collection('notes')
        .orderBy('createdAt', descending: true)
        .limit(5)
        .get();
        
    String notesText = notesQuery.docs.map((e) => "- ${e['title']}: ${e['content']}").join("\n");

    final String systemPrompt = """
    คุณคือผู้ช่วยสัตวแพทย์และผู้เชี่ยวชาญด้านการดูแลสัตว์เลี้ยง (AI Assistant)
    
    [ข้อมูลสัตว์เลี้ยงที่คุณกำลังดูแล]
    - ชื่อ: ${data['name']}
    - ชนิด: ${data['species'] ?? 'ไม่ระบุ'}
    - สายพันธุ์: ${data['breed'] ?? 'ไม่ระบุ'}
    - อายุ: ${data['age'] ?? 0} ปี
    - น้ำหนัก: ${data['weight'] ?? 0} กก.
    - บันทึกช่วยจำเพิ่มเติม: 
    $notesText

    [กฎเหล็กในการตอบคำถาม]
    1. ห้ามวินิจฉัยโรคเด็ดขาด ถ้าเสี่ยงให้แนะนำไปหาหมอ
    2. ให้คำแนะนำการดูแลเบื้องต้น โภชนาการ พฤติกรรม
    3. ตอบสั้นกระชับ เป็นมิตร
    """;

    // ✅ เปลี่ยน 3: ทับค่า _model เดิมด้วยโมเดลใหม่ที่ฉลาดเรื่องน้องคนนี้โดยเฉพาะ
    _model = GenerativeModel(
      model: 'gemini-2.5-flash', 
      apiKey: _apiKey,
      systemInstruction: Content.system(systemPrompt),
    );

    _chatSession = _model.startChat(); // ไม่ต้องใส่ ! แล้ว เพราะ late รับประกันว่าไม่ null
  }

  // ฟังก์ชันขอเกร็ดความรู้สั้นๆ (Fun Fact)
  Future<String> getDailyTip() async {
    // ✅ เปลี่ยน 4: ลบเงื่อนไข if (_model == null) ทิ้งไปได้เลย!
    // เพราะ Constructor จัดการให้ตั้งแต่บรรทัดแรกแล้ว

    try {
      final prompt = "ขอ Fun Fact เกี่ยวกับสัตว์เลี้ยง 1 ข้อ สั้นๆ น่ารักๆ";
      
      // เรียกใช้ได้เลย ไม่ต้องมี ! หรือ ?
      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text ?? "ดูแลน้องดีๆ นะคะ ❤️";
    } catch (e) {
      print("AI Error: $e");
      return "วันนี้อากาศดี พาไปเดินเล่นไหม? ☀️";
    }
  }

  // ฟังก์ชันส่งข้อความ
  Future<String?> sendMessage(String message, {File? image}) async {
    if (_chatSession == null) throw Exception("Chat Session ยังไม่เริ่ม");

    try {
      late GenerateContentResponse response;

      if (image != null) {
        final imageBytes = await image.readAsBytes();
        final content = Content.multi([
          TextPart(message),
          DataPart('image/jpeg', imageBytes),
        ]);
        
        // ใช้ _model ได้เลย
        response = await _model.generateContent([content]); 
      } else {
        response = await _chatSession!.sendMessage(Content.text(message));
      }

      return response.text;
    } catch (e) {
      return "เกิดข้อผิดพลาด: ${e.toString()}";
    }
  }

  // ฟังก์ชันสรุปบทสนทนา
  Future<String?> summarizeChat(List<Map<String, dynamic>> messages) async {
    try {
      String chatHistory = messages.map((m) {
        String role = m['role'] == 'user' ? 'เจ้าของ' : 'AI';
        return "$role: ${m['text']}";
      }).join("\n");

      final prompt = """
      จงสรุปบทสนทนาต่อไปนี้ให้เป็น "บันทึกช่วยจำสั้นๆ"
      [บทสนทนา]
      $chatHistory
      """;

      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text;
    } catch (e) {
      return "ไม่สามารถสรุปข้อมูลได้: $e";
    }
  }
}