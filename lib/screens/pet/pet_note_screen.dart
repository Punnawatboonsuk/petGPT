import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PetNoteScreen extends StatefulWidget {
  final String petId;
  const PetNoteScreen({super.key, required this.petId});

  @override
  State<PetNoteScreen> createState() => _PetNoteScreenState();
}

class _PetNoteScreenState extends State<PetNoteScreen> {
  // 1. ตัวแปรสำหรับ Filter
  String _searchQuery = "";
  int? _selectedColorValue; // เก็บค่า int ของสีที่เลือก (null = ไม่กรองสี)

  // สี Note (ชุดเดียวกับหน้า Detail)
  final List<Color> _noteColors = [
    Colors.yellow[100]!, Colors.blue[100]!, Colors.green[100]!, Colors.pink[100]!, Colors.orange[100]!,
  ];

  // ฟังก์ชันลบโน้ต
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

  // ฟังก์ชันเพิ่ม/แก้ไขโน้ต
  void _showNoteDialog({String? noteId, Map<String, dynamic>? currentData}) {
    String title = currentData?['title'] ?? '';
    String content = currentData?['content'] ?? '';
    int selectedColorIndex = 0;

    if (currentData != null) {
      int colorValue = currentData['color'];
      // ignore: deprecated_member_use
      selectedColorIndex = _noteColors.indexWhere((c) => c.value == colorValue);
      if (selectedColorIndex == -1) selectedColorIndex = 0;
    }

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(noteId == null ? "แปะโน้ตใหม่ 📌" : "แก้ไขโน้ต ✏️"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      initialValue: title,
                      decoration: const InputDecoration(labelText: "หัวข้อ", hintText: "เช่น อาหารที่ชอบ"),
                      onChanged: (v) => title = v,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      initialValue: content,
                      decoration: const InputDecoration(labelText: "รายละเอียด", border: OutlineInputBorder()),
                      maxLines: 4,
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
                TextButton(onPressed: () => Navigator.pop(context), child: const Text("ยกเลิก")),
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
                        // ignore: deprecated_member_use
                        await collection.add({'title': title, 'content': content, 'color': _noteColors[selectedColorIndex].value, 'createdAt': FieldValue.serverTimestamp()});
                      } else {
                        // ignore: deprecated_member_use
                        await collection.doc(noteId).update({'title': title, 'content': content, 'color': _noteColors[selectedColorIndex].value});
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

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text("บันทึกช่วยจำทั้งหมด"),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'เพิ่มโน้ต',
            onPressed: () => _showNoteDialog(),
          )
        ],
      ),
      body: Column(
        children: [
          // --- ส่วนที่ 1: แถบเครื่องมือ Filter ---
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Text Filter
                TextField(
                  decoration: InputDecoration(
                    hintText: "ค้นหาหัวข้อ หรือเนื้อหา...",
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() => _searchQuery = ""),
                          )
                        : null,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value.toLowerCase(); // แปลงเป็นตัวพิมพ์เล็กเพื่อเทียบง่ายๆ
                    });
                  },
                ),
                const SizedBox(height: 15),
                
                // Color Filter
                Row(
                  children: [
                    const Text("กรองตามสี: ", style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _noteColors.map((color) {
                            // ignore: deprecated_member_use
                            bool isSelected = _selectedColorValue == color.value;
                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  // ถ้ากดสีเดิมซ้ำให้ยกเลิก (null) ถ้ากดสีใหม่ให้จำค่าสีนั้น
                                  // ignore: deprecated_member_use
                                  _selectedColorValue = isSelected ? null : color.value;
                                });
                              },
                              child: Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected ? Colors.blue : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                child: CircleAvatar(
                                  backgroundColor: color,
                                  radius: 14,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    
                    // ปุ่ม Reset Filter สี
                    if (_selectedColorValue != null)
                      TextButton.icon(
                        onPressed: () => setState(() => _selectedColorValue = null),
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text("ล้างสี", style: TextStyle(fontSize: 12)),
                      )
                  ],
                ),
              ],
            ),
          ),
          
          const Divider(height: 1, thickness: 1),

          // --- ส่วนที่ 2: แสดงรายการ Note (พร้อมระบบกรอง) ---
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users').doc(user!.uid)
                  .collection('pets').doc(widget.petId)
                  .collection('notes')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("ยังไม่มีบันทึก"));
                }

                // 💡 หัวใจสำคัญ: กรองข้อมูลด้วย Dart ในแอป
                var filteredNotes = snapshot.data!.docs.where((doc) {
                  var data = doc.data() as Map<String, dynamic>;
                  
                  // 1. เช็ค Text (หาใน Title หรือ Content)
                  bool matchesText = true;
                  if (_searchQuery.isNotEmpty) {
                    String title = (data['title'] ?? '').toString().toLowerCase();
                    String content = (data['content'] ?? '').toString().toLowerCase();
                    matchesText = title.contains(_searchQuery) || content.contains(_searchQuery);
                  }

                  // 2. เช็ค Color
                  bool matchesColor = true;
                  if (_selectedColorValue != null) {
                    matchesColor = data['color'] == _selectedColorValue;
                  }

                  // ต้องผ่านทั้ง 2 เงื่อนไข
                  return matchesText && matchesColor;
                }).toList();

                if (filteredNotes.isEmpty) {
                  return const Center(child: Text("ไม่พบโน้ตที่ค้นหา 🕵️‍♂️", style: TextStyle(color: Colors.grey)));
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  physics: const BouncingScrollPhysics(),
                  itemCount: filteredNotes.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    var noteData = filteredNotes[index].data() as Map<String, dynamic>;
                    String noteId = filteredNotes[index].id;
                    
                    DateTime? createdDate;
                    if (noteData['createdAt'] != null) {
                      createdDate = (noteData['createdAt'] as Timestamp).toDate();
                    }
                    String dateStr = createdDate != null ? "${createdDate.day}/${createdDate.month}/${createdDate.year + 543}" : "";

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
                      onDismissed: (_) => _deleteNote(noteId),
                      child: Card(
                        elevation: 2,
                        color: Color(noteData['color']),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: ListTile(
                          dense: true, visualDensity: const VisualDensity(horizontal: 0, vertical: -4),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                          onTap: () => _showNoteDialog(noteId: noteId, currentData: noteData),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(color: Colors.white.withOpacity(0.5), shape: BoxShape.circle),
                            child: const Icon(Icons.sticky_note_2, color: Colors.black54),
                          ),
                          title: Text(noteData['title'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (noteData['content'].toString().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4.0),
                                  child: Text(
                                    noteData['content'], maxLines: 2, overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: Colors.black87.withOpacity(0.7)),
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(Icons.access_time, size: 12, color: Colors.black45),
                                  const SizedBox(width: 4),
                                  Text(dateStr.isEmpty ? "เมื่อสักครู่" : dateStr, style: const TextStyle(fontSize: 12, color: Colors.black45)),
                                ],
                              )
                            ],
                          ),
                          trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.black26),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}