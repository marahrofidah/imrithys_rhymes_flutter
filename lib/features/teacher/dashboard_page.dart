import 'dart:ui';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/auth_service.dart';
import '../../services/supabase_service.dart';
import '../../models/class_model.dart';
import 'stats_page.dart';
import 'profile_page.dart';
import 'student_detail_page.dart';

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
  Set<String> _notifiedStudentIds = {};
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
        Set<String> notifiedIds = {};
        if (classData != null) {
          notifiedIds = await supabase.getTeacherTodaySentStudentIds(
            classData.id,
          );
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
            _notifiedStudentIds = notifiedIds;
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
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: () => Navigator.pushNamed(
                                    context,
                                    '/teacher-info',
                                  ),
                                  child: Container(
                                    width: 44,
                                    height: 44,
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
                                          fontSize: 29,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 9),
                                GestureDetector(
                                  onTap: _classModel == null
                                      ? null
                                      : _showPasswordResetRequestsDialog,
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white,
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
                                    child: Icon(
                                      Icons.notifications_none_rounded,
                                      color: _classModel == null
                                          ? Colors.grey.shade400
                                          : const Color(0xFF568FD2),
                                      size: 23,
                                    ),
                                  ),
                                ),
                              ],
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

  Future<void> _showPasswordResetRequestsDialog() async {
    final passwordController = TextEditingController();
    passwordController.text =
        AuthService().teacherPasswordForSession ?? '';
    final newPasswordController = TextEditingController();
    final confirmController = TextEditingController();
    var isLoading = false;
    var isSubmitting = false;
    var autoLoadStarted = false;
    String? errorMessage;
    String? selectedRequestId;
    String? selectedStudentName;
    List<Map<String, dynamic>>? requests;

    Future<void> loadRequests(
      BuildContext dialogContext,
      StateSetter setDialogState,
    ) async {
      final password = passwordController.text;
      if (password.isEmpty) {
        setDialogState(() => errorMessage = 'Password guru harus diisi.');
        return;
      }

      setDialogState(() {
        isLoading = true;
        errorMessage = null;
      });
      try {
        final result = await SupabaseService().getPasswordResetRequests(
          teacherId: teacherId,
          teacherPassword: password,
        );
        if (!dialogContext.mounted) return;
        setDialogState(() {
          requests = result;
          isLoading = false;
        });
        AuthService().rememberTeacherPasswordForSession(password);
      } catch (error) {
        if (!dialogContext.mounted) return;
        setDialogState(() {
          isLoading = false;
          errorMessage = error.toString().replaceFirst('Exception: ', '');
        });
      }
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          if (requests == null &&
              passwordController.text.isNotEmpty &&
              !autoLoadStarted) {
            autoLoadStarted = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (dialogContext.mounted) {
                loadRequests(dialogContext, setDialogState);
              }
            });
          }
          return AlertDialog(
          title: Text(
            selectedRequestId == null
                ? 'Permintaan reset password'
                : 'Password baru untuk $selectedStudentName',
          ),
          content: SizedBox(
            width: 360,
            child: selectedRequestId != null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: newPasswordController,
                        obscureText: true,
                        enabled: !isSubmitting,
                        decoration: const InputDecoration(
                          labelText: 'Password sementara (min. 6 karakter)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: confirmController,
                        obscureText: true,
                        enabled: !isSubmitting,
                        decoration: const InputDecoration(
                          labelText: 'Ulangi password',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (errorMessage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          errorMessage!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  )
                : requests == null && passwordController.text.isNotEmpty
                ? isLoading
                    ? const SizedBox(
                        height: 90,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : Text(
                        errorMessage ?? 'Gagal memuat permintaan.',
                        style: const TextStyle(color: Colors.red),
                      )
                : requests == null
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Masukkan password akun guru untuk melihat permintaan murid.',
                        style: TextStyle(fontSize: 13, height: 1.4),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: passwordController,
                        obscureText: true,
                        enabled: !isLoading,
                        decoration: const InputDecoration(
                          labelText: 'Password guru',
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) =>
                            loadRequests(dialogContext, setDialogState),
                      ),
                      if (errorMessage != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          errorMessage!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  )
                : requests!.isEmpty
                ? const Text('Belum ada permintaan reset password.')
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: requests!.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final request = requests![index];
                        final student =
                            request['student'] as Map<String, dynamic>? ?? {};
                        final name =
                            student['full_name'] as String? ??
                            student['username'] as String? ??
                            'Murid';
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(name),
                          subtitle: Text(student['username'] as String? ?? ''),
                          trailing: TextButton(
                            onPressed: isLoading
                                ? null
                                : () => setDialogState(() {
                                    selectedRequestId = request['id'] as String;
                                    selectedStudentName = name;
                                    errorMessage = null;
                                  }),
                            child: const Text('Setujui'),
                          ),
                        );
                      },
                    ),
                  ),
          ),
          actions: [
            if (selectedRequestId != null) ...[
              TextButton(
                onPressed: isSubmitting
                    ? null
                    : () => setDialogState(() {
                        selectedRequestId = null;
                        selectedStudentName = null;
                        errorMessage = null;
                        newPasswordController.clear();
                        confirmController.clear();
                      }),
                child: const Text('Kembali'),
              ),
              FilledButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final password = newPasswordController.text;
                        if (password.length < 6 || password.length > 128) {
                          setDialogState(() => errorMessage =
                              'Password harus terdiri dari 6 sampai 128 karakter.');
                          return;
                        }
                        if (password != confirmController.text) {
                          setDialogState(() => errorMessage =
                              'Password belum sama.');
                          return;
                        }
                        setDialogState(() {
                          isSubmitting = true;
                          errorMessage = null;
                        });
                        try {
                          final completedRequestId = selectedRequestId!;
                          final studentName = selectedStudentName ?? 'Murid';
                          await SupabaseService().approvePasswordReset(
                            teacherId: teacherId,
                            teacherPassword: passwordController.text,
                            requestId: completedRequestId,
                            newPassword: password,
                          );
                          if (!mounted || !dialogContext.mounted) return;
                          setDialogState(() {
                            requests = requests
                                ?.where((item) => item['id'] != completedRequestId)
                                .toList();
                            selectedRequestId = null;
                            selectedStudentName = null;
                            isSubmitting = false;
                            errorMessage = null;
                            newPasswordController.clear();
                            confirmController.clear();
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Password baru untuk $studentName berhasil dibuat. Sampaikan kepada murid.',
                              ),
                              duration: const Duration(seconds: 5),
                            ),
                          );
                        } catch (error) {
                          if (!dialogContext.mounted) return;
                          setDialogState(() {
                            isSubmitting = false;
                            errorMessage = error.toString().replaceFirst(
                              'Exception: ',
                              '',
                            );
                          });
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan password'),
              ),
            ] else ...[
              TextButton(
                onPressed: isLoading
                    ? null
                    : () => Navigator.pop(dialogContext),
                child: const Text('Tutup'),
              ),
            ],
            if (selectedRequestId == null && requests == null)
              FilledButton(
                onPressed: isLoading
                    ? null
                    : () => loadRequests(dialogContext, setDialogState),
                child: isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        passwordController.text.isNotEmpty
                            ? 'Coba lagi'
                            : 'Lihat permintaan',
                      ),
              ),
          ],
        );
        },
      ),
    );
    passwordController.dispose();
    newPasswordController.dispose();
    confirmController.dispose();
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
  // Dialog Kirim Pengingat Personal ke Murid
  // ─────────────────────────────────────────
  void _showSendNotificationToStudentDialog({
    required String studentId,
    required String studentName,
    required bool isActiveToday,
    required Offset anchorPosition,
  }) {
    if (_classModel == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kelas belum terdaftar!'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final firstName = studentName.trim().split(RegExp(r'\s+')).first;
    final templates = isActiveToday
        ? [
            'Pintar, $firstName! Sudah belajar hari ini.',
            'Bagus, tetap semangat murajaah, ya, $firstName!',
            'Alhamdulillah, pertahankan semangat belajarnya, $firstName!',
          ]
        : [
            '$firstName, belajar sebentar hari ini, ya!',
            'Jangan lupa murajaah, $firstName!',
            'Ayo lanjutkan hafalannya hari ini, $firstName!',
            '$firstName, kerjakan kuis hari ini, ya!',
          ];
    int selectedTemplateIndex = 0;
    bool isSubmitting = false;

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Tutup pilihan pesan',
      barrierColor: Colors.black.withValues(alpha: 0.58),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return Material(
              color: Colors.transparent,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final screenWidth = constraints.maxWidth;
                  final screenHeight = constraints.maxHeight;
                  final contentWidth = (screenWidth - 32)
                      .clamp(0.0, 320.0)
                      .toDouble();
                  final bubbleMaxWidth = (contentWidth * 0.9)
                      .clamp(0.0, 270.0)
                      .toDouble();
                  var estimatedHeight = 50.0;
                  for (var idx = 0; idx < templates.length; idx++) {
                    final textPainter =
                        TextPainter(
                          text: TextSpan(
                            text: templates[idx],
                            style: const TextStyle(fontSize: 13, height: 1.3),
                          ),
                          textDirection: TextDirection.ltr,
                        )..layout(
                          maxWidth:
                              bubbleMaxWidth -
                              28 -
                              (idx == selectedTemplateIndex ? 24 : 0),
                        );
                    estimatedHeight += textPainter.height + 24 + 9;
                  }
                  final availableAbove = anchorPosition.dy - 12;
                  final availableBelow = screenHeight - anchorPosition.dy - 12;
                  var showAbove = anchorPosition.dy > screenHeight / 2;
                  if (showAbove && availableAbove < estimatedHeight) {
                    showAbove = false;
                  } else if (!showAbove &&
                      availableBelow < estimatedHeight &&
                      availableAbove > availableBelow) {
                    showAbove = true;
                  }
                  final availableHeight = showAbove
                      ? availableAbove
                      : availableBelow;
                  final contentMaxHeight = estimatedHeight
                      .clamp(0.0, availableHeight)
                      .toDouble();
                  final left = (anchorPosition.dx - contentWidth + 34)
                      .clamp(16.0, screenWidth - contentWidth - 16)
                      .toDouble();
                  final top = showAbove
                      ? anchorPosition.dy - contentMaxHeight - 10
                      : anchorPosition.dy + 10;

                  return Stack(
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          onTap: () => Navigator.pop(dialogContext),
                          child: const ColoredBox(color: Colors.transparent),
                        ),
                      ),
                      Positioned(
                        left: left,
                        top: top,
                        width: contentWidth,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: contentMaxHeight,
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ...List.generate(templates.length, (idx) {
                                  final isSelected =
                                      selectedTemplateIndex == idx;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 7),
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxWidth: bubbleMaxWidth,
                                        ),
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            onTap: () {
                                              setDialogState(() {
                                                selectedTemplateIndex = idx;
                                              });
                                            },
                                            borderRadius:
                                                const BorderRadius.only(
                                                  topLeft: Radius.circular(18),
                                                  topRight: Radius.circular(18),
                                                  bottomLeft: Radius.circular(
                                                    18,
                                                  ),
                                                  bottomRight: Radius.circular(
                                                    5,
                                                  ),
                                                ),
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 180,
                                              ),
                                              curve: Curves.easeOut,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 13,
                                                    vertical: 10,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: isSelected
                                                    ? const Color(0xFFDCEBFF)
                                                    : const Color(0xFFF0F1F4),
                                                borderRadius:
                                                    const BorderRadius.only(
                                                      topLeft: Radius.circular(
                                                        18,
                                                      ),
                                                      topRight: Radius.circular(
                                                        18,
                                                      ),
                                                      bottomLeft:
                                                          Radius.circular(18),
                                                      bottomRight:
                                                          Radius.circular(5),
                                                    ),
                                                border: Border.all(
                                                  color: isSelected
                                                      ? const Color(0xFF65A6F1)
                                                      : Colors.transparent,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      templates[idx],
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        height: 1.3,
                                                        color: isSelected
                                                            ? const Color(
                                                                0xFF245A9B,
                                                              )
                                                            : const Color(
                                                                0xFF596273,
                                                              ),
                                                        fontWeight: isSelected
                                                            ? FontWeight.w600
                                                            : FontWeight.normal,
                                                      ),
                                                    ),
                                                  ),
                                                  if (isSelected) ...[
                                                    const SizedBox(width: 7),
                                                    const Icon(
                                                      Icons.check_rounded,
                                                      size: 16,
                                                      color: Color(0xFF438DE0),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                                const SizedBox(height: 2),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: FilledButton(
                                    onPressed: isSubmitting
                                        ? null
                                        : () async {
                                            setDialogState(
                                              () => isSubmitting = true,
                                            );
                                            final success = await SupabaseService()
                                                .sendNotificationToStudent(
                                                  classId: _classModel!.id,
                                                  teacherId: teacherId,
                                                  studentId: studentId,
                                                  title:
                                                      'Pesan dari $teacherName',
                                                  message:
                                                      templates[selectedTemplateIndex],
                                                );

                                            if (!mounted ||
                                                !dialogContext.mounted) {
                                              return;
                                            }
                                            if (!success) {
                                              setDialogState(
                                                () => isSubmitting = false,
                                              );
                                              ScaffoldMessenger.of(
                                                this.context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Pesan gagal dikirim. Coba lagi.',
                                                  ),
                                                  backgroundColor:
                                                      Colors.redAccent,
                                                ),
                                              );
                                              return;
                                            }

                                            Navigator.pop(dialogContext);
                                            setState(() {
                                              _notifiedStudentIds.add(
                                                studentId,
                                              );
                                            });
                                            ScaffoldMessenger.of(
                                              this.context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Pesan terkirim ke $studentName.',
                                                ),
                                                backgroundColor: const Color(
                                                  0xFF65A6F1,
                                                ),
                                                behavior:
                                                    SnackBarBehavior.floating,
                                              ),
                                            );
                                          },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF65A6F1),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                        horizontal: 22,
                                      ),
                                      minimumSize: const Size(190, 46),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(24),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          isSubmitting
                                              ? 'Mengirim...'
                                              : 'Kirim ke $firstName',
                                        ),
                                        const SizedBox(width: 18),
                                        if (isSubmitting)
                                          const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              color: Colors.white,
                                              strokeWidth: 2,
                                            ),
                                          )
                                        else
                                          Transform.rotate(
                                            angle: 0,
                                            child: const Icon(
                                              Icons.send_rounded,
                                              size: 19,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1).animate(animation),
            child: child,
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────
  // Stats Row
  // ─────────────────────────────────────────
  Widget _buildStatsRow() {
    final totalMurid = _students.length;
    final aktifHariIni = _students.where((s) {
      final sId = s['id'] as String? ?? '';
      return _studentProgressMap[sId]?['is_active_today'] == true;
    }).length;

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
        final isActiveToday = progress?['is_active_today'] == true;
        final isNotified = _notifiedStudentIds.contains(id);

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildStudentCard(
            studentId: id,
            name: name,
            quizDone: quizPassed,
            streak: streak,
            isActiveToday: isActiveToday,
            isNotifiedToday: isNotified,
          ),
        );
      }),
    );
  }

  Widget _buildStudentCard({
    required String studentId,
    required String name,
    required int quizDone,
    required int streak,
    required bool isActiveToday,
    required bool isNotifiedToday,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => TeacherStudentDetailPage(
              studentId: studentId,
              studentName: name,
              quizPassed: quizDone,
              streak: streak,
              isActiveToday: isActiveToday,
            ),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2D2D2D),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (isActiveToday)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE6F7ED),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Selesai',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF10B981),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Kuis selesai: $quizDone/33',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),

              // Tombol Lonceng Pengingat Per-Murid
              GestureDetector(
                onTapUp: (details) => _showSendNotificationToStudentDialog(
                  studentId: studentId,
                  studentName: name,
                  isActiveToday: isActiveToday,
                  anchorPosition: details.globalPosition,
                ),
                child: Container(
                  width: 40,
                  height: 40,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color: isNotifiedToday
                        ? const Color(0xFFE8F1FC)
                        : (isActiveToday
                              ? Colors.grey.shade100
                              : const Color(0xFFFFF4E5)),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isNotifiedToday
                          ? const Color(0xFF65A6F1)
                          : (isActiveToday
                                ? Colors.grey.shade300
                                : const Color(0xFFFFA231)),
                      width: 1.2,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        isNotifiedToday
                            ? Icons.notifications_active_rounded
                            : Icons.notifications_none_rounded,
                        size: 20,
                        color: isNotifiedToday
                            ? const Color(0xFF65A6F1)
                            : (isActiveToday
                                  ? Colors.grey.shade500
                                  : const Color(0xFFFFA231)),
                      ),
                      if (isNotifiedToday)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFF10B981),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Streak badge
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isActiveToday
                      ? const Color(0xFFFFF3E0)
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ColorFiltered(
                      colorFilter: isActiveToday
                          ? const ColorFilter.mode(
                              Colors.transparent,
                              BlendMode.dst,
                            )
                          : const ColorFilter.matrix([
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                            ]),
                      child: Image.asset(
                        'assets/images/api.webp',
                        width: 22,
                        height: 22,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$streak',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: isActiveToday
                            ? const Color(0xFFFF6B00)
                            : Colors.grey,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyStudents() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          const Text('Buku', style: TextStyle(fontSize: 48)),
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
