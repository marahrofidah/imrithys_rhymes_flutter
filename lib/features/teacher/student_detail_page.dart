import 'package:flutter/material.dart';
import '../../services/supabase_service.dart';

class TeacherStudentDetailPage extends StatefulWidget {
  final String studentId;
  final String studentName;
  final int quizPassed;
  final int streak;
  final bool isActiveToday;

  const TeacherStudentDetailPage({
    super.key,
    required this.studentId,
    required this.studentName,
    required this.quizPassed,
    required this.streak,
    required this.isActiveToday,
  });

  @override
  State<TeacherStudentDetailPage> createState() =>
      _TeacherStudentDetailPageState();
}

class _TeacherStudentDetailPageState extends State<TeacherStudentDetailPage> {
  static const _blue = Color(0xFF65A6F1);

  late Future<List<Map<String, dynamic>>> _history;
  late Future<Map<String, int>> _listeningWeek;
  String _listeningPeriod = 'Hari';

  @override
  void initState() {
    super.initState();
    _history = SupabaseService().getQuizHistory(widget.studentId);
    _listeningWeek = SupabaseService().getYearlyListeningCounts(
      widget.studentId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF65A6F1),
      appBar: AppBar(
        backgroundColor: const Color(0xFF65A6F1),
        elevation: 0,
        foregroundColor: Colors.white,
        title: const Text(
          'Detail Murid',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF65A6F1), Color(0xFF65A6F1)],
          ),
        ),
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _history,
          builder: (context, snapshot) {
            final history = snapshot.data ?? const <Map<String, dynamic>>[];
            final scores = history.map((e) => _asInt(e['score'])).toList();
            final average = scores.isEmpty
                ? 0
                : (scores.reduce((a, b) => a + b) / scores.length).round();
            final passedAttempts = history
                .where((e) => e['is_passed'] == true)
                .length;
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final weekStart = today.subtract(Duration(days: today.weekday - 1));
            final activeDays = history
                .map(
                  (e) => DateTime.tryParse(e['attempted_at']?.toString() ?? ''),
                )
                .whereType<DateTime>()
                .map((date) => DateTime(date.year, date.month, date.day))
                .toSet();
            final attemptScores = history.reversed
                .map((attempt) => _asInt(attempt['score']))
                .toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 2, 6, 15),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Progress ${widget.studentName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 3),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(40),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .12),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Aktivitas Belajar',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF303247),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: _blue.withValues(alpha: .12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.calendar_month_rounded,
                              color: _blue,
                              size: 17,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: 82,
                        height: 82,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _blue.withValues(alpha: .10),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: ColorFiltered(
                            colorFilter: widget.isActiveToday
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
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${widget.streak} Fokus Track',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF303247),
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Terus jaga semangat belajarnya',
                        style: TextStyle(fontSize: 11, color: Colors.black45),
                      ),
                      const SizedBox(height: 17),
                      Row(
                        children: List.generate(7, (index) {
                          final day = weekStart.add(Duration(days: index));
                          final active = activeDays.contains(day);
                          final isToday = day == today;
                          const labels = [
                            'Min',
                            'Sen',
                            'Sel',
                            'Rab',
                            'Kam',
                            'Jum',
                            'Sab',
                          ];
                          return Expanded(
                            child: Column(
                              children: [
                                Text(
                                  labels[index],
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: isToday
                                        ? Color(0xFFFFA231)
                                        : Colors.black38,
                                    fontWeight: isToday
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: active
                                        ? Color(0xFFFFA231)
                                        : const Color(0xFFF1F3F6),
                                    border: isToday
                                        ? Border.all(
                                            color: Color(0xFFFFA231),
                                            width: 1.5,
                                          )
                                        : null,
                                  ),
                                  child: active
                                      ? const Icon(
                                          Icons.check_rounded,
                                          color: Colors.white,
                                          size: 14,
                                        )
                                      : null,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${day.day}',
                                  style: TextStyle(
                                    fontSize: 9,
                                    color: isToday
                                        ? Color(0xFFFFA231)
                                        : Colors.black38,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${activeDays.where((day) => !day.isBefore(weekStart) && !day.isAfter(today)).length} hari aktif minggu ini',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.black45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FutureBuilder<Map<String, int>>(
                  future: _listeningWeek,
                  builder: (context, listeningSnapshot) => _listeningStatCard(
                    counts: listeningSnapshot.hasData
                        ? listeningSnapshot.data!
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _miniStatCard(
                        title: 'Kuis selesai',
                        value: '${widget.quizPassed}/33',
                        imagePath: 'assets/images/kitab.webp',
                        chart: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: (widget.quizPassed / 33).clamp(0.0, 1.0),
                            minHeight: 8,
                            backgroundColor: const Color(0xFFEAF2FC),
                            color: Color(0xFFFFA231),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _miniStatCard(
                        title: 'Percobaan kuis',
                        value: snapshot.hasData ? '${history.length}' : '…',
                        imagePath: 'assets/images/kuis.webp',
                        chart: _quizAttemptsChart(attemptScores),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _wideStatCard(
                  average: snapshot.hasData ? average : null,
                  passedAttempts: snapshot.hasData ? passedAttempts : null,
                ),
                const SizedBox(height: 23),
                Padding(
                  padding: const EdgeInsets.only(left: 5, bottom: 11),
                  child: Text(
                    'Riwayat Kuis',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: Colors.white.withValues(alpha: .97),
                    ),
                  ),
                ),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(
                      child: CircularProgressIndicator(color: _blue),
                    ),
                  )
                else if (snapshot.hasError)
                  _emptyCard('Riwayat kuis tidak dapat dimuat.')
                else if (history.isEmpty)
                  _emptyCard('Belum ada riwayat kuis untuk murid ini.')
                else
                  ...history.map(_historyTile),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _quizAttemptsChart(List<int> scores) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.start,
      children: scores.map((score) {
        final height = (20 * score.clamp(0, 100) / 100).clamp(3.0, 20.0);
        return Container(
          width: 10,
          margin: const EdgeInsets.only(right: 6),
          height: height,
          decoration: BoxDecoration(
            color: const Color(0xFFFFA231),
            borderRadius: BorderRadius.circular(5),
          ),
        );
      }).toList(),
    );
  }

  Widget _miniStatCard({
    required String title,
    required String value,
    required String imagePath,
    required Widget chart,
  }) => Container(
    height: 124,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(40),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .09),
          blurRadius: 9,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF303247),
                ),
              ),
            ),
            // Image.asset(imagePath, width: 30, height: 30, fit: BoxFit.contain),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF303247),
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        const Spacer(),
        SizedBox(height: 20, child: chart),
      ],
    ),
  );

  Widget _wideStatCard({required int? average, required int? passedAttempts}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: .08),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Image.asset(
              'assets/images/pantau.webp',
              width: 27,
              height: 27,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 9),
            const Expanded(
              child: Text(
                'Rata-rata nilai',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF303247),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: average == null ? 0 : (average / 100).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: const Color(0xFFEAF2FC),
                  color: _blue,
                ),
              ),
            ),
            const SizedBox(width: 9),
            Text(
              average?.toString() ?? '…',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: _blue,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: _blue.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${passedAttempts ?? '…'} lulus',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: _blue,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _listeningStatCard({required Map<String, int>? counts}) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String dateKey(DateTime date) =>
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final days = List.generate(7, (i) => weekStart.add(Duration(days: i)));
    final monthStart = DateTime(today.year, today.month, 1);
    final monthEnd = DateTime(today.year, today.month + 1, 1);
    final firstWeekStart = monthStart.subtract(
      Duration(days: monthStart.weekday - 1),
    );
    final weeks = <DateTime>[];
    for (
      var start = firstWeekStart;
      start.isBefore(monthEnd);
      start = start.add(const Duration(days: 7))
    ) {
      weeks.add(start);
    }
    final months = List.generate(12, (i) => DateTime(today.year, i + 1, 1));
    final years = List.generate(5, (i) => DateTime(today.year - 4 + i, 1, 1));
    int sumBetween(DateTime start, DateTime end) {
      var sum = 0;
      for (
        var day = start;
        day.isBefore(end);
        day = day.add(const Duration(days: 1))
      ) {
        sum += counts?[dateKey(day)] ?? 0;
      }
      return sum;
    }

    late final List<int> dailyCounts;
    late final List<DateTime> labels;
    switch (_listeningPeriod) {
      case 'Minggu':
        labels = weeks;
        dailyCounts = weeks.map((start) {
          final end = start.add(const Duration(days: 7));
          final clippedStart = start.isBefore(monthStart) ? monthStart : start;
          final clippedEnd = end.isAfter(monthEnd) ? monthEnd : end;
          return sumBetween(clippedStart, clippedEnd);
        }).toList();
      case 'Bulan':
        labels = months;
        dailyCounts = months
            .map(
              (month) =>
                  sumBetween(month, DateTime(month.year, month.month + 1, 1)),
            )
            .toList();
      case 'Tahun':
        labels = years;
        dailyCounts = years
            .map((year) => sumBetween(year, DateTime(year.year + 1, 1, 1)))
            .toList();
      default:
        labels = days;
        dailyCounts = days.map((day) => counts?[dateKey(day)] ?? 0).toList();
    }
    final maxCount = dailyCounts.fold<int>(0, (a, b) => a > b ? a : b);
    final chartScale = maxCount < 5 ? 5 : maxCount;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(40),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Aktivitas Mendengar Syair',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF303247),
                  ),
                ),
              ),
              DropdownButton<String>(
                value: _listeningPeriod,
                isDense: true,
                underline: const SizedBox.shrink(),
                style: const TextStyle(
                  color: _blue,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
                items: const ['Hari', 'Minggu', 'Bulan', 'Tahun']
                    .map(
                      (period) =>
                          DropdownMenuItem(value: period, child: Text(period)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _listeningPeriod = value);
                },
              ),
            ],
          ),
          const SizedBox(height: 15),
          if (counts == null)
            const LinearProgressIndicator(
              minHeight: 8,
              backgroundColor: Color(0xFFEAF2FC),
              color: Color(0xFFFFA231),
            )
          else
            SizedBox(
              height: 86,
              child: Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 25,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _axisLabel('$chartScale'),
                              _axisLabel('${(chartScale / 2).round()}'),
                              _axisLabel('0'),
                            ],
                          ),
                        ),
                        Expanded(
                          child: SizedBox.expand(
                            child: CustomPaint(
                              painter: _ListeningFrequencyPainter(
                                counts: dailyCounts,
                                scale: chartScale,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      const SizedBox(width: 25),
                      ...labels.asMap().entries.map((entry) {
                        final day = entry.value;
                        final isToday =
                            _listeningPeriod == 'Hari' && day == today;
                        return Expanded(
                          child: Text(
                            switch (_listeningPeriod) {
                              'Hari' => '${day.day}',
                              'Minggu' => 'M${entry.key + 1}',
                              'Bulan' => '${day.month}',
                              _ => '${day.year}',
                            },
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 9,
                              color: isToday
                                  ? Color(0xFFFFA231)
                                  : Colors.black45,
                              fontWeight: isToday
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 5),
          Text(switch (_listeningPeriod) {
            'Hari' => 'Jumlah dengar per hari dalam minggu ini',
            'Minggu' => 'Jumlah dengar per minggu dalam bulan ini',
            'Bulan' => 'Jumlah dengar per bulan dalam tahun ini',
            _ => 'Jumlah dengar per tahun dalam 5 tahun terakhir',
          }, style: TextStyle(color: Colors.grey.shade500, fontSize: 10)),
        ],
      ),
    );
  }

  Widget _axisLabel(String value) => Text(
    value,
    textAlign: TextAlign.right,
    style: TextStyle(fontSize: 9, color: Colors.grey.shade600),
  );

  Widget _historyTile(Map<String, dynamic> item) {
    final passed = item['is_passed'] == true;
    final score = _asInt(item['score']);
    final label =
        item['bab_label'] as String? ?? item['bab_key'] as String? ?? 'Kuis';
    final rawDate = item['attempted_at']?.toString();
    final date = rawDate == null ? null : DateTime.tryParse(rawDate)?.toLocal();
    final dateLabel = date == null
        ? 'Waktu tidak tersedia'
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .08),
            blurRadius: 7,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: passed
                  ? const Color(0xFFE6F7ED)
                  : const Color.fromARGB(255, 255, 226, 226),
              shape: BoxShape.circle,
            ),
            child: Icon(
              passed ? Icons.check_rounded : Icons.replay_rounded,
              color: passed
                  ? const Color(0xFF29A36A)
                  : const Color.fromARGB(255, 210, 0, 0),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF303247),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  dateLabel,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$score',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: _blue,
                ),
              ),
              Text(
                passed ? 'Lulus' : 'Belum lulus',
                style: TextStyle(
                  fontSize: 11,
                  color: passed
                      ? const Color(0xFF29A36A)
                      : const Color.fromARGB(255, 210, 0, 0),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(String text) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(color: Colors.grey.shade600),
    ),
  );

  int _asInt(dynamic value) =>
      value is num ? value.round() : int.tryParse(value?.toString() ?? '') ?? 0;
}

class _ListeningFrequencyPainter extends CustomPainter {
  final List<int> counts;
  final int scale;

  const _ListeningFrequencyPainter({required this.counts, required this.scale});

  @override
  void paint(Canvas canvas, Size size) {
    const leftInset = 5.0;
    const rightInset = 5.0;
    const topInset = 7.0;
    const bottomInset = 5.0;
    final graphWidth = size.width - leftInset - rightInset;
    final graphHeight = size.height - topInset - bottomInset;
    final gridPaint = Paint()
      ..color = const Color(0xFFEAF2FC)
      ..strokeWidth = 1;
    for (var line = 0; line < 3; line++) {
      final y = topInset + graphHeight * line / 2;
      canvas.drawLine(
        Offset(leftInset, y),
        Offset(size.width - rightInset, y),
        gridPaint,
      );
    }

    if (counts.isEmpty) return;
    final points = List.generate(counts.length, (index) {
      final x = leftInset + graphWidth * index / (counts.length - 1);
      final normalized = (counts[index] / scale).clamp(0.0, 1.0);
      final y = topInset + graphHeight * (1 - normalized);
      return Offset(x, y);
    });

    final linePaint = Paint()
      ..color = const Color(0xFFFFA231)
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, linePaint);

    final pointPaint = Paint()..color = const Color(0xFFFFA231);
    for (final point in points) {
      canvas.drawCircle(point, 3.5, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ListeningFrequencyPainter oldDelegate) =>
      oldDelegate.counts != counts || oldDelegate.scale != scale;
}
