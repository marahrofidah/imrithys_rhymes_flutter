class DailyNotificationModel {
  final String id;
  final String classId;
  final String? teacherId;
  final String? studentId;
  final String? teacherName;
  final String senderType; // 'teacher' atau 'system'
  final String title;
  final String message;
  final DateTime notificationDate;
  final DateTime createdAt;

  DailyNotificationModel({
    required this.id,
    required this.classId,
    this.teacherId,
    this.studentId,
    this.teacherName,
    required this.senderType,
    required this.title,
    required this.message,
    required this.notificationDate,
    required this.createdAt,
  });

  bool get isFromSystem => senderType == 'system' || teacherId == null;

  factory DailyNotificationModel.fromJson(
    Map<String, dynamic> json, {
    String? defaultTeacherName,
  }) {
    String? teacherName = defaultTeacherName;
    if (json['users'] != null && json['users'] is Map<String, dynamic>) {
      teacherName = json['users']['full_name'] ?? json['users']['username'];
    }

    return DailyNotificationModel(
      id: json['id'] as String? ?? '',
      classId: json['class_id'] as String? ?? '',
      teacherId: json['teacher_id'] as String?,
      studentId: json['student_id'] as String?,
      teacherName: teacherName,
      senderType: json['sender_type'] as String? ??
          (json['teacher_id'] == null ? 'system' : 'teacher'),
      title: json['title'] as String? ?? 'Notifikasi Harian',
      message: json['message'] as String? ?? '',
      notificationDate: json['notification_date'] != null
          ? DateTime.tryParse(json['notification_date'].toString()) ??
              DateTime.now()
          : DateTime.now(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'class_id': classId,
      'teacher_id': teacherId,
      'student_id': studentId,
      'sender_type': senderType,
      'title': title,
      'message': message,
      'notification_date':
          "${notificationDate.year.toString().padLeft(4, '0')}-${notificationDate.month.toString().padLeft(2, '0')}-${notificationDate.day.toString().padLeft(2, '0')}",
      'created_at': createdAt.toIso8601String(),
    };
  }

  /// Factory untuk membuat notifikasi fallback sistem
  factory DailyNotificationModel.systemFallback({
    required String classId,
    String? studentId,
    String? customTitle,
    String? customMessage,
  }) {
    final now = DateTime.now();
    return DailyNotificationModel(
      id: 'system_fallback_${now.year}_${now.month}_${now.day}',
      classId: classId,
      teacherId: null,
      studentId: studentId,
      teacherName: 'Sistem Imrithy',
      senderType: 'system',
      title: customTitle ?? '⏰ Pengingat Pergantian Hari!',
      message: customMessage ??
          'Waktu hampir berganti ke esok hari! Yuk luangkan 5 menit untuk tikror syair Imrithy agar streak belajarmu tetap menyala dan tidak terputus 🔥',
      notificationDate: now,
      createdAt: now,
    );
  }
}
