import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/auth_service.dart';
import '../../services/ai_service.dart'; // อย่าลืม import AI Service
import '../pet/add_pet_screen.dart';
import '../pet/pet_detail_screen.dart';
import '../auth/change_password_screen.dart';

// 1. เปลี่ยนเป็น StatefulWidget
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // ตัวแปรเก็บ Future ของ Fun Fact (เพื่อไม่ให้โหลดซ้ำตอน Scroll)
  late Future<String> _reminderFuture;
  late Future<String> _dailyTipFuture;
  final AiService _aiService = AiService(); // เรียกใช้ AI

  @override
  void initState() {
    super.initState();
    // โหลดทั้ง 2 อย่างพร้อมกัน
    _dailyTipFuture = _aiService.getDailyTip();
    
    // ต้องส่ง uid ไปด้วย (ถ้า user login แล้ว)
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _reminderFuture = _aiService.getPersonalizedReminder(user.uid);
    } else {
      _reminderFuture = Future.value("กรุณาเข้าสู่ระบบ");
    }
  }

  // ฟังก์ชัน Refresh (รีเฟรชทั้งคู่)
  void _refreshTip() {
    setState(() {
      _dailyTipFuture = _aiService.getDailyTip();
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        _reminderFuture = _aiService.getPersonalizedReminder(user.uid);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final authService = AuthService();

    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text("สัตว์เลี้ยงของฉัน"),
        centerTitle: true,
        leading: PopupMenuButton<String>(
          icon: const Icon(Icons.account_circle, size: 30, color: Color.fromARGB(255, 70, 174, 77)),
          onSelected: (value) async {
             // ... (Logic เดิมของ Logout/Change Password) ...
             if (value == 'change_password') {
               Navigator.push(context, MaterialPageRoute(builder: (context) => const ChangePasswordScreen()));
             } else if (value == 'logout') {
               // ... Dialog Logout เดิม ...
                bool confirm = await showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('ยืนยัน'),
                  content: const Text('ต้องการออกจากระบบหรือไม่?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ยกเลิก')),
                    TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('ออก', style: TextStyle(color: Colors.red))),
                  ],
                ),
              ) ?? false;
              if (confirm) await authService.signOut();
             }
          },
          itemBuilder: (context) {
             // ... (Menu Item เดิม) ...
             bool isEmailUser = user?.providerData.any((info) => info.providerId == 'password') ?? false;
             return [
               if (isEmailUser) const PopupMenuItem(value: 'change_password', child: Text("เปลี่ยนรหัสผ่าน")),
               const PopupMenuItem(value: 'logout', child: Text("ออกจากระบบ")),
             ];
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle, size: 30, color: Colors.green),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const AddPetScreen())),
          ),
          const SizedBox(width: 10),
        ],
      ),
      
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users').doc(user?.uid).collection('pets')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          
          final pets = snapshot.data?.docs ?? [];

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                // ส่วน GridView สัตว์เลี้ยง (เหมือนเดิม)
                if (pets.isEmpty)
                   _buildEmptyState()
                else
                  GridView.builder(
                    padding: const EdgeInsets.all(16),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2, crossAxisSpacing: 16, mainAxisSpacing: 16, childAspectRatio: 0.85,
                    ),
                    itemCount: pets.length,
                    itemBuilder: (context, index) {
                      var petData = pets[index].data() as Map<String, dynamic>;
                      return _buildPetCard(context, petData, pets[index].id);
                    },
                  ),

                const SizedBox(height: 20),
                
                // 3. เรียกใช้ Widget AI Tip ตัวใหม่
                _buildAITipSection(), 
                
                const SizedBox(height: 15),

                // 2. อันใหม่ ✅ (เตือนส่วนตัว)
                _buildReminderSection(),
                
                const SizedBox(height: 30),
              ],
            ),
          );
        },
      ),
    );
  }

  // Widget แสดง Fun Fact จาก AI (ใช้ FutureBuilder)
  Widget _buildAITipSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.auto_awesome, color: Colors.purple), // เปลี่ยนไอคอนให้ดูเป็น AI
                  SizedBox(width: 8),
                  Text("รู้หรือไม่? (by AI)", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                ],
              ),
              // ปุ่ม Refresh ขอเรื่องใหม่
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.grey),
                onPressed: _refreshTip,
                tooltip: "ขอเรื่องใหม่",
              ),
            ],
          ),
          const SizedBox(height: 10),
          
          // กล่องแสดงข้อความ
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.purple[50]!, Colors.white], // สีม่วงอ่อนสื่อถึง AI
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.purple[100]!),
              boxShadow: [
                BoxShadow(color: Colors.grey.withValues(), blurRadius: 10, offset: const Offset(0, 5)),
              ],
            ),
            child: FutureBuilder<String>(
              future: _dailyTipFuture, // รอข้อมูลจาก AI
              builder: (context, snapshot) {
                // 1. กำลังโหลด (แสดง Shimmer หรือ Loading หมุนๆ)
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Column(
                    children: const [
                      CircularProgressIndicator(strokeWidth: 2),
                      SizedBox(height: 10),
                      Text("AI กำลังค้นหาเกร็ดความรู้...", style: TextStyle(color: Colors.grey)),
                    ],
                  );
                }

                // 2. ถ้ามี Error หรือไม่มีข้อมูล
                if (snapshot.hasError) {
                 
                  return Container(
                    padding: const EdgeInsets.all(8),
                    color: Colors.red[50],
                    child: Text(
                      "Error: ${snapshot.error}", 
                      style: const TextStyle(color: Colors.red),
                    ),
                  );
                }

                // 3. แสดงข้อมูลที่ได้จาก AI
                return Column(
                  children: [
                    const Text("💡", style: TextStyle(fontSize: 40)), // ไอคอนหลอดไฟ
                    const SizedBox(height: 10),
                    Text(
                      snapshot.data ?? "",
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Colors.indigo, height: 1.5),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildReminderSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.notifications_active, color: Colors.orange), // ไอคอนกระดิ่งเตือน
              SizedBox(width: 8),
              Text("AI ช่วยเตือน (Personal)", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.orange[50]!, Colors.white], // สีส้มสื่อถึงการแจ้งเตือน/ความสำคัญ
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.orange[100]!),
              boxShadow: [
                BoxShadow(color: Colors.grey.withValues(), blurRadius: 10, offset: const Offset(0, 5)),
              ],
            ),
            child: FutureBuilder<String>(
              future: _reminderFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Text("AI กำลังเช็คสุขภาพน้องๆ...", style: TextStyle(color: Colors.grey));
                }
                if (snapshot.hasError) {
                  return const Text("ระบบขัดข้องชั่วคราว");
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("🔔", style: TextStyle(fontSize: 30)),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Text(
                        snapshot.data ?? "",
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.orange[900], height: 1.4),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ... (ฟังก์ชัน _buildEmptyState และ _buildPetCard ของเดิม ใช้ต่อได้เลย ไม่ต้องแก้) ...
  Widget _buildEmptyState() {
     // ... (เหมือนเดิม)
      return Center(
      child: Column(
        children: const [
          SizedBox(height: 50),
          Icon(Icons.pets, size: 80, color: Colors.grey),
          SizedBox(height: 10),
          Text("ยังไม่มีสัตว์เลี้ยง", style: TextStyle(fontSize: 18, color: Colors.grey)),
          Text("กดปุ่ม + มุมขวาบนเพื่อเพิ่มน้อง", style: TextStyle(color: Colors.grey)),
          SizedBox(height: 30),
        ],
      ),
    );
  }
  
  Widget _buildPetCard(BuildContext context, Map<String, dynamic> data, String petId) {
     // ... (เหมือนเดิม)
      return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)), // ปรับให้มนขึ้น
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.push(context, MaterialPageRoute(builder: (context) => PetDetailScreen(petId: petId)));
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: data['imageUrl'] != null && data['imageUrl'].isNotEmpty
                  ? Image.network(
                      data['imageUrl'],
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(color: Colors.grey[200], child: const Center(child: CircularProgressIndicator(strokeWidth: 2)));
                      },
                      errorBuilder: (context, error, stackTrace) => Container(color: Colors.grey[200], child: const Icon(Icons.pets, color: Colors.grey)),
                    )
                  : Container(color: Colors.grey[200], child: const Icon(Icons.pets, size: 50, color: Colors.grey)),
            ),
            Container(
              padding: const EdgeInsets.all(12),
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, // จัดชิดซ้าย
                children: [
                  Text(
                    data['name'] ?? 'ไม่มีชื่อ',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.cake, size: 12, color: Colors.orange[300]),
                      const SizedBox(width: 4),
                      Text("${data['age'] ?? 0} ปี", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                      const Spacer(),
                      // เพิ่ม Tag เล็กๆ บอกชนิด
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green[50],
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(data['species'] ?? '', style: TextStyle(fontSize: 10, color: Colors.green[800])),
                      )
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}