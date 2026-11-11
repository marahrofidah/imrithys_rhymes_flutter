import 'dart:ui';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/auth_service.dart';
import '../../services/supabase_service.dart';
import '../../models/class_model.dart';
import '../../models/daily_notification_model.dart';
import 'stats_page.dart';
import 'profile_page.dart';

class TeacherDashboardPage extends StatefulWidget {
  const TeacherDashboardPage({super.key});

  @override
  State<TeacherDashboardPage> createState() => _TeacherDashboardPageState();
}

class _TeacherDashboardPageState extends State<TeacherDashboardPage> {
  late final String teacherName;
  late final String teacherId;
  late final String teacherGender;

  ClassModel? _classModel;
  DailyNotificationModel? _todayNotification;
  List<Map<String, dynamic>> _students = [];
  Map<String, Map<String, dynamic>> _studentProgressMap = {};
  bool _isLoading = true;
  bool _isOffline = false;
  int _selectedIndex = 0;
  bool _hasSetInitialIndex = false;

  @override
  void initState() {
    super.initState();
    final user = AuthService().currentUser;
    teacherName = user?.fullName ?? user?.username ?? 'Ustadz/ah';
    teacherId = user?.id ?? '';
    teacherGender = user?.gender ?? '';
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    bool offline = false;
    try {
      final result = await InternetAddress.lookup(
        'example.com',
      ).timeout(const Duration(seconds: 2));
      if (result.isEmpty || result[0].rawAddress.isEmpty) {
        offline = true;
      }
    } catch (_) {
      offline = true;
    }

    if (mounted) {
      setState(() {
        _isOffline = offline;
      });
    }

    if (!offline) {
      try {
        final supabase = SupabaseService();
        final classData = await supabase.getClassByTeacherId(teacherId);
        List<Map<String, dynamic>> students = [];
        Map<String, Map<String, dynamic>> progressMap = {};
        DailyNotificationModel? todayNotif;
        if (classData != null) {
          todayNotif = await supabase.getTeacherTodayNotification(classData.id);
          students = await supabase.getStudentsInClass(classData.id);
          final studentIds = students.map((s) => s['id'] as String).toList();
          progressMap = await supabase.getStudentsQuizAndStreak(studentIds);

          // Sort students by progress (quiz_passed desc, then streak desc, then name asc)
          students.sort((a, b) {
            final aId = a['id'] as String? ?? '';
            final bId = b['id'] as String? ?? '';
            final aProg = progressMap[aId] ?? {'quiz_passed': 0, 'streak': 0};
            final bProg = progressMap[bId] ?? {'quiz_passed': 0, 'streak': 0};

            final aQuiz = aProg['quiz_passed'] as int? ?? 0;
            final bQuiz = bProg['quiz_passed'] as int? ?? 0;
            final aStreak = aProg['streak'] as int? ?? 0;
            final bStreak = bProg['streak'] as int? ?? 0;

            final quizCompare = bQuiz.compareTo(aQuiz);
            if (quizCompare != 0) return quizCompare;

            final streakCompare = bStreak.compareTo(aStreak);
            if (streakCompare != 0) return streakCompare;

            final aName =
                a['full_name'] as String? ?? a['username'] as String? ?? '';
            final bName =
                b['full_name'] as String? ?? b['username'] as String? ?? '';
            return aName.compareTo(bName);
          });
        }
        if (mounted) {
          setState(() {
            _classModel = classData;
            _todayNotification = todayNotif;
            _students = students;
            _studentProgressMap = progressMap;
            _isLoading = false;
          });
        }
      } catch (e) {
        if (mounted) setState(() => _isLoading = false);
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is int && !_hasSetInitialIndex) {
      _selectedIndex = args;
      _hasSetInitialIndex = true;
    }

    return Scaffold(
      backgroundColor: Colors.white,
      extendBody: true,
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF65A6F1)),
            )
          : SafeArea(
              bottom: false,
              child: RefreshIndicator(
                onRefresh: _loadData,
                color: const Color(0xFF65A6F1),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Top Header Row (scrolls with page content)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Info icon
                            GestureDetector(
                              onTap: () =>
                                  Navigator.pushNamed(context, '/teacher-info'),
                              child: Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: const Color(0xFFA3C7F0),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.15,
                                      ),
                                      blurRadius: 5,
                                      spreadRadius: 1,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Center(
                                  child: Text(
                                    'i',
                                    style: TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.bold,
                                      color: Color.fromARGB(255, 255, 255, 255),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // Logo tengah
                            Image.asset(
                              'assets/images/imrithys_rhymes.webp',
                              height: 48,
                              fit: BoxFit.contain,
                            ),

                            // Avatar guru sesuai gender — tap untuk buka profil
                            GestureDetector(
                              onTap: () => setState(() => _selectedIndex = 2),
                              child: Container(
                                width: 50,
                                height: 50,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.grey.shade200,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.15,
                                      ),
                                      blurRadius: 5,
                                      spreadRadius: 1,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                  image: DecorationImage(
                                    image: AssetImage(
                                      teacherGender == 'laki-laki'
                                          ? 'assets/images/laki-laki.webp'
                                          : teacherGender == 'perempuan'
                                          ? 'assets/images/perempuan.webp'
                                          : 'assets/images/person.webp',
                                    ),
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // Konten sesuai tab terpilih
                        _buildTabContent(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildTabContent() {
    switch (_selectedIndex) {
      case 0:
        return _buildHomeTab();
      case 1:
        return TeacherStatsPage(
          students: _students,
          studentProgressMap: _studentProgressMap,
          isOffline: _isOffline,
        );
      case 2:
        return TeacherProfilePage(
          teacherName: teacherName,
          teacherGender: teacherGender,
          classModel: _classModel,
          totalStudents: _students.length,
          onLogout: _handleActualLogout,
          isOffline: _isOffline,
        );
      default:
        return _buildHomeTab();
    }
  }

  Widget _buildHomeTab() {
    if (_isOffline) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // ── Welcome Card
          _buildWelcomeCard(),
          const SizedBox(height: 20),

          // Offline notice card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(40),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFEAEA),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.wifi_off_rounded,
                      color: Color(0xFFEF4444),
                      size: 40,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Koneksi Internet Diperlukan',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D2D2D),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Dashboard memerlukan koneksi internet untuk memuat kelas dan perkembangan murid dari server.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 180,
                  height: 44,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF65A6F1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    onPressed: _loadData,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.refresh_rounded, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          'Coba Lagi',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 100),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // ── Welcome Card
        _buildWelcomeCard(),
        const SizedBox(height: 14),

        // ── Kode Kelas Card ──
        _buildKodeKelasCard(),
        const SizedBox(height: 14),

        // ── Notifikasi Harian Card ──
        _buildDailyNotificationCard(),
        const SizedBox(height: 14),

        // ── Stats Row ──
        _buildStatsRow(),
        const SizedBox(height: 20),

        // ── Daftar Murid ──
        const Text(
          'Daftar Murid',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color.fromARGB(221, 107, 107, 107),
          ),
        ),
        const SizedBox(height: 12),

        _students.isEmpty ? _buildEmptyStudents() : _buildStudentList(),

        const SizedBox(height: 100),
      ],
    );
  }

  // ─────────────────────────────────────────
  // Welcome Card
  // ─────────────────────────────────────────
  Widget _buildWelcomeCard() {
    return Container(
      width: double.infinity,
      height: 150,
      decoration: BoxDecoration(
        color: const Color(0xFF65A6F1),
        borderRadius: BorderRadius.circular(50),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 5,
            spreadRadius: 1,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        children: [
          // Teks kiri
          Positioned(
            left: 30,
            top: 0,
            bottom: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Assalamualaikum,\n$teacherName',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 5),
                const SizedBox(
                  width: 190,
                  child: Text(
                    'Pantau perkembangan hafalan kelas Anda sekarang!',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Gambar kanan
          Positioned(
            right: 10,
            bottom: 0,
            child: Image.asset(
              'assets/images/person.webp',
              height: 120,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────
  // Kode Kelas Card
  // ─────────────────────────────────────────
  Widget _buildKodeKelasCard() {
    final code = _classModel?.code ?? '------';

    return GestureDetector(
      onTap: () => _copyKodeKelas(code),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFA231),
          borderRadius: BorderRadius.circular(50),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 5,
              spreadRadius: 1,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: const TextStyle(fontSize: 22, color: Colors.white),
                  children: [
                    const TextSpan(text: 'Kode Kelas : '),
                    TextSpan(
                      text: '" $code "',
                      style: const TextStyle(
                        fontSize: 22,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Bell / Copy icon
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.copy_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _copyKodeKelas(String code) {
    if (code == '------') return;
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Kode kelas "$code" disalin!'),
        backgroundColor: const Color(0xFF65A6F1),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ─────────────────────────────────────────
  // Notifikasi Harian Card
  // ─────────────────────────────────────────
  Widget _buildDailyNotificationCard() {
    final isSent = _todayNotification != null;
    final now = DateTime.now();
    final isPast20 = now.hour >= 20;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: isSent
              ? const Color(0xFF65A6F1).withValues(alpha: 0.3)
              : const Color(0xFFFFA231).withValues(alpha: 0.4),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: (isSent ? const Color(0xFF65A6F1) : const Color(0xFFFFA231))
                .withValues(alpha: 0.12),
            blurRadius: 10,
            spreadRadius: 1,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: isSent
                          ? const Color(0xFFE8F1FC)
                          : const Color(0xFFFFF4E5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isSent
                          ? Icons.notifications_active_rounded
                          : Icons.notification_add_rounded,
                      color: isSent
                          ? const Color(0xFF65A6F1)
                          : const Color(0xFFFFA231),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Pesan Harian Murid',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2D2D2D),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isSent
                      ? const Color(0xFFE6F7ED)
                      : const Color(0xFFFFF4E5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isSent
                          ? Icons.check_circle_rounded
                          : Icons.schedule_rounded,
                      size: 13,
                      color: isSent
                          ? const Color(0xFF10B981)
                          : const Color(0xFFFFA231),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isSent
                          ? 'Terkirim'
                          : (isPast20 ? 'Sistem Aktif (20:00)' : 'Belum Kirim'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isSent
                            ? const Color(0xFF10B981)
                            : const Color(0xFFFFA231),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (isSent) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF7FAFD),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF65A6F1).withValues(alpha: 0.15),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _todayNotification!.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2D2D2D),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '"${_todayNotification!.message}"',
                    style: TextStyle(
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey.shade700,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: OutlinedButton.icon(
                onPressed: () => _showSendNotificationDialog(),
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: const Text(
                  'Ubah Pesan Hari Ini',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF65A6F1),
                  side: const BorderSide(color: Color(0xFF65A6F1)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ] else ...[
            Text(
              isPast20
                  ? 'Karena Anda belum mengirim pesan dan waktu sudah melewati pukul 20:00, murid akan menerima notifikasi pengingat otomatis dari sistem.'
                  : 'Anda belum mengirimkan pesan pengingat untuk murid hari ini. Jika belum dikirim saat pukul 20:00, sistem akan otomatis mengirimkan notifikasi.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade600,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 42,
              child: ElevatedButton.icon(
                onPressed: () => _showSendNotificationDialog(),
                icon: const Icon(
                  Icons.send_rounded,
                  size: 16,
                  color: Colors.white,
                ),
                label: const Text(
                  'Kirim Pesan Hari Ini',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF65A6F1),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showSendNotificationDialog() {
    if (_classModel == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kelas belum terdaftar!'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final isEditing = _todayNotification != null;
    final titleController = TextEditingController(
      text: _todayNotification?.title ?? 'Pesan dari $teacherName',
    );
    final messageController = TextEditingController(
      text: _todayNotification?.message ?? '',
    );
    bool isSubmitting = false;

    final quickTemplates = [
      'Ayo selesaikan tikror 5x hari ini sebelum malam!',
      'Jangan lupa muraja\'ah dan jaga streak belajarmu!',
      'Semangat menghafal bait nadhom Imrithy hari ini!',
      'Tetap istiqomah belajar ya santri sekalian!',
    ];

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: const BoxDecoration(
                                color: Color(0xFFE8F1FC),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.campaign_rounded,
                                color: Color(0xFF65A6F1),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              isEditing
                                  ? 'Ubah Pesan Harian'
                                  : 'Kirim Pesan Harian',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2D2D2D),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: () => Navigator.pop(dialogCtx),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Pesan Cepat (Klik untuk memilih):',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: quickTemplates.map((t) {
                        return InkWell(
                          onTap: () {
                            setDialogState(() {
                              messageController.text = t;
                            });
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Text(
                              t,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Judul Pesan',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2D2D2D),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: titleController,
                      decoration: InputDecoration(
                        hintText: 'Contoh: Semangat Belajar Hari Ini',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF65A6F1),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Isi Pesan ke Murid',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2D2D2D),
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: messageController,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText:
                            'Ketik pesan motivasi atau pengingat belajar...',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF65A6F1),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isSubmitting
                                ? null
                                : () => Navigator.pop(dialogCtx),
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: isSubmitting
                                ? null
                                : () async {
                                    final title = titleController.text.trim();
                                    final message = messageController.text
                                        .trim();
                                    if (message.isEmpty) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Pesan tidak boleh kosong!',
                                          ),
                                          backgroundColor: Colors.redAccent,
                                        ),
                                      );
                                      return;
                                    }

                                    setDialogState(() => isSubmitting = true);

                                    final success = await SupabaseService()
                                        .sendOrUpdateDailyNotification(
                                          classId: _classModel!.id,
                                          teacherId: teacherId,
                                          title: title.isEmpty
                                              ? 'Pesan dari Guru'
                                              : title,
                                          message: message,
                                        );

                                    if (!context.mounted) return;
                                    if (!dialogCtx.mounted) return;

                                    setDialogState(() => isSubmitting = false);
                                    Navigator.pop(dialogCtx);

                                    if (success) {
                                      _loadData();
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            isEditing
                                                ? 'Pesan harian berhasil diperbarui!'
                                                : 'Pesan harian berhasil dikirim ke murid! 🎉',
                                          ),
                                          backgroundColor: const Color(
                                            0xFF65A6F1,
                                          ),
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                      );
                                    } else {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Gagal menyimpan pesan. Pastikan tabel daily_notifications sudah dibuat.',
                                          ),
                                          backgroundColor: Colors.redAccent,
                                        ),
                                      );
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF65A6F1),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              elevation: 0,
                            ),
                            child: isSubmitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(
                                    isEditing ? 'Simpan' : 'Kirim',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ─────────────────────────────────────────
  // Stats Row
  // ─────────────────────────────────────────
  Widget _buildStatsRow() {
    final totalMurid = _students.length;
    // Dummy: aktif hari ini (nanti bisa dari field last_active)
    final aktifHariIni = totalMurid > 0 ? (totalMurid * 0.4).ceil() : 0;

    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            value: '$totalMurid',
            label: 'Total Murid',
            color: const Color(0xFF6E6EB0),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: _buildStatCard(
            value: '$aktifHariIni',
            label: 'Aktif Hari ini',
            color: const Color(0xFFF66893),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required String value,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(40),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 5,
            spreadRadius: 1,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 20,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────
  // Student List
  // ─────────────────────────────────────────
  Widget _buildStudentList() {
    return Column(
      children: List.generate(_students.length, (index) {
        final student = _students[index];
        final id = student['id'] as String? ?? '';
        final name =
            student['full_name'] as String? ??
            student['username'] as String? ??
            'Murid';

        final progress = _studentProgressMap[id];
        final quizPassed = progress?['quiz_passed'] as int? ?? 0;
        final streak = progress?['streak'] as int? ?? 0;

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildStudentCard(
            name: name,
            quizDone: quizPassed,
            streak: streak,
          ),
        );
      }),
    );
  }

  Widget _buildStudentCard({
    required String name,
    required int quizDone,
    required int streak,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 5,
            spreadRadius: 1,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          // Info murid
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2D2D2D),
                  ),
                ),
                const SizedBox(height: 0),
                Text(
                  'Kuis selesai: $quizDone/33',
                  style: TextStyle(fontSize: 16, color: Colors.grey.shade500),
                ),
              ],
            ),
          ),

          // Streak badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/api.webp',
                  width: 24,
                  height: 24,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 4),
                Text(
                  '$streak',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFF6B00),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyStudents() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          const Text('📚', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          Text(
            'Belum ada murid yang bergabung',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Bagikan kode kelas ke murid Anda',
            style: TextStyle(fontSize: 13, color: Colors.grey.shade400),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────
  // Bottom Nav
  // ─────────────────────────────────────────
  Widget _buildBottomNav() {
    return Theme(
      data: Theme.of(context).copyWith(canvasColor: Colors.transparent),
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(40)),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.75),
                    borderRadius: const BorderRadius.all(Radius.circular(40)),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 16,
                        spreadRadius: 1,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildNavItem(Icons.home_rounded, 0),
                        _buildNavItem(Icons.bar_chart_rounded, 1),
                        _buildNavItem(Icons.person_rounded, 2),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, int index) {
    final bool isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedIndex = index);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF5BAEF0).withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          icon,
          size: 28,
          color: isSelected ? const Color(0xFF5BAEF0) : Colors.grey.shade400,
        ),
      ),
    );
  }

  void _handleActualLogout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Keluar dari Akun'),
        content: const Text(
          'Apakah Anda yakin ingin keluar dari akun Anda? Sesi login akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () {
              AuthService().logout();
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/login',
                (route) => false,
              );
            },
            child: const Text('Logout', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
