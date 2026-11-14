import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_model.dart';
import '../models/class_model.dart';
import '../models/daily_notification_model.dart';

class SupabaseService {
  static final SupabaseService _instance = SupabaseService._internal();
  late SupabaseClient _client;

  factory SupabaseService() {
    return _instance;
  }

  SupabaseService._internal();

  // Initialize Supabase
  Future<void> initialize() async {
    _client = Supabase.instance.client;
  }

  SupabaseClient get client => _client;

  // ========== AUTH METHODS ==========

  /// Login dengan username/email dan password
  Future<UserModel?> login(String usernameOrEmail, String password) async {
    try {
      final passwordHash = sha256.convert(password.codeUnits).toString();

      // Query user dari database
      final response = await _client
          .from('users')
          .select()
          .or('email.eq.$usernameOrEmail,username.eq.$usernameOrEmail')
          .maybeSingle();

      if (response == null) {
        throw Exception('User tidak ditemukan');
      }

      // Verifikasi password
      if (response['password_hash'] != passwordHash) {
        throw Exception('Password salah');
      }

      return UserModel.fromJson(response);
    } catch (e) {
      debugPrint('Login error: $e');
      return null;
    }
  }

  /// Register user baru
  Future<UserModel?> register(
    String email,
    String username,
    String password,
    String role, {
    String? fullName,
    String? gender,
  }) async {
    try {
      final passwordHash = sha256.convert(password.codeUnits).toString();

      final response = await _client
          .from('users')
          .insert({
            'email': email,
            'username': username,
            'password_hash': passwordHash,
            'role': role,
            'full_name': fullName,
            'gender': gender,
          })
          .select()
          .single();

      return UserModel.fromJson(response);
    } catch (e) {
      debugPrint('Register error: $e');
      return null;
    }
  }

  Future<void> requestPasswordReset(String usernameOrEmail) async {
    await _invokePasswordReset({
      'action': 'request',
      'username': usernameOrEmail.trim(),
    });
  }

  Future<List<Map<String, dynamic>>> getPasswordResetRequests({
    required String teacherId,
    required String teacherPassword,
  }) async {
    final response = await _invokePasswordReset({
      'action': 'list',
      'teacher_id': teacherId,
      'teacher_password': teacherPassword,
    }).timeout(
      const Duration(seconds: 15),
      onTimeout: () => throw Exception(
        'Koneksi terlalu lama. Periksa internet lalu coba lagi.',
      ),
    );
    final data = response as Map<String, dynamic>;
    final requests = data['requests'];
    if (requests is! List) {
      throw const FormatException('Invalid password reset response');
    }
    return requests
        .whereType<Map>()
        .map((request) => Map<String, dynamic>.from(request))
        .toList();
  }

  Future<void> approvePasswordReset({
    required String teacherId,
    required String teacherPassword,
    required String requestId,
    required String newPassword,
  }) async {
    await _invokePasswordReset({
      'action': 'approve',
      'teacher_id': teacherId,
      'teacher_password': teacherPassword,
      'request_id': requestId,
      'new_password': newPassword,
    });
  }

  Future<dynamic> _invokePasswordReset(Map<String, dynamic> body) async {
    try {
      final response = await _client.functions.invoke(
        'password-reset',
        body: body,
      );
      if (response.status < 200 || response.status >= 300) {
        final responseData = response.data;
        final message = responseData is Map<String, dynamic>
            ? responseData['error']?.toString()
            : null;
        throw Exception(message ?? 'Password reset request failed');
      }
      return response.data;
    } on FunctionException catch (error) {
      final details = error.details;
      final message = details is Map<String, dynamic>
          ? details['error']?.toString()
          : null;
      if (message != null && message.isNotEmpty) {
        throw Exception(message);
      }
      rethrow;
    }
  }

  // ========== CLASS METHODS ==========

  /// Generate kode kelas acak 6 karakter (huruf kapital + angka)
  String _generateClassCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(6, (_) => chars[random.nextInt(chars.length)]).join();
  }

  /// Buat kelas baru untuk guru saat register
  Future<ClassModel?> createClassForTeacher(
    String teacherId,
    String teacherName,
  ) async {
    try {
      // Generate kode unik — coba sampai tidak bentrok
      String code;
      bool codeExists = true;
      do {
        code = _generateClassCode();
        final existing = await _client
            .from('classes')
            .select('id')
            .eq('code', code)
            .maybeSingle();
        codeExists = existing != null;
      } while (codeExists);

      final response = await _client
          .from('classes')
          .insert({
            'code': code,
            'name': 'Kelas $teacherName',
            'teacher_id': teacherId,
            'description': 'Kelas milik $teacherName',
          })
          .select()
          .single();

      return ClassModel.fromJson(response);
    } catch (e) {
      debugPrint('Create class error: $e');
      return null;
    }
  }

  /// Ambil kelas milik guru berdasarkan teacher_id
  Future<ClassModel?> getClassByTeacherId(String teacherId) async {
    try {
      final response = await _client
          .from('classes')
          .select()
          .eq('teacher_id', teacherId)
          .maybeSingle();

      if (response == null) return null;
      return ClassModel.fromJson(response);
    } catch (e) {
      debugPrint('Get class by teacher error: $e');
      return null;
    }
  }

  /// Cari class berdasarkan code
  Future<ClassModel?> getClassByCode(String code) async {
    try {
      final response = await _client
          .from('classes')
          .select()
          .eq('code', code)
          .maybeSingle();

      if (response == null) {
        throw Exception('Kelas dengan kode $code tidak ditemukan');
      }

      return ClassModel.fromJson(response);
    } catch (e) {
      debugPrint('Get class error: $e');
      return null;
    }
  }

  /// Enroll student ke class
  Future<bool> enrollStudentToClass(String studentId, String classId) async {
    try {
      await _client.from('student_enrollments').insert({
        'student_id': studentId,
        'class_id': classId,
      });
      return true;
    } catch (e) {
      debugPrint('Enroll error: $e');
      return false;
    }
  }

  /// Cek apakah murid sudah terdaftar di kelas manapun
  Future<bool> isStudentEnrolled(String studentId) async {
    try {
      final response = await _client
          .from('student_enrollments')
          .select('id')
          .eq('student_id', studentId)
          .maybeSingle();
      return response != null;
    } catch (e) {
      debugPrint('Check enrollment error: $e');
      return false;
    }
  }

  /// Ambil semua murid dalam kelas (join dengan tabel users)
  Future<List<Map<String, dynamic>>> getStudentsInClass(String classId) async {
    try {
      final response = await _client
          .from('student_enrollments')
          .select('student_id, users(id, full_name, username, gender)')
          .eq('class_id', classId);

      return (response as List)
          .map((e) => e['users'] as Map<String, dynamic>)
          .toList();
    } catch (e) {
      debugPrint('Get students in class error: $e');
      return [];
    }
  }

  /// Ambil semua class untuk student
  Future<List<ClassModel>> getStudentClasses(String studentId) async {
    try {
      final response = await _client
          .from('student_enrollments')
          .select(
            'class_id, classes(id, code, name, teacher_id, description, created_at)',
          )
          .eq('student_id', studentId);

      final classes = (response as List)
          .map((e) => ClassModel.fromJson(e['classes']))
          .toList();

      return classes;
    } catch (e) {
      debugPrint('Get student classes error: $e');
      return [];
    }
  }

  /// Ambil semua class untuk student lengkap dengan tanggal bergabung
  Future<List<Map<String, dynamic>>> getStudentClassesWithEnrollment(String studentId) async {
    try {
      final response = await _client
          .from('student_enrollments')
          .select(
            'joined_at, classes(id, code, name, teacher_id, description, created_at)',
          )
          .eq('student_id', studentId);

      return (response as List).map((e) => {
        'joined_at': e['joined_at'] as String?,
        'class': ClassModel.fromJson(e['classes']),
      }).toList();
    } catch (e) {
      debugPrint('Get student classes with enrollment error: $e');
      return [];
    }
  }

  /// Ambil semua class untuk teacher
  Future<List<ClassModel>> getTeacherClasses(String teacherId) async {
    try {
      final response = await _client
          .from('classes')
          .select()
          .eq('teacher_id', teacherId);

      final classes = (response as List)
          .map((e) => ClassModel.fromJson(e))
          .toList();

      return classes;
    } catch (e) {
      debugPrint('Get teacher classes error: $e');
      return [];
    }
  }

  // ========== VALIDATION METHODS ==========

  /// Check apakah username sudah ada
  Future<bool> isUsernameExists(String username) async {
    try {
      final response = await _client
          .from('users')
          .select('id')
          .eq('username', username)
          .maybeSingle();

      return response != null;
    } catch (e) {
      debugPrint('Check username error: $e');
      return false;
    }
  }

  /// Check apakah email sudah ada
  Future<bool> isEmailExists(String email) async {
    try {
      final response = await _client
          .from('users')
          .select('id')
          .eq('email', email)
          .maybeSingle();

      return response != null;
    } catch (e) {
      debugPrint('Check email error: $e');
      return false;
    }
  }

  // ========== LISTENING & STREAK METHODS (TIKROR) ==========

  /// Catat satu kali mendengarkan audio selesai
  Future<String?> recordListening({
    required String studentId,
    required String babKey,
    required String babLabel,
  }) async {
    try {
      await _client.from('listening_logs').insert({
        'student_id': studentId,
        'bab_key': babKey,
        'bab_label': babLabel,
        'listened_at': DateTime.now().toUtc().toIso8601String(),
      });
      debugPrint('Listening recorded: $babKey');
      return null;
    } catch (e) {
      debugPrint('Record listening error: $e');
      return e.toString();
    }
  }

  /// Ambil jumlah tiap bab yang didengarkan hari ini
  /// Return: Map(babKey, count)
  Future<Map<String, int>> getTodayListeningCounts(String studentId) async {
    try {
      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day).toUtc();
      final todayEnd = todayStart.add(const Duration(days: 1));

      final response = await _client
          .from('listening_logs')
          .select('bab_key, bab_label')
          .eq('student_id', studentId)
          .gte('listened_at', todayStart.toIso8601String())
          .lt('listened_at', todayEnd.toIso8601String());

      final Map<String, int> counts = {};
      for (final row in response as List) {
        final key = row['bab_key'] as String;
        counts[key] = (counts[key] ?? 0) + 1;
      }
      return counts;
    } catch (e) {
      debugPrint('Get today listening counts error: $e');
      return {};
    }
  }

  /// Hitung seluruh aktivitas mendengar per tanggal untuk tujuh hari terakhir.
  Future<Map<String, int>> getWeeklyListeningCounts(String studentId) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = today.subtract(const Duration(days: 6));
    final end = today.add(const Duration(days: 1));
    String dateKey(DateTime date) =>
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

    final counts = <String, int>{};
    for (var i = 0; i < 7; i++) {
      counts[dateKey(start.add(Duration(days: i)))] = 0;
    }

    try {
      final response = await _client
          .from('listening_logs')
          .select('listened_at')
          .eq('student_id', studentId)
          .gte('listened_at', start.toUtc().toIso8601String())
          .lt('listened_at', end.toUtc().toIso8601String());

      for (final row in response as List) {
        final listenedAt = DateTime.tryParse(row['listened_at']?.toString() ?? '');
        if (listenedAt == null) continue;
        final key = dateKey(listenedAt.toLocal());
        if (counts.containsKey(key)) counts[key] = counts[key]! + 1;
      }
    } catch (e) {
      debugPrint('Get weekly listening counts error: $e');
    }

    return counts;
  }

  /// Hitung aktivitas mendengar per tanggal sejak awal lima tahun terakhir.
  Future<Map<String, int>> getYearlyListeningCounts(String studentId) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(today.year - 4, 1, 1);
    String dateKey(DateTime date) =>
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final counts = <String, int>{};
    try {
      final response = await _client
          .from('listening_logs')
          .select('listened_at')
          .eq('student_id', studentId)
          .gte('listened_at', start.toUtc().toIso8601String())
          .lt('listened_at', today.add(const Duration(days: 1)).toUtc().toIso8601String());
      for (final row in response as List) {
        final listenedAt = DateTime.tryParse(row['listened_at']?.toString() ?? '');
        if (listenedAt == null) continue;
        final key = dateKey(listenedAt.toLocal());
        counts[key] = (counts[key] ?? 0) + 1;
      }
    } catch (e) {
      debugPrint('Get yearly listening counts error: $e');
    }
    return counts;
  }

  /// Ambil top 3 bab yang paling banyak didengar hari ini
  /// Return: List of Map {babKey, babLabel, count}
  Future<List<Map<String, dynamic>>> getTodayTopBabs(
    String studentId, {
    int limit = 3,
  }) async {
    try {
      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day).toUtc();
      final todayEnd = todayStart.add(const Duration(days: 1));

      final response = await _client
          .from('listening_logs')
          .select('bab_key, bab_label')
          .eq('student_id', studentId)
          .gte('listened_at', todayStart.toIso8601String())
          .lt('listened_at', todayEnd.toIso8601String());

      // Hitung per bab
      final Map<String, Map<String, dynamic>> babMap = {};
      for (final row in response as List) {
        final key = row['bab_key'] as String;
        final label = row['bab_label'] as String;
        if (!babMap.containsKey(key)) {
          babMap[key] = {'babKey': key, 'babLabel': label, 'count': 0};
        }
        babMap[key]!['count'] = (babMap[key]!['count'] as int) + 1;
      }

      // Sort by count descending, ambil top N
      final sorted = babMap.values.toList()
        ..sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));

      return sorted.take(limit).toList();
    } catch (e) {
      debugPrint('Get today top babs error: $e');
      return [];
    }
  }

  /// Cek apakah streak murid terputus (jika hari kemarin terlewati tanpa mendengarkan 5x)
  /// Jika terputus, set streak_count ke 0 dan kembalikan true (streak baru saja reset)
  Future<bool> checkAndResetStreak(String studentId) async {
    try {
      final existing = await _client
          .from('student_streaks')
          .select()
          .eq('student_id', studentId)
          .maybeSingle();

      if (existing == null) return false;

      final streakCount = (existing['streak_count'] as int?) ?? 0;
      if (streakCount == 0) return false;

      final lastActiveDateStr = existing['last_active_date'] as String?;
      if (lastActiveDateStr == null) return false;

      final today = DateTime.now();
      final todayStart = DateTime(today.year, today.month, today.day);
      final yesterdayStart = todayStart.subtract(const Duration(days: 1));

      final lastActive = DateTime.parse(lastActiveDateStr);
      final lastActiveStart = DateTime(lastActive.year, lastActive.month, lastActive.day);

      if (lastActiveStart.isBefore(yesterdayStart)) {
        // Streak terputus!
        await _client
            .from('student_streaks')
            .update({
              'streak_count': 0,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('student_id', studentId);
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Check and reset streak error: $e');
      return false;
    }
  }

  /// Ambil jumlah streak total murid
  Future<int> getStudentStreakCount(String studentId) async {
    try {
      await checkAndResetStreak(studentId);
      final response = await _client
          .from('student_streaks')
          .select('streak_count')
          .eq('student_id', studentId)
          .maybeSingle();

      if (response == null) return 0;
      return (response['streak_count'] as int?) ?? 0;
    } catch (e) {
      debugPrint('Get streak error: $e');
      return 0;
    }
  }

  /// Update streak jika hari ini ada bab yang sudah didengar ≥ 5x
  /// Return true jika streak berhasil bertambah hari ini
  Future<bool> updateStreakIfNeeded(String studentId) async {
    try {
      // Ambil counts hari ini
      final counts = await getTodayListeningCounts(studentId);

      // Cek apakah ada bab yang sudah ≥ 5x
      final hasCompletedBab = counts.values.any((c) => c >= 5);
      if (!hasCompletedBab) return false;

      final today = DateTime.now();
      final todayDate =
          '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

      // Cek apakah streak sudah di-update hari ini
      final existing = await _client
          .from('student_streaks')
          .select()
          .eq('student_id', studentId)
          .maybeSingle();

      if (existing == null) {
        // Buat record baru
        await _client.from('student_streaks').insert({
          'student_id': studentId,
          'streak_count': 1,
          'last_active_date': todayDate,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
        return true;
      }

      final lastActiveDate = existing['last_active_date'] as String?;
      if (lastActiveDate == todayDate) {
        // Sudah di-update hari ini, jangan tambah lagi
        return false;
      }

      // Tambah streak count
      final newCount = (existing['streak_count'] as int) + 1;
      await _client
          .from('student_streaks')
          .update({
            'streak_count': newCount,
            'last_active_date': todayDate,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('student_id', studentId);

      return true;
    } catch (e) {
      debugPrint('Update streak error: $e');
      return false;
    }
  }

  // ========== QUIZ METHODS ==========

  /// Ambil 10 soal untuk bab tertentu
  Future<List<Map<String, dynamic>>> getQuizQuestions(String babKey) async {
    try {
      final response = await _client
          .from('quiz_questions')
          .select()
          .eq('bab_key', babKey)
          .order('question_no');
      return (response as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Get quiz questions error: $e');
      return [];
    }
  }

  /// Simpan hasil kuis setelah selesai mengerjakan
  Future<String?> saveQuizResult({
    required String studentId,
    required String babKey,
    required String babLabel,
    required int babNumber,
    required int score,
    required int correctCount,
  }) async {
    try {
      await _client.from('quiz_results').insert({
        'student_id': studentId,
        'bab_key': babKey,
        'bab_label': babLabel,
        'bab_number': babNumber,
        'score': score,
        'correct_count': correctCount,
      });
      return null;
    } catch (e) {
      debugPrint('Save quiz result error: $e');
      return e.toString();
    }
  }

  /// Ambil history kuis student (semua attempt, terbaru dulu)
  Future<List<Map<String, dynamic>>> getQuizHistory(String studentId) async {
    try {
      final response = await _client
          .from('quiz_results')
          .select()
          .eq('student_id', studentId)
          .order('attempted_at', ascending: false);
      return (response as List).cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('Get quiz history error: $e');
      return [];
    }
  }

  /// Ambil set bab_key yang sudah LOLOS (score >= 80)
  Future<Set<String>> getPassedBabs(String studentId) async {
    try {
      final response = await _client
          .from('quiz_results')
          .select('bab_key')
          .eq('student_id', studentId)
          .eq('is_passed', true);
      return (response as List)
          .map((e) => e['bab_key'] as String)
          .toSet();
    } catch (e) {
      debugPrint('Get passed babs error: $e');
      return {};
    }
  }

  /// Hitung jumlah bab unik yang sudah lolos (untuk progress bar)
  Future<int> getPassedBabCount(String studentId) async {
    try {
      final passed = await getPassedBabs(studentId);
      return passed.length;
    } catch (e) {
      return 0;
    }
  }

  /// Ambil data progress kuis lolos dan streak murid (untuk Dashboard Guru)
  Future<Map<String, Map<String, dynamic>>> getStudentsQuizAndStreak(List<String> studentIds) async {
    try {
      if (studentIds.isEmpty) return {};

      // Inisialisasi map hasil default
      final Map<String, Map<String, dynamic>> progressMap = {};
      for (final id in studentIds) {
        progressMap[id] = {
          'quiz_passed': 0,
          'streak': 0,
          'is_active_today': false,
        };
      }

      // Batch check and reset broken streaks
      try {
        final existingStreaks = await _client
            .from('student_streaks')
            .select('student_id, streak_count, last_active_date')
            .inFilter('student_id', studentIds);

        final brokenStreakStudentIds = <String>[];
        final today = DateTime.now();
        final todayStart = DateTime(today.year, today.month, today.day);
        final yesterdayStart = todayStart.subtract(const Duration(days: 1));

        for (final row in existingStreaks as List) {
          final streakCount = (row['streak_count'] as int?) ?? 0;
          if (streakCount == 0) continue;

          final lastActiveDateStr = row['last_active_date'] as String?;
          if (lastActiveDateStr == null) continue;

          final lastActive = DateTime.parse(lastActiveDateStr);
          final lastActiveStart = DateTime(lastActive.year, lastActive.month, lastActive.day);

          if (lastActiveStart.isBefore(yesterdayStart)) {
            brokenStreakStudentIds.add(row['student_id'] as String);
          }
        }

        if (brokenStreakStudentIds.isNotEmpty) {
          await _client
              .from('student_streaks')
              .update({
                'streak_count': 0,
                'updated_at': DateTime.now().toUtc().toIso8601String(),
              })
              .inFilter('student_id', brokenStreakStudentIds);
        }
      } catch (err) {
        debugPrint('Error batch resetting student streaks: $err');
      }

      // Ambil kuis yang lolos (is_passed = true)
      final quizResponse = await _client
          .from('quiz_results')
          .select('student_id, bab_key')
          .eq('is_passed', true)
          .inFilter('student_id', studentIds);

      // Hitung kuis lolos per student (distinct bab_key)
      final Map<String, Set<String>> studentPassedBabs = {};
      for (final row in quizResponse as List) {
        final sid = row['student_id'] as String;
        final bab = row['bab_key'] as String;
        studentPassedBabs.putIfAbsent(sid, () => {}).add(bab);
      }
      studentPassedBabs.forEach((sid, babs) {
        if (progressMap.containsKey(sid)) {
          progressMap[sid]!['quiz_passed'] = babs.length;
        }
      });

      // Ambil streak & status aktif hari ini
      final streakResponse = await _client
          .from('student_streaks')
          .select('student_id, streak_count, last_active_date')
          .inFilter('student_id', studentIds);

      final now = DateTime.now();
      final todayDate =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      for (final row in streakResponse as List) {
        final sid = row['student_id'] as String;
        final streak = row['streak_count'] as int? ?? 0;
        final lastActive = row['last_active_date'] as String?;
        final bool isActiveToday = lastActive?.startsWith(todayDate) ?? false;
        if (progressMap.containsKey(sid)) {
          progressMap[sid]!['streak'] = streak;
          progressMap[sid]!['is_active_today'] = isActiveToday;
          progressMap[sid]!['last_active_date'] = lastActive;
        }
      }

      return progressMap;
    } catch (e) {
      debugPrint('Get students progress error: $e');
      return {};
    }
  }

  // ========== DAILY NOTIFICATION METHODS (PER-MURID) ==========

  /// Format tanggal ke YYYY-MM-DD
  String _formatDateOnly(DateTime dt) {
    return "${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}";
  }

  /// Ambil set ID murid yang sudah dikirimi notifikasi oleh guru hari ini untuk suatu kelas
  Future<Set<String>> getTeacherTodaySentStudentIds(String classId) async {
    try {
      final todayStr = _formatDateOnly(DateTime.now());
      final response = await _client
          .from('daily_notifications')
          .select('student_id')
          .eq('class_id', classId)
          .eq('notification_date', todayStr)
          .eq('sender_type', 'teacher');

      final Set<String> sentIds = {};
      for (final row in response as List) {
        final sId = row['student_id'] as String?;
        if (sId != null && sId.isNotEmpty) {
          sentIds.add(sId);
        }
      }
      return sentIds;
    } catch (e) {
      debugPrint('Get today sent student ids error: $e');
      return {};
    }
  }

  @Deprecated('Use getTeacherTodaySentStudentIds instead.')
  Future<Set<String>> getTodaySentStudentIds(String classId) {
    return getTeacherTodaySentStudentIds(classId);
  }

  /// Read the student's persisted learning status for today.
  Future<bool> isStudentActiveToday(String studentId) async {
    try {
      final todayStr = _formatDateOnly(DateTime.now());
      final response = await _client
          .from('student_streaks')
          .select('last_active_date')
          .eq('student_id', studentId)
          .maybeSingle();

      final lastActiveDate = response?['last_active_date'] as String?;
      return lastActiveDate?.startsWith(todayStr) ?? false;
    } catch (e) {
      debugPrint('Get student active status error: $e');
      rethrow;
    }
  }

  /// Kirim / perbarui notifikasi personal dari guru ke murid tertentu
  Future<bool> sendNotificationToStudent({
    required String classId,
    required String teacherId,
    required String studentId,
    required String title,
    required String message,
  }) async {
    try {
      final today = DateTime.now();
      final todayStr = _formatDateOnly(today);

      await _client.from('daily_notifications').upsert(
        {
          'class_id': classId,
          'teacher_id': teacherId,
          'student_id': studentId,
          'sender_type': 'teacher',
          'title': title.trim(),
          'message': message.trim(),
          'notification_date': todayStr,
          'updated_at': today.toUtc().toIso8601String(),
        },
        onConflict: 'student_id,notification_date',
      );

      try {
        await _client.functions.invoke(
          'send-student-push',
          body: {
            'class_id': classId,
            'teacher_id': teacherId,
            'student_id': studentId,
            'notification_date': todayStr,
            'title': title.trim(),
            'message': message.trim(),
          },
        );
      } catch (pushError) {
        debugPrint('Instant push delivery failed: $pushError');
      }

      return true;
    } catch (e) {
      debugPrint('Send student notification error: $e');
      return false;
    }
  }

  Future<void> saveStudentPushToken({
    required String studentId,
    required String token,
  }) async {
    await _client.rpc(
      'register_student_push_token',
      params: {'p_student_id': studentId, 'p_token': token},
    );
  }

  /// Ambil notifikasi hari ini untuk murid tertentu:
  /// - Jika guru sudah mengirim notifikasi khusus untuk murid ini -> return notifikasi tersebut.
  /// - Jika belum ada notifikasi dari guru:
  ///   - Jika murid SUDAH menyelesaikan target belajar hari ini (isStudentActiveToday = true) -> return null.
  ///   - Jika murid BELUM belajar hari ini dan jam >= 20:00 (atau forceFallback = true) -> return fallback sistem otomatis.
  ///   - Jika jam < 20:00 -> return null.
  Future<DailyNotificationModel?> getTodayNotificationForStudent(
    String studentId, {
    String? classId,
    bool isStudentActiveToday = false,
    bool forceSystemFallback = false,
  }) async {
    try {
      final todayStr = _formatDateOnly(DateTime.now());

      final response = await _client
          .from('daily_notifications')
          .select('*, users:teacher_id(full_name, username)')
          .eq('student_id', studentId)
          .eq('notification_date', todayStr)
          .maybeSingle();

      if (response != null) {
        return DailyNotificationModel.fromJson(response);
      }

      // Jika murid sudah menyelesaikan target belajar hari ini, tidak perlu pengingat sistem darurat malam!
      if (isStudentActiveToday) {
        return null;
      }

      // Jika murid belum selesai belajar dan jam >= 20:00
      final currentHour = DateTime.now().hour;
      if (currentHour >= 20 || forceSystemFallback) {
        return DailyNotificationModel.systemFallback(
          classId: classId ?? '',
          studentId: studentId,
        );
      }

      return null;
    } catch (e) {
      debugPrint('Get student notification error: $e');
      rethrow;
    }
  }

  /// Ambil riwayat notifikasi yang diterima seorang murid
  Future<List<DailyNotificationModel>> getStudentNotificationHistory(
    String studentId, {
    int limit = 10,
  }) async {
    try {
      final response = await _client
          .from('daily_notifications')
          .select('*, users:teacher_id(full_name, username)')
          .eq('student_id', studentId)
          .order('notification_date', ascending: false)
          .limit(limit);

      return (response as List)
          .map((item) => DailyNotificationModel.fromJson(item))
          .toList();
    } catch (e) {
      debugPrint('Get student notification history error: $e');
      return [];
    }
  }
}
