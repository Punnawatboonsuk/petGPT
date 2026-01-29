import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AiService {
  // ⚠️ ข้อควรระวัง: ในแอปจริงควรเก็บ Key ในไฟล์ .env หรือ Secure Storage
  // แต่สำหรับการเรียนรู้ ใส่ตรงนี้ไปก่อนได้ครับ
  static const String _apiKey = 'AIzaSyA_zHzBQBKml1Vv9z30fKgCswj5eF3ux-I'; 

  late GenerativeModel _model;
  ChatSession? _chatSession;

  // ฟังก์ชันเตรียมสมอง AI (ดึงข้อมูลน้องมาใส่ System Prompt)
  Future<void> initChatSession(String petId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // 1. ดึงข้อมูลน้องจาก Firestore
    final petDoc = await FirebaseFirestore.instance
        .collection('users').doc(user.uid)
        .collection('pets').doc(petId)
        .get();

    if (!petDoc.exists) throw Exception("ไม่พบข้อมูลสัตว์เลี้ยง");
    final data = petDoc.data()!;

    // 2. ดึงโน้ตล่าสุด 3 อัน (เพื่อให้ AI รู้ว่าน้องชอบอะไร หรือมีนิสัยยังไง)
    final notesQuery = await FirebaseFirestore.instance
        .collection('users').doc(user.uid)
        .collection('pets').doc(petId)
        .collection('notes')
        .orderBy('createdAt', descending: true)
        .limit(5)
        .get();
        
    String notesText = notesQuery.docs.map((e) => "- ${e['title']}: ${e['content']}").join("\n");

    // 3. สร้างคำสั่งตั้งต้น (System Instruction)
    // นี่คือส่วนที่สำคัญที่สุด! คือการบอกบทบาทให้ AI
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

    [กฎเหล็กในการตอบคำถาม (สำคัญมาก)]
    1. ห้ามวินิจฉัยโรค หรือฟันธงอาการป่วยเด็ดขาด
    2. หากผู้ใช้ถามถึงอาการผิดปกติ (เช่น ซึม, อาเจียน, มีแผล) ให้ประเมินความเสี่ยงและ "แนะนำให้ไปพบสัตวแพทย์" ทันที
    3. ให้คำแนะนำได้เฉพาะเรื่องการดูแลเบื้องต้น, โภชนาการ, พฤติกรรม, และการสังเกตอาการ
    4. ตอบด้วยน้ำเสียงเป็นมิตร สั้นกระชับ เข้าใจง่าย และให้กำลังใจเจ้าของ
    5. ถ้าวิเคราะห์รูปภาพ ให้บอกแค่สิ่งที่เห็น (เช่น 'เห็นรอยแดงบริเวณใบหู') ห้ามระบุชื่อโรค
    """;

    // 4. เริ่มต้นโมเดล Gemini Pro Vision (gemini-1.5-flash เร็วและประหยัด)
    _model = GenerativeModel(
      model: 'gemini-2.5-flash', 
      apiKey: _apiKey,
      systemInstruction: Content.system(systemPrompt),
    );

    // เริ่มห้องแชท
    _chatSession = _model.startChat();
  }

  // ฟังก์ชันส่งข้อความ
  Future<String?> sendMessage(String message, {File? image}) async {
    if (_chatSession == null) throw Exception("Chat Session ยังไม่เริ่ม");

    try {
      late GenerateContentResponse response;

      if (image != null) {
        // กรณีมีรูป: ต้องส่งแบบ Multi-modal
        final imageBytes = await image.readAsBytes();
        final content = Content.multi([
          TextPart(message),
          DataPart('image/jpeg', imageBytes), // รองรับ jpeg/png
        ]);
        
        // Gemini Chat Session ปัจจุบันยังไม่รองรับรูปภาพใน history แบบสมบูรณ์ในบาง SDK
        // ดังนั้นเราอาจใช้ _model.generateContent แทนสำหรับข้อความที่มีรูป
        response = await _model.generateContent([content]); 
        
        // *หมายเหตุ: ถ้าใช้ generateContent ข้อความนี้จะไม่ถูกจำใน history อัตโนมัติ
        // เราต้องจัดการ History เองหากต้องการ (แต่เบื้องต้นเอาแบบนี้ก่อนเพื่อให้วิเคราะห์รูปได้)
      } else {
        // กรณีข้อความล้วน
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
      // 1. แปลง history ทั้งหมดให้เป็นข้อความยาวๆ string เดียว
      String chatHistory = messages.map((m) {
        String role = m['role'] == 'user' ? 'เจ้าของ' : 'AI';
        return "$role: ${m['text']}";
      }).join("\n");

      // 2. สร้าง Prompt สั่งให้สรุป
      final prompt = """
      จงสรุปบทสนทนาต่อไปนี้ให้เป็น "บันทึกช่วยจำสั้นๆ" สำหรับเจ้าของสัตว์เลี้ยง
      - จับใจความสำคัญ เช่น อาการ, คำแนะนำ, หรือสิ่งที่ต้องทำ
      - ความยาวไม่เกิน 3-4 บรรทัด
      - ใช้ภาษาที่เป็นกันเอง เข้าใจง่าย
      
      [บทสนทนา]
      $chatHistory
      """;

      // 3. ส่งให้ AI ประมวลผล (ใช้ generateContent เพราะไม่ต้องจำ context ต่อจากนี้)
      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text;
    } catch (e) {
      return "ไม่สามารถสรุปข้อมูลได้: $e";
    }
  }
}