import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/auth_service.dart';
import '../pet/add_pet_screen.dart';
import '../pet/pet_detail_screen.dart';
import '../auth/change_password_screen.dart';
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  
 

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final authService = AuthService();

    return Scaffold(
     appBar: AppBar(
        title: const Text("สัตว์เลี้ยงของฉัน"),
        centerTitle: true,
        
        // --- 1. เปลี่ยนจาก IconButton ธรรมดา เป็น PopupMenuButton ---
        leading: PopupMenuButton<String>(
          // เปลี่ยนไอคอนเป็นรูปคน หรือรูปเฟือง เพื่อสื่อว่าเป็นเมนูบัญชี
          icon: const Icon(Icons.account_circle, size: 30, color: Color.fromARGB(255, 70, 174, 77)), 
          tooltip: 'จัดการบัญชี',
          
          // เมื่อเลือกเมนู
          onSelected: (value) async {
            if (value == 'change_password') {
              // ไปหน้าเปลี่ยนรหัสผ่าน
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ChangePasswordScreen()),
              );
            } else if (value == 'logout') {
              // โค้ด Logout เดิม (ย้ายมาไว้ตรงนี้)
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

              if (confirm) {
                await authService.signOut();
              }
            }
          },
          
          // สร้างรายการเมนู
          itemBuilder: (BuildContext context) {
            // เช็คว่า User ล็อกอินด้วย Google หรือไม่?
            // (ถ้าใช้ Google จะไม่มี providerId เป็น 'password' แต่จะเป็น 'google.com')
            bool isEmailUser = user?.providerData.any((info) => info.providerId == 'password') ?? false;

            return [
              // 1. เมนูเปลี่ยนรหัส (แสดงเฉพาะคนที่ล็อกอินด้วย Email)
              if (isEmailUser)
                const PopupMenuItem(
                  value: 'change_password',
                  child: Row(
                    children: [
                      Icon(Icons.vpn_key, color: Colors.grey),
                      SizedBox(width: 8),
                      Text("เปลี่ยนรหัสผ่าน"),
                    ],
                  ),
                ),
              
              // 2. เมนูออกจากระบบ (มีเสมอ)
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.red),
                    SizedBox(width: 8),
                    Text("ออกจากระบบ"),
                  ],
                ),
              ),
            ];
          },
        ),
        
        // --- 2. ส่วน Actions (ปุ่มเพิ่มสัตว์เลี้ยง) เหมือนเดิม ---
        actions: [
          IconButton(
            icon: const Icon(Icons.add_circle, size: 30, color: Colors.green),
            tooltip: 'เพิ่มสัตว์เลี้ยง',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AddPetScreen()),
              );
            },
          ),
          const SizedBox(width: 10),
        ],
      ),
      
      // 3. ส่วนแสดงผล (StreamBuilder)
      body: StreamBuilder<QuerySnapshot>(
        // เชื่อมต่อกับ Collection 'pets' ของ User คนปัจจุบัน
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user?.uid)
            .collection('pets')
            .orderBy('createdAt', descending: true) // เรียงตามเวลาที่สร้าง (ใหม่สุดขึ้นก่อน)
            .snapshots(),
        builder: (context, snapshot) {
          // กรณี 1: กำลังโหลดข้อมูล
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // กรณี 2: เกิด Error
          if (snapshot.hasError) {
            return Center(child: Text("เกิดข้อผิดพลาด: ${snapshot.error}"));
          }

          // กรณี 3: โหลดเสร็จแล้ว แต่ไม่มีข้อมูล (ยังไม่เคยเพิ่มสัตว์เลี้ยง)
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  Icon(Icons.pets, size: 80, color: Colors.grey),
                  SizedBox(height: 10),
                  Text("ยังไม่มีสัตว์เลี้ยง", style: TextStyle(fontSize: 18, color: Colors.grey)),
                  Text("กดปุ่ม + มุมขวาบนเพื่อเพิ่มน้อง", style: TextStyle(color: Colors.grey)),
                ],
              ),
            );
          }

          // กรณี 4: มีข้อมูล -> แสดงเป็น GridView
          final pets = snapshot.data!.docs;

          return GridView.builder(
            padding: const EdgeInsets.all(10),
            // กำหนดให้แสดงแถวละ 2 บล็อก
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10, // ระยะห่างแนวนอน
              mainAxisSpacing: 10,  // ระยะห่างแนวตั้ง
              childAspectRatio: 0.8, // สัดส่วน กว้าง:สูง ของการ์ด (0.8 คือสูงกว่ากว้างนิดหน่อย)
            ),
            itemCount: pets.length,
            itemBuilder: (context, index) {
              // ดึงข้อมูลของน้องแต่ละตัวออกมา
              var petData = pets[index].data() as Map<String, dynamic>;
              String petId = pets[index].id; // เก็บ ID ไว้ใช้ตอนกดเข้าไปดูรายละเอียด
              
              return _buildPetCard(context, petData, petId);
            },
          );
        },
      ),
    );
  }

  // แยก Widget การ์ดออกมา เพื่อให้โค้ดอ่านง่าย
  Widget _buildPetCard(BuildContext context, Map<String, dynamic> data, String petId) {
    return Card(
      elevation: 4, // ความนูนของการ์ด
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      clipBehavior: Clip.antiAlias, // ตัดขอบรูปให้มนตามการ์ด
      child: InkWell(
        // ฟังก์ชันเมื่อกดที่การ์ด
        onTap: () {
          Navigator.push(
           context,
          MaterialPageRoute(
        builder: (context) => PetDetailScreen(
        petId: petId,      // ส่ง ID ไปเพื่อดึง Sub-collection
      ),
    ),
  );
},
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ส่วนรูปภาพ (Expanded เพื่อให้กินพื้นที่ส่วนใหญ่)
            Expanded(
              child: data['imageUrl'] != null && data['imageUrl'].isNotEmpty
                  ? Image.network(
                      data['imageUrl'],
                      fit: BoxFit.cover, // ขยายรูปให้เต็มพื้นที่โดยไม่เสียสัดส่วน
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(Icons.broken_image, size: 50, color: Colors.grey);
                      },
                    )
                  : const Icon(Icons.pets, size: 50, color: Colors.grey), // กรณีไม่มีรูป
            ),
            
            // ส่วนชื่อและข้อมูลย่อ
            Container(
              padding: const EdgeInsets.all(10),
              color: Colors.white,
              child: Column(
                children: [
                  Text(
                    data['name'] ?? 'ไม่มีชื่อ',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis, // ถ้าชื่อยาวเกินให้ตัด ...
                  ),
                  Text(
                    "${data['species'] ?? '-'} • ${data['age'] ?? 0} ปี",
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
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