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
      final prompt = "ขอ Fun Fact เกี่ยวกับสัตว์เลี้ยง 1 ข้อ สั้นๆ น่ารักๆ หรือคำเตือนเล็กๆน้อยๆในการดูแลสัตว์เลี้ยง เช่น วันนี้เปลี่ยนน้ำ เก็บอึรึยังก็ได้";
      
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
  // ฟังก์ชันวิเคราะห์สัตว์เลี้ยงทั้งหมดแล้วแจ้งเตือน (Personalized Reminder)
  Future<String> getPersonalizedReminder(String uid) async {
    try {
      // 1. ดึงข้อมูลสัตว์เลี้ยงทั้งหมด
      final petsSnapshot = await FirebaseFirestore.instance
          .collection('users').doc(uid).collection('pets')
          .get();

      if (petsSnapshot.docs.isEmpty) return "รีบเพิ่มน้องๆ เข้ามานะ AI รอช่วยดูแลอยู่จ้า 🐶🐱";

      // 2. เตรียมข้อมูลสรุปของน้องแต่ละตัว (ชื่อ + น้ำหนัก + โน้ตล่าสุด)
      String allPetsSummary = "";
      
      for (var doc in petsSnapshot.docs) {
        final data = doc.data();
        
        // ดึงโน้ตล่าสุด 1 อัน (เพื่อดูว่ามีอะไรน่าห่วงไหม)
        final notesSnapshot = await doc.reference.collection('notes')
            .orderBy('createdAt', descending: true)
            .limit(1)
            .get();
        
        String lastNote = notesSnapshot.docs.isNotEmpty 
            ? notesSnapshot.docs.first['title'] + ": " + notesSnapshot.docs.first['content'] 
            : "ไม่มีบันทึก";

        allPetsSummary += "- ชื่อ: ${data['name']} (${data['species']}), น้ำหนัก: ${data['weight']}กก., โน้ตล่าสุด: $lastNote\n";
      }

      // 3. สร้าง Prompt สั่ง AI
      final prompt = """
      นี่คือรายชื่อสัตว์เลี้ยงและบันทึกล่าสุดของฉัน:
      $allPetsSummary

      โจทย์:
      1. วิเคราะห์ข้อมูลสุขภาพ (เช่น น้ำหนัก) และโน้ตล่าสุด
      2. เลือก "1 ตัว" ที่น่าเป็นห่วงที่สุด หรือควรได้รับความสนใจ
      3. เขียน "ข้อความเตือนสั้นๆ" (Reminder) ถึงเจ้าของ
      - เช่น ถ้าน้ำหนักเยอะ ให้เตือนเรื่องลดความอ้วน/เดินเล่น
      - ถ้าโน้ตบอกว่าป่วย ให้เตือนเรื่องกินยา/หาหมอ
      - ถ้าปกติทุกคน ให้ชมว่าเลี้ยงดีมาก หรือเตือนเรื่องวัคซีนทั่วไป
      - ความยาวไม่เกิน 2 บรรทัด
      - ใส่อารมณ์เป็นห่วงเป็นใย น่ารักๆ
      - ไม่ต้องเกริ่นนำ ให้ตอบข้อความเตือนมาเลย
      """;

      // 4. ส่งให้ AI คิด (ใช้ _model ตัวเดิมได้เลยเพราะเรา initialize ใน constructor แล้ว)
      final response = await _model.generateContent([Content.text(prompt)]);
      return response.text ?? "ดูแลเด็กๆ ให้แข็งแรงนะค๊าบ 🥰";

    } catch (e) {
      print("Reminder Error: $e");
      return "อย่าลืมเช็คสุขภาพน้องๆ ประจำปีด้วยนะครับ 🏥";
    }
  }
}