import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'pet_document_screen.dart';
import 'chat_screen.dart';
import 'pet_note_screen.dart';
class PetDetailScreen extends StatefulWidget {
  final String petId;
 

  const PetDetailScreen({super.key, required this.petId});

  @override
  State<PetDetailScreen> createState() => _PetDetailScreenState();
}

class _PetDetailScreenState extends State<PetDetailScreen> {
  bool _isEditing = false;
  final _formKey = GlobalKey<FormState>();
  
  // Controllers
  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _speciesCtrl = TextEditingController();
  final _breedCtrl = TextEditingController();
  
  File? _newImageFile;

  // สี Note (เหมือนเดิม)
  final List<Color> _noteColors = [
    Colors.yellow[100]!, Colors.blue[100]!, Colors.green[100]!, Colors.pink[100]!, Colors.orange[100]!,
  ];

  // ฟังก์ชันเริ่มโหมดแก้ไข (Populate Data)
  void _startEditing(Map<String, dynamic> data) {
    setState(() {
      _nameCtrl.text = data['name'] ?? '';
      _ageCtrl.text = (data['age'] ?? 0).toString();
      _weightCtrl.text = (data['weight'] ?? 0.0).toString();
      _speciesCtrl.text = data['species'] ?? '';
      _breedCtrl.text = data['breed'] ?? '';
      _isEditing = true;
    });
  }

  // ฟังก์ชันบันทึกข้อมูล (Update)
  Future<void> _updateProfile() async {
    if (!_formKey.currentState!.validate()) return;
    
    try {
      final user = FirebaseAuth.instance.currentUser;
      
      // เตรียมข้อมูลที่จะอัปเดต
      Map<String, dynamic> updateData = {
        'name': _nameCtrl.text,
        'age': int.tryParse(_ageCtrl.text) ?? 0,
        'weight': double.tryParse(_weightCtrl.text) ?? 0.0,
        'species': _speciesCtrl.text,
        'breed': _breedCtrl.text,
      };

      // ถ้ามีการเปลี่ยนรูป
      if (_newImageFile != null) {
        final String fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
        final storageRef = FirebaseStorage.instance.ref().child('pets/${user!.uid}/$fileName');
        await storageRef.putFile(_newImageFile!);
        final imageUrl = await storageRef.getDownloadURL();
        updateData['imageUrl'] = imageUrl;
      }

      // อัปเดตลง Firestore
      await FirebaseFirestore.instance
          .collection('users').doc(user!.uid)
          .collection('pets').doc(widget.petId)
          .update(updateData);

      setState(() {
        _isEditing = false;
        _newImageFile = null; // ล้างรูปที่เลือกค้างไว้
      });
      
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('อัปเดตข้อมูลเรียบร้อย!')));

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('เกิดข้อผิดพลาด: $e')));
    }
  }
  // ... (โค้ดเดิม) ...

  // แก้ไขฟังก์ชันนี้ครับ (รับ docId และ ข้อมูลเก่า เข้ามาเป็น Optional)
  void _showNoteDialog({String? noteId, Map<String, dynamic>? currentData}) {
    // ถ้ามีข้อมูลเก่าส่งมา (โหมดแก้ไข) ให้ใช้ข้อมูลนั้น ถ้าไม่มี (โหมดเพิ่ม) ให้เป็นค่าว่าง
    String title = currentData?['title'] ?? '';
    String content = currentData?['content'] ?? '';
    int selectedColorIndex = 0;

    // หา index ของสีเดิม (ถ้ามี)
    if (currentData != null) {
      int colorValue = currentData['color'];
      // วนลูปหาว่าสีเดิมตรงกับ index ไหนใน palette ของเรา
      // ignore: deprecated_member_use
      selectedColorIndex = _noteColors.indexWhere((c) => c.value == colorValue);
      if (selectedColorIndex == -1) selectedColorIndex = 0; // กันพลาด
    }

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              // เปลี่ยนชื่อหัวข้อตามโหมด
              title: Text(noteId == null ? "แปะโน้ตใหม่ 📌" : "แก้ไขโน้ต ✏️"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField( // เปลี่ยนเป็น TextFormField เพื่อให้ใส่ initialValue ได้ง่าย
                      initialValue: title,
                      decoration: const InputDecoration(labelText: "หัวข้อ", hintText: "เช่น อาหารที่ชอบ"),
                      onChanged: (v) => title = v,
                    ),
                    const SizedBox(height: 50),
                    TextFormField(
                      initialValue: content,
                      decoration: const InputDecoration(labelText: "รายละเอียด", border: OutlineInputBorder()),
                      maxLines: 10,
                      onChanged: (v) => content = v,
                    ),
                    const SizedBox(height: 20),
                    const Text("เลือกสีโพสต์อิท:"),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: List.generate(_noteColors.length, (index) {
                        return GestureDetector(
                          onTap: () {
                            setDialogState(() => selectedColorIndex = index);
                          },
                          child: CircleAvatar(
                            backgroundColor: _noteColors[index],
                            radius: 18,
                            child: selectedColorIndex == index
                                ? const Icon(Icons.check, color: Colors.black54, size: 20)
                                : null,
                          ),
                        );
                      }),
                    )
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("ยกเลิก"),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (title.trim().isEmpty) return;

                    final user = FirebaseAuth.instance.currentUser;
                    if (user != null) {
                      final collection = FirebaseFirestore.instance
                          .collection('users').doc(user.uid)
                          .collection('pets').doc(widget.petId)
                          .collection('notes');

                      if (noteId == null) {
                        // --- โหมดเพิ่ม (Add) ---
                        await collection.add({
                            'title': title,
                            'content': content,
                            // ignore: deprecated_member_use
                            'color': _noteColors[selectedColorIndex].value,
                            'createdAt': FieldValue.serverTimestamp(),
                          });
                      } else {
                        // --- โหมดแก้ไข (Update) ---
                        await collection.doc(noteId).update({
                            'title': title,
                            'content': content,
                            // ignore: deprecated_member_use
                            'color': _noteColors[selectedColorIndex].value,
                            // ไม่ต้อง update createdAt จะได้รู้ว่าสร้างเมื่อไหร่
                          });
                      }
                      
                      if (context.mounted) Navigator.pop(context);
                    }
                  },
                  child: Text(noteId == null ? "แปะโน้ต" : "บันทึกแก้ไข"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // เพิ่มฟังก์ชันลบ (Delete) แยกออกมาเพื่อความสะอาด
  Future<void> _deleteNote(String noteId) async {
    final user = FirebaseAuth.instance.currentUser;
    await FirebaseFirestore.instance
        .collection('users').doc(user!.uid)
        .collection('pets').doc(widget.petId)
        .collection('notes').doc(noteId)
        .delete();
    
    if(mounted) {
       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ลบโน้ตเรียบร้อย')));
    }
  }



 @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    // StreamBuilder ตัวหลักของหน้า: ดึงข้อมูลน้องจาก ID
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users').doc(user!.uid)
          .collection('pets').doc(widget.petId)
          .snapshots(),
      builder: (context, snapshot) {
        // 1. Loading
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        // 2. Error หรือ ไม่เจอข้อมูล
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const Scaffold(body: Center(child: Text("ไม่พบข้อมูลสัตว์เลี้ยง")));
        }

        // 3. ได้ข้อมูลมาแล้ว!
        var petData = snapshot.data!.data() as Map<String, dynamic>;

        return Scaffold(
          appBar: AppBar(
            title: Text(petData['name'] ?? "รายละเอียด"),
            actions: [
              IconButton(
                icon: Icon(_isEditing ? Icons.save : Icons.edit),
                onPressed: () {
                  if (_isEditing) {
                    _updateProfile(); // บันทึก
                  } else {
                    _startEditing(petData); // เริ่มแก้ไข (เอาข้อมูลปัจจุบันยัดใส่ Controller)
                  }
                },
              )
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'chat_ai_fab',
  onPressed: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          petId: widget.petId,
          // ดึงชื่อน้องจาก snapshot หรือ data ที่มีอยู่
          petName: _nameCtrl.text.isNotEmpty ? _nameCtrl.text : "น้อง", 
        ),
      ),
    );
  },
  label: const Text("ปรึกษา AI"),
  icon: const Icon(Icons.smart_toy),
  backgroundColor: Colors.teal,
),
          body: SingleChildScrollView(
            child: Column(
              children: [
                // ส่งข้อมูลที่เพิ่งโหลดได้ไปให้ Widget สร้างหน้าจอ
                _buildProfileHeader(petData),

                const Divider(thickness: 10, color: Colors.grey),

                // --- ส่วน Notes (เหมือนเดิม) ---
                // ... (ส่วน UI ของ Notes เหมือนเดิม ใช้ StreamBuilder ดึง notes) ...
                // ... (แต่ระวัง: ตรงนี้ต้องใช้ widget.petId ในการดึง sub-collection) ...
                 Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("📌 บันทึกช่วยจำ", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Row(
                        children: [
                          // 1. ปุ่มใหม่: แว่นขยาย/ดูทั้งหมด (เปิดไปหน้า PetNoteScreen)
                          IconButton(
                            icon: const Icon(Icons.open_in_new, color: Colors.grey, size: 26),
                            tooltip: 'ดูทั้งหมดและค้นหา',
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => PetNoteScreen(petId: widget.petId),
                                ),
                              );
                            },
                          ),
                          // 2. ปุ่มเดิม: เพิ่มโน้ต
                          IconButton(
                            icon: const Icon(Icons.add_box, color: Colors.blue, size: 30),
                            tooltip: 'เพิ่มโน้ตใหม่',
                            onPressed: _showNoteDialog, 
                          ),
                        ],
                      )
                    ],
                  ),
                ),
                
                // Stream แสดง Note
                // --- Stream แสดง Note (ฉบับปรับปรุง: แบบรายการ Tile) ---
              // --- Stream แสดง Note (แก้ไขเป็นแบบ Scroll ซ้อน Scroll) ---
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users').doc(user.uid)
                      .collection('pets').doc(widget.petId)
                      .collection('notes')
                      .orderBy('createdAt', descending: true)
                      .snapshots(),
                  builder: (context, noteSnapshot) {
                    if (!noteSnapshot.hasData) return const SizedBox();
                    final notes = noteSnapshot.data!.docs;

                    if (notes.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20.0),
                          child: Text("ยังไม่มีบันทึก กด + เพื่อเพิ่ม", style: TextStyle(color: Colors.grey)),
                        ),
                      );
                    }

                    // สร้างกล่องจำกัดความสูงให้โซนโน้ต
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      constraints: const BoxConstraints(
                        maxHeight: 350, // 👈 กำหนดความสูงสูงสุดของโซนโน้ต (ปรับตัวเลขได้ตามต้องการ)
                      ),
                      // ใส่กรอบและสีพื้นหลังนิดหน่อยให้ดูแยกโซนชัดเจน
                      decoration: BoxDecoration(
                        color: Colors.grey[100], 
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      // แนะนำให้ใส่ RawScrollbar จะช่วยให้มีแถบเลื่อนปรากฏขึ้นมา ทำให้ผู้ใช้รู้ว่ามันเลื่อนได้
                      child: RawScrollbar(
                        thumbColor: Colors.grey[400],
                        radius: const Radius.circular(10),
                        thickness: 4,
                        child: ListView.separated(
                          shrinkWrap: true, // ยังคงไว้เพื่อให้กล่องหดตัวตามจริงถ้ามีโน้ตแค่ 1-2 อัน
                          // 👈 เปลี่ยนตรงนี้! เปลี่ยนจาก NeverScrollable... เป็น BouncingScrollPhysics
                          physics: const BouncingScrollPhysics(), 
                          padding: const EdgeInsets.all(8), // ระยะห่างด้านในกรอบ
                          itemCount: notes.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            var noteData = notes[index].data() as Map<String, dynamic>;
                            String noteId = notes[index].id;
                            
                            // แปลง Timestamp เป็น DateTime เพื่อแสดงผล
                            DateTime? createdDate;
                            if (noteData['createdAt'] != null) {
                              createdDate = (noteData['createdAt'] as Timestamp).toDate();
                            }

                            String dateStr = "";
                            if (createdDate != null) {
                              dateStr = "${createdDate.day}/${createdDate.month}/${createdDate.year + 543}";
                            }

                            return Dismissible(
                              key: Key(noteId),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                color: Colors.red,
                                child: const Icon(Icons.delete, color: Colors.white),
                              ),
                              confirmDismiss: (direction) async {
                                return await showDialog(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text("ลบโน้ต?"),
                                    content: Text("ต้องการลบ '${noteData['title']}' ใช่หรือไม่?"),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("ยกเลิก")),
                                      TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("ลบ", style: TextStyle(color: Colors.red))),
                                    ],
                                  ),
                                );
                              },
                              onDismissed: (direction) {
                                _deleteNote(noteId);
                              },
                              child: Card(
                                elevation: 2,
                                color: Color(noteData['color']), 
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                child: ListTile(
                                  dense: true, 
                                  visualDensity: const VisualDensity(horizontal: 0, vertical: -4),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                                  onTap: () => _showNoteDialog(noteId: noteId, currentData: noteData),
                                  
                                  leading: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.5),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.sticky_note_2, color: Colors.black54),
                                  ),
                                  title: Text(
                                    noteData['title'],
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      if (noteData['content'].toString().isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(top: 4.0),
                                          child: Text(
                                            noteData['content'],
                                            maxLines: 2, 
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(color: Colors.black87.withOpacity(0.7)),
                                          ),
                                        ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          const Icon(Icons.access_time, size: 12, color: Colors.black45),
                                          const SizedBox(width: 4),
                                          Text(
                                            dateStr.isEmpty ? "เมื่อสักครู่" : dateStr,
                                            style: const TextStyle(fontSize: 12, color: Colors.black45),
                                          ),
                                        ],
                                      )
                                    ],
                                  ),
                                  trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.black26),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
                

                const SizedBox(height: 30),
                const Divider(thickness: 8, color: Colors.grey), // เส้นคั่นหนาๆ

                // --- ส่วนที่ 3: ปุ่มไปหน้าเอกสาร ---
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "📂 แฟ้มเอกสารประจำตัว", 
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)
                      ),
                      const SizedBox(height: 15),
                      
                      // ตัวปุ่มกด
                      InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              // ตรวจสอบชื่อไฟล์ import ให้ตรงกับที่คุณสร้างจริงนะครับ
                              // (เช่น pet_documents_screen.dart หรือ pet_document_screen.dart)
                              builder: (context) => PetDocumentsScreen(petId: widget.petId),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.indigo[50], // พื้นหลังสีม่วงครามจางๆ
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: Colors.indigo.shade200),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.folder_special, size: 30, color: Colors.indigo),
                              ),
                              const SizedBox(width: 15),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "คลังเอกสาร & รูปภาพ", 
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.indigo)
                                    ),
                                    Text(
                                      "เก็บใบวัคซีน, ประวัติการรักษา, ใบเสร็จ", 
                                      style: TextStyle(fontSize: 12, color: Colors.grey)
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.indigo),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 50),
              ],
            ),
          ),
        );
      },
    );
  }

  // Widget แสดงข้อมูลส่วนหัว (รับ data เข้ามา)
  Widget _buildProfileHeader(Map<String, dynamic> data) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            // รูปโปรไฟล์
            GestureDetector(
              onTap: _isEditing ? () async {
                  // Logic เลือกรูป
                  final picker = ImagePicker();
                  final picked = await picker.pickImage(source: ImageSource.gallery);
                  if (picked != null) setState(() => _newImageFile = File(picked.path));
              } : null,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 60,
                    backgroundColor: Colors.grey[200],
                    backgroundImage: _newImageFile != null 
                        ? FileImage(_newImageFile!) as ImageProvider
                        : (data['imageUrl'] != null && data['imageUrl'].isNotEmpty)
                            ? NetworkImage(data['imageUrl'])
                            : null,
                    child: (_newImageFile == null && (data['imageUrl'] == null || data['imageUrl'].isEmpty))
                        ? const Icon(Icons.pets, size: 50, color: Colors.grey) : null,
                  ),
                  if (_isEditing)
                    const Positioned(bottom: 0, right: 0, child: CircleAvatar(child: Icon(Icons.camera_alt))),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ชื่อ (ถ้า Edit ให้โชว์ TextField, ถ้าไม่ Edit ให้โชว์ Text ธรรมดา)
            _isEditing 
                ? TextFormField(controller: _nameCtrl, textAlign: TextAlign.center, decoration: const InputDecoration(hintText: 'ชื่อน้อง'))
                : Text(data['name'], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),

            const SizedBox(height: 10),
             _isEditing 
                ? Row(children: [Expanded(child: TextFormField(controller: _speciesCtrl, decoration: const InputDecoration(labelText: 'ชนิด'))), const SizedBox(width: 10), Expanded(child: TextFormField(controller: _breedCtrl, decoration: const InputDecoration(labelText: 'สายพันธุ์')))])
                : Text("${data['species'] ?? '-'}  •  ${data['breed'] ?? '-'}", style: TextStyle(color: Colors.grey[600])),

            const SizedBox(height: 10),

            _isEditing
                ? Row(children: [Expanded(child: TextFormField(controller: _ageCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'อายุ'))), const SizedBox(width: 10), Expanded(child: TextFormField(controller: _weightCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'น้ำหนัก')))])
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Chip(label: Text("อายุ: ${data['age']} ปี")),
                      const SizedBox(width: 10),
                      Chip(label: Text("น้ำหนัก: ${data['weight']} กก.")),
                    ],
                  ),
          ],
        ),
      ),
    );
  }
}