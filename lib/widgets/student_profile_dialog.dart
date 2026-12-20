import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/student.dart';

class StudentProfileDialog extends StatefulWidget {
  final Student student;

  const StudentProfileDialog({super.key, required this.student});

  @override
  State<StudentProfileDialog> createState() => _StudentProfileDialogState();
}

class _StudentProfileDialogState extends State<StudentProfileDialog> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = true;
  List<dynamic> _attendanceHistory = [];

  @override
  void initState() {
    super.initState();
    _fetchStudentHistory();
  }

  Future<void> _fetchStudentHistory() async {
    try {
      final attendanceData = await _supabase
          .from('attendance')
          .select('date, course, status')
          .eq('student_id', widget.student.id.trim())
          .order('date', ascending: false);

      if (mounted) {
        setState(() {
          _attendanceHistory = List.from(attendanceData);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.student;
    final remainingDue = (s.totalFee - s.paidFee).clamp(0.0, s.totalFee);
    final recoveryRatio = s.totalFee > 0
        ? (s.paidFee / s.totalFee).clamp(0.0, 1.0)
        : 0.0;

    final presentCount = _attendanceHistory
        .where((r) => r['status'] == 'present')
        .length;
    final lateCount = _attendanceHistory
        .where((r) => r['status'] == 'late')
        .length;
    final totalSessions = _attendanceHistory.length;
    final attendanceRatio = totalSessions > 0
        ? (((presentCount + (lateCount * 0.5)) / totalSessions) * 100).clamp(
            0.0,
            100.0,
          )
        : 0.0;

    return Dialog(
      backgroundColor: const Color(0xFF131B2E),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 640),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: const Color(0xFF2563EB)
                          .withValues(alpha: 0.25),
                      child: Text(
                        s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                        style: const TextStyle(
                          color: Color(0xFF38BDF8),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          s.id,
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    color: Colors.white38,
                    size: 20,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Tabular Bio Overview
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0E1A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF1F293D)),
              ),
              child: Column(
                children: [
                  _infoRow(Icons.school_outlined, 'Courses', s.course),
                  const Divider(color: Color(0xFF1F293D), height: 12),
                  _infoRow(Icons.phone_android_rounded, 'Student', s.phone),
                  const Divider(color: Color(0xFF1F293D), height: 12),
                  _infoRow(
                    Icons.contact_phone_outlined,
                    'Parent',
                    s.parentPhone,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Financial Summary Block
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0E1A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF1F293D)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'FEE ACCOUNT SUMMARY',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        '${(recoveryRatio * 100).toStringAsFixed(0)}% Cleared',
                        style: const TextStyle(
                          color: Color(0xFF4ADE80),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: recoveryRatio,
                      backgroundColor: Colors.white10,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF22C55E),
                      ),
                      minHeight: 5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total: ₹${s.totalFee.toInt()}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        'Paid: ₹${s.paidFee.toInt()}',
                        style: const TextStyle(
                          color: Color(0xFF4ADE80),
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Due: ₹${remainingDue.toInt()}',
                        style: TextStyle(
                          color: remainingDue > 0
                              ? const Color(0xFFF87171)
                              : Colors.white38,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Attendance Section Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Attendance History',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (attendanceRatio >= 75
                                ? const Color(0xFF22C55E)
                                : const Color(0xFFEF4444))
                            .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${attendanceRatio.toStringAsFixed(1)}% Ratio',
                    style: TextStyle(
                      color: attendanceRatio >= 75
                          ? const Color(0xFF4ADE80)
                          : const Color(0xFFF87171),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Attendance Logs List
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF2563EB),
                        strokeWidth: 2,
                      ),
                    )
                  : _attendanceHistory.isEmpty
                  ? const Center(
                      child: Text(
                        'No attendance records logged.',
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    )
                  : ListView.separated(
                      itemCount: _attendanceHistory.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (ctx, idx) {
                        final row = _attendanceHistory[idx];
                        final st = (row['status'] ?? '')
                            .toString()
                            .toLowerCase();
                        final date = row['date'] ?? '';
                        final course = row['course'] ?? '';

                        final Color statusColor = st == 'present'
                            ? const Color(0xFF22C55E)
                            : (st == 'late'
                                  ? const Color(0xFFF59E0B)
                                  : const Color(0xFFEF4444));

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A0E1A),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF1F293D)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today_rounded,
                                    size: 12,
                                    color: Colors.white38,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    date,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const Text(
                                    ' • ',
                                    style: TextStyle(
                                      color: Colors.white24,
                                      fontSize: 11,
                                    ),
                                  ),
                                  Text(
                                    course,
                                    style: const TextStyle(
                                      color: Color(0xFF38BDF8),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  st.toUpperCase(),
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String val) {
    return Row(
      children: [
        Icon(icon, size: 14, color: const Color(0xFF38BDF8)),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: const TextStyle(color: Colors.white38, fontSize: 12),
        ),
        Expanded(
          child: Text(
            val.isEmpty ? '—' : val,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
