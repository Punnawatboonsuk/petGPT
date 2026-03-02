import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart'; 
import 'package:firebase_storage/firebase_storage.dart'; 
import 'package:cloud_firestore/cloud_firestore.dart'; 
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart'; 

class PetDocumentsScreen extends StatefulWidget {
  final String petId; 
  const PetDocumentsScreen({super.key, required this.petId});

  @override
  State<PetDocumentsScreen> createState() => _PetDocumentsScreenState();
}

class _PetDocumentsScreenState extends State<PetDocumentsScreen> {
  bool _isUploading = false;
  
  // ตัวแปรสำหรับ Filter
  String _searchQuery = "";
  String _selectedType = "all"; // all, image, doc

  // ฟังก์ชันเลือกและอัปโหลดไฟล์ (แบบแก้ชื่อก่อนได้)
  Future<void> _pickAndUploadFile() async {
    // 1. เลือกไฟล์
    FilePickerResult? result = await FilePicker.platform.pickFiles();

    if (result != null) {
      String originalName = result.files.single.name;
      String fileExt = result.files.single.extension ?? '';
      
      // 2. เด้งหน้าต่างให้เปลี่ยนชื่อไฟล์ก่อนอัปโหลด
      TextEditingController nameCtrl = TextEditingController(text: originalName);
      bool confirmRename = await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: const Text("ตั้งชื่อไฟล์ 📝"),
          content: TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(
              labelText: "ชื่อไฟล์",
              hintText: "เช่น ใบเสร็จค่าวัคซีน, รูปน้องตอนเด็ก",
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("ยกเลิก")),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text("อัปโหลด")),
          ],
        ),
      ) ?? false;

      // ถ้ากดยกเลิก ไม่ต้องทำต่อ
      if (!confirmRename) return;

      String finalFileName = nameCtrl.text.trim();
      if (finalFileName.isEmpty) finalFileName = originalName;

      setState(() => _isUploading = true);
      
      try {
        File file = File(result.files.single.path!);
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) return;

        // ใช้ Timestamp เป็นชื่อไฟล์ใน Storage เพื่อป้องกันชื่อซ้ำ
        String storageFileName = '${DateTime.now().millisecondsSinceEpoch}.$fileExt';
        
        // อัปโหลดขึ้น Storage
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('pets/${user.uid}/${widget.petId}/documents/$storageFileName');
        
        await storageRef.putFile(file);
        String downloadUrl = await storageRef.getDownloadURL();

        // บันทึกข้อมูลลง Firestore
        await FirebaseFirestore.instance
            .collection('users').doc(user.uid)
            .collection('pets').doc(widget.petId)
            .collection('documents')
            .add({
              'name': finalFileName, // ชื่อที่ผู้ใช้ตั้ง
              'ext': fileExt.toLowerCase(), // เก็บสกุลไฟล์ไว้ค้นหา (เช่น pdf, jpg)
              'url': downloadUrl,
              'type': ['jpg', 'png', 'jpeg'].contains(fileExt.toLowerCase()) ? 'image' : 'doc',
              'uploadedAt': FieldValue.serverTimestamp(),
            });

        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('อัปโหลดสำเร็จ!')));

      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('เกิดข้อผิดพลาด: $e')));
      } finally {
        if (mounted) setState(() => _isUploading = false);
      }
    }
  }

  // ฟังก์ชันแก้ชื่อไฟล์ทีหลัง (เมื่อกดค้าง)
  Future<void> _renameFile(String docId, String currentName) async {
    TextEditingController nameCtrl = TextEditingController(text: currentName);
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("แก้ไขชื่อไฟล์ ✏️"),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: "ชื่อไฟล์ใหม่"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("ยกเลิก")),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text("บันทึก")),
        ],
      ),
    ) ?? false;

    if (confirm && nameCtrl.text.trim().isNotEmpty) {
      final user = FirebaseAuth.instance.currentUser;
      await FirebaseFirestore.instance
          .collection('users').doc(user!.uid)
          .collection('pets').doc(widget.petId)
          .collection('documents').doc(docId)
          .update({'name': nameCtrl.text.trim()});
    }
  }

  // ฟังก์ชันลบไฟล์ (ทำงานเมื่อปัดซ้าย)
  Future<void> _deleteFile(String docId) async {
    final user = FirebaseAuth.instance.currentUser;
    await FirebaseFirestore.instance
        .collection('users').doc(user!.uid)
        .collection('pets').doc(widget.petId)
        .collection('documents').doc(docId)
        .delete();
    
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ลบไฟล์เรียบร้อย')));
  }

  // ฟังก์ชันเปิดไฟล์
  Future<void> _openFile(String url) async {
    try {
      final Uri uri = Uri.parse(url);
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw 'ไม่สามารถเปิดไฟล์ได้';
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('เกิดข้อผิดพลาด: $e'), backgroundColor: Colors.red));
    }
  }


  // ฟังก์ชันดูรูปภาพในแอป (ซูมได้)
  void _viewImageInApp(String imageUrl, String imageName) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent, // พื้นหลังโปร่งใส
        insetPadding: const EdgeInsets.all(10),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // ตัวแสดงรูปภาพที่สามารถใช้นิ้วซูมเข้า-ออกได้
            InteractiveViewer(
              panEnabled: true,
              minScale: 0.5,
              maxScale: 4.0,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const Center(child: CircularProgressIndicator(color: Colors.white));
                  },
                ),
              ),
            ),
            // ปุ่มกากบาทปิดหน้าต่าง มุมขวาบน
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(title: const Text("แฟ้มเอกสาร 📂")),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'upload_doc_fab',
        onPressed: _isUploading ? null : _pickAndUploadFile,
        icon: _isUploading 
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
            : const Icon(Icons.upload_file),
        label: Text(_isUploading ? "กำลังอัปโหลด..." : "เพิ่มไฟล์"),
      ),
      body: Column(
        children: [
          // --- ส่วนที่ 1: ระบบ Filter ---
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Text Filter (ค้นหาจากชื่อ หรือ สกุลไฟล์ เช่น pdf)
                TextField(
                  decoration: InputDecoration(
                    hintText: "ค้นหาชื่อไฟล์ หรือนามสกุล (เช่น pdf)...",
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _searchQuery = ""))
                        : null,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                  onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
                ),
                const SizedBox(height: 15),
                
                // Type Filter (ปุ่มกดเลือกประเภท)
                Row(
                  children: [
                    const Text("ประเภท: ", style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildFilterChip("ทั้งหมด", "all"),
                            const SizedBox(width: 8),
                            _buildFilterChip("รูปภาพ 🖼️", "image"),
                            const SizedBox(width: 8),
                            _buildFilterChip("เอกสาร 📄", "doc"),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          const Divider(height: 1, thickness: 1),

          // --- ส่วนที่ 2: แสดงไฟล์ (StreamBuilder + ListView) ---
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users').doc(user!.uid)
                  .collection('pets').doc(widget.petId)
                  .collection('documents')
                  .orderBy('uploadedAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.folder_open, size: 80, color: Colors.grey),
                        SizedBox(height: 10),
                        Text("ยังไม่มีเอกสาร แตะ + ด้านล่างเพื่อเพิ่ม", style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  );
                }

                // 💡 กรองข้อมูลฝั่ง Client
                var filteredDocs = snapshot.data!.docs.where((doc) {
                  var data = doc.data() as Map<String, dynamic>;
                  String name = (data['name'] ?? '').toString().toLowerCase();
                  String ext = (data['ext'] ?? '').toString().toLowerCase();
                  String type = data['type'] ?? 'doc';

                  // เช็คการค้นหา (ตรงกับชื่อ หรือตรงกับนามสกุลไฟล์)
                  bool matchesText = name.contains(_searchQuery) || ext.contains(_searchQuery);
                  // เช็คประเภทไฟล์
                  bool matchesType = _selectedType == 'all' || type == _selectedType;

                  return matchesText && matchesType;
                }).toList();

                if (filteredDocs.isEmpty) {
                  return const Center(child: Text("ไม่พบไฟล์ที่ค้นหา 🕵️‍♂️", style: TextStyle(color: Colors.grey)));
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(top: 8, bottom: 80), // เผื่อที่ให้ปุ่ม FAB ด้านล่าง
                  physics: const BouncingScrollPhysics(),
                  itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    var data = filteredDocs[index];
                    var docId = data.id;
                    var fileData = data.data() as Map<String, dynamic>;
                    
                    // แปลงวันที่อัปโหลด
                    DateTime? uploadedDate;
                    if (fileData['uploadedAt'] != null) {
                      uploadedDate = (fileData['uploadedAt'] as Timestamp).toDate();
                    }
                    String dateStr = uploadedDate != null 
                        ? "${uploadedDate.day}/${uploadedDate.month}/${uploadedDate.year + 543}" 
                        : "ไม่ทราบวันที่";

                    return Dismissible(
                      // 💡 ฟีเจอร์: ปัดซ้ายเพื่อลบ
                      key: Key(docId),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        color: Colors.red,
                        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      confirmDismiss: (direction) async {
                        return await showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('ยืนยันการลบ?'),
                            content: Text("ต้องการลบไฟล์ '${fileData['name']}' ใช่หรือไม่?"),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ยกเลิก')),
                              TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ลบ', style: TextStyle(color: Colors.red))),
                            ],
                          ),
                        );
                      },
                      onDismissed: (_) => _deleteFile(docId),
                     child: Card(
                        margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          
                          // 💡 1. ปรับปรุง Leading (รูป Preview เล็กๆ)
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: fileData['type'] == 'image'
                                // ถ้าเป็นรูป ให้ดึงรูปจากเน็ตมาโชว์ขนาด 50x50
                                ? Image.network(
                                    fileData['url'],
                                    width: 50,
                                    height: 50,
                                    fit: BoxFit.cover,
                                    loadingBuilder: (context, child, loadingProgress) {
                                      if (loadingProgress == null) return child;
                                      return Container(width: 50, height: 50, color: Colors.orange[50], child: const Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2)));
                                    },
                                    errorBuilder: (context, error, stackTrace) => Container(width: 50, height: 50, color: Colors.grey[200], child: const Icon(Icons.broken_image, color: Colors.grey)),
                                  )
                                // ถ้าเป็นเอกสาร ให้โชว์ไอคอนสีฟ้าตามเดิม
                                : Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(8)),
                                    child: const Icon(Icons.picture_as_pdf, color: Colors.blue),
                                  ),
                          ),
                          
                          title: Text(fileData['name'] ?? 'ไม่มีชื่อไฟล์', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
                          
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4.0),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(4)),
                                  child: Text((fileData['ext'] ?? '').toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black54)),
                                ),
                                const SizedBox(width: 8),
                                const Icon(Icons.calendar_today, size: 12, color: Colors.grey),
                                const SizedBox(width: 4),
                                Text(dateStr, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                          
                          trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.black26),
                          
                          // 💡 2. เปลี่ยน Logic การแตะ (แยกรูปภาพ กับ เอกสาร)
                          onTap: () {
                            if (fileData['type'] == 'image') {
                              // ถ้าเป็นรูป -> เปิดดูในแอป
                              _viewImageInApp(fileData['url'], fileData['name']);
                            } else {
                              // ถ้าเป็นเอกสาร -> เปิดผ่าน Browser/แอปอื่นเหมือนเดิม
                              _openFile(fileData['url']);
                            }
                          },
                          onLongPress: () => _renameFile(docId, fileData['name']),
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

  // Widget ช่วยสร้างปุ่มกด Filter แนวนอน (ChoiceChip)
  Widget _buildFilterChip(String label, String type) {
    bool isSelected = _selectedType == type;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) setState(() => _selectedType = type);
      },
      selectedColor: Colors.blue[100],
      labelStyle: TextStyle(
        color: isSelected ? Colors.blue[900] : Colors.black87,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }
}