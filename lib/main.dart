import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:intl/intl.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SmartNoteApp());
}

class SmartNoteApp extends StatelessWidget {
  const SmartNoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Note',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: Colors.grey[100],
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.blueAccent,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

// ==========================================
// 1. DATA MODEL (Xử lý JSON Serialization)
// ==========================================
class Note {
  String id;
  String title;
  String content;
  DateTime dateTime;

  Note({
    required this.id,
    required this.title,
    required this.content,
    required this.dateTime,
  });

  // Chuyển Object thành JSON để lưu SharedPreferences
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'dateTime': dateTime.toIso8601String(),
      };

  // Parse JSON thành Object khi đọc từ thiết bị
  factory Note.fromJson(Map<String, dynamic> json) => Note(
        id: json['id'],
        title: json['title'],
        content: json['content'],
        dateTime: DateTime.parse(json['dateTime']),
      );
}

// ==========================================
// 2. STORAGE SERVICE (Local Storage Logic)
// ==========================================
class LocalStorageService {
  static const String _prefKey = 'smart_notes_data';

  // Lưu danh sách ghi chú
  static Future<void> saveNotes(List<Note> notes) async {
    final prefs = await SharedPreferences.getInstance();
    final String encodedData =
        jsonEncode(notes.map((note) => note.toJson()).toList());
    await prefs.setString(_prefKey, encodedData);
  }

  // Đọc danh sách ghi chú
  static Future<List<Note>> loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final String? jsonString = prefs.getString(_prefKey);
    
    if (jsonString != null && jsonString.isNotEmpty) {
      final List<dynamic> decodedData = jsonDecode(jsonString);
      return decodedData.map((json) => Note.fromJson(json)).toList();
    }
    return [];
  }
}

// ==========================================
// 3. UI - MÀN HÌNH CHÍNH (Home Screen)
// ==========================================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Note> _allNotes = [];
  List<Note> _filteredNotes = [];
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchNotes();
    
    // Lắng nghe thanh tìm kiếm real-time
    _searchController.addListener(() {
      _filterNotes(_searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // Đọc dữ liệu từ thiết bị (Bước 1)
  Future<void> _fetchNotes() async {
    final notes = await LocalStorageService.loadNotes();
    // Sắp xếp ghi chú mới nhất lên đầu
    notes.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    setState(() {
      _allNotes = notes;
      _filteredNotes = notes;
      _isLoading = false;
    });
  }

  // Logic lọc kết quả tìm kiếm theo Tiêu đề
  void _filterNotes(String query) {
    if (query.isEmpty) {
      setState(() => _filteredNotes = _allNotes);
    } else {
      setState(() {
        _filteredNotes = _allNotes
            .where((note) =>
                note.title.toLowerCase().contains(query.toLowerCase()))
            .toList();
      });
    }
  }

  // Thao tác xóa ghi chú có Dialog xác nhận
  Future<void> _deleteNote(Note note) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Xác nhận xóa"),
        content: const Text("Bạn có chắc chắn muốn xóa ghi chú này không?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Hủy", style: TextStyle(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text("OK", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() {
        _allNotes.removeWhere((element) => element.id == note.id);
        _filterNotes(_searchController.text); // Cập nhật lại list hiện tại
      });
      await LocalStorageService.saveNotes(_allNotes); // Xóa khỏi Storage
    }
  }

  // Chuyển sang màn hình Edit/Add và đợi kết quả để làm mới danh sách (Bước 5)
  void _navigateToDetail([Note? note]) async {
    final bool? isChanged = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NoteDetailScreen(
          existingNote: note,
          allNotes: _allNotes, // Truyền list gốc sang để cập nhật
        ),
      ),
    );

    if (isChanged == true) {
      _fetchNotes(); // Làm mới UI
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Định danh bắt buộc
        title: const Text(
          "Smart Note - Nguyễn Quang Dũng - 2251061749",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Thanh tìm kiếm
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: "Tìm kiếm ghi chú...",
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),

                // Nội dung chính
                Expanded(
                  child: _filteredNotes.isEmpty
                      ? _buildEmptyState()
                      : _buildNoteList(),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _navigateToDetail(),
        backgroundColor: Colors.blueAccent,
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  // Màn hình rỗng (Bước 2)
  Widget _buildEmptyState() {
    return Center(
      child: Opacity(
        opacity: 0.5,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.note_alt_outlined, size: 80, color: Colors.grey),
            const SizedBox(height: 16),
            Text(
              _searchController.text.isNotEmpty
                  ? "Không tìm thấy ghi chú nào!"
                  : "Bạn chưa có ghi chú nào,\nhãy tạo mới nhé!",
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  // Danh sách Masonry Layout
  Widget _buildNoteList() {
    return MasonryGridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: _filteredNotes.length,
      itemBuilder: (context, index) {
        final note = _filteredNotes[index];
        return _buildNoteCard(note);
      },
    );
  }

  // Thẻ ghi chú & Vuốt để xóa
  Widget _buildNoteCard(Note note) {
    return Dismissible(
      key: Key(note.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (direction) async {
        await _deleteNote(note);
        return false; // Trả về false vì việc xóa khỏi UI đã được handle thủ công trong setState của hàm _deleteNote
      },
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      child: GestureDetector(
        onTap: () => _navigateToDetail(note),
        child: Card(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tiêu đề (1 dòng, in đậm)
                Text(
                  note.title.isNotEmpty ? note.title : "Không có tiêu đề",
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 8),
                
                // Nội dung (tối đa 3 dòng, nhạt màu hơn)
                Text(
                  note.content.isNotEmpty ? note.content : "Trống",
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.grey[700],
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 12),
                
                // Thời gian ở góc dưới
                Align(
                  alignment: Alignment.bottomRight,
                  child: Text(
                    DateFormat('dd/MM/yyyy HH:mm').format(note.dateTime),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.grey,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// 4. UI - MÀN HÌNH SOẠN THẢO (Detail/Edit Screen)
// ==========================================
class NoteDetailScreen extends StatefulWidget {
  final Note? existingNote;
  final List<Note> allNotes;

  const NoteDetailScreen({
    super.key,
    this.existingNote,
    required this.allNotes,
  });

  @override
  State<NoteDetailScreen> createState() => _NoteDetailScreenState();
}

class _NoteDetailScreenState extends State<NoteDetailScreen> {
  late TextEditingController _titleController;
  late TextEditingController _contentController;

  @override
  void initState() {
    super.initState();
    _titleController =
        TextEditingController(text: widget.existingNote?.title ?? '');
    _contentController =
        TextEditingController(text: widget.existingNote?.content ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  // LƯU Ý: Auto-save Logic - KHÔNG CÓ NÚT LƯU (Bước 4)
  Future<void> _handleAutoSaveAndPop() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    // Nếu cả tiêu đề và nội dung đều trống -> Không lưu gì cả
    if (title.isEmpty && content.isEmpty) {
      Navigator.pop(context, false);
      return;
    }

    final isCreating = widget.existingNote == null;
    final noteToSave = Note(
      id: isCreating ? DateTime.now().millisecondsSinceEpoch.toString() : widget.existingNote!.id,
      title: title,
      content: content,
      dateTime: DateTime.now(), // Cập nhật thời gian mới nhất
    );

    if (isCreating) {
      widget.allNotes.add(noteToSave);
    } else {
      final index = widget.allNotes.indexWhere((n) => n.id == noteToSave.id);
      if (index != -1) {
        widget.allNotes[index] = noteToSave;
      }
    }

    // Mã hóa và lưu xuống SharedPreferences
    await LocalStorageService.saveNotes(widget.allNotes);
    
    if (mounted) {
      Navigator.pop(context, true); // Trả về true để HomeScreen biết cần refresh
    }
  }

  @override
  Widget build(BuildContext context) {
    // Sử dụng PopScope để chặn thao tác Back (Mũi tên AppBar hoặc vuốt viền máy)
    // từ đó kích hoạt hàm _handleAutoSaveAndPop
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        _handleAutoSaveAndPop();
      },
      child: Scaffold(
        backgroundColor: Colors.white, // Cảm giác trang giấy trắng
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _handleAutoSaveAndPop, // Nút back trên AppBar
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10),
          child: Column(
            children: [
              // TextField Tiêu đề (Ẩn viền)
              TextField(
                controller: _titleController,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                decoration: const InputDecoration(
                  hintText: "Tiêu đề ghi chú",
                  border: InputBorder.none,
                  hintStyle: TextStyle(color: Colors.grey),
                ),
              ),
              const Divider(),
              // TextField Nội dung đa dòng, giãn tự động
              Expanded(
                child: TextField(
                  controller: _contentController,
                  maxLines: null, // Cho phép gõ nhiều dòng
                  expands: true,  // Giãn tự động chiều cao
                  keyboardType: TextInputType.multiline,
                  style: const TextStyle(fontSize: 16, height: 1.5),
                  decoration: const InputDecoration(
                    hintText: "Bắt đầu gõ nội dung ở đây...",
                    border: InputBorder.none,
                    hintStyle: TextStyle(color: Colors.grey),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}