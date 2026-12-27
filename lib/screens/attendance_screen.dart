import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_events.dart';
import '../models/student.dart';

class AttendanceScreen extends StatefulWidget {
  final VoidCallback? onSignOut;

  const AttendanceScreen({super.key, this.onSignOut});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final _supabase = Supabase.instance.client;

  DateTime _selectedDate = DateTime.now();
  String _selectedCourse = '';
  List<String> _dynamicCourses = [];
  List<Student> _allStudents = [];
  Map<String, String> _attendanceMap =
      {}; // student_id -> 'present' | 'absent' | 'late'
  bool _isLoading = true;
  bool _isSaving = false;

  bool get _isToday {
    final now = DateTime.now();
    return _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
  }

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    rosterSyncNotifier.addListener(_onRosterChanged); // <-- Add listener
  }

  @override
  void dispose() {
    rosterSyncNotifier.removeListener(_onRosterChanged);
    super.dispose();
  }

  void _onRosterChanged() {
    if (mounted) {
      _fetchStudents();
    }
  }

  String _formatDate(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    await Future.wait([_fetchCourses(), _fetchStudents()]);

    if (_dynamicCourses.isNotEmpty && _selectedCourse.isEmpty) {
      _selectedCourse = _courseCatalog.first;
    }

    await _fetchAttendance();

    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _showMonthlyOverviewModal() {
    DateTime overviewMonth = DateTime(_selectedDate.year, _selectedDate.month);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF131B2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final startOfMonth = DateTime(
              overviewMonth.year,
              overviewMonth.month,
              1,
            );
            final endOfMonth = DateTime(
              overviewMonth.year,
              overviewMonth.month + 1,
              0,
            );

            final startStr = _formatDate(startOfMonth);
            final endStr = _formatDate(endOfMonth);

            return FutureBuilder<List>(
              future: _supabase
                  .from('attendance')
                  .select('student_id, status, date')
                  .eq('course', _selectedCourse)
                  .gte('date', startStr)
                  .lte('date', endStr),
              builder: (ctx, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(
                    height: 380,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: Color(0xFF2563EB),
                      ),
                    ),
                  );
                }

                final rawData = snapshot.data ?? [];
                final enrolled = _enrolledStudents;

                // Total unique dates recorded for this month
                final recordedDates = rawData
                    .map((e) => e['date'].toString())
                    .toSet();
                final totalSessions = recordedDates.length;

                // Build student aggregates: student_id -> {present: count, absent: count, late: count}
                final Map<String, Map<String, int>> studentStats = {};
                for (var s in enrolled) {
                  studentStats[s.id] = {'present': 0, 'absent': 0, 'late': 0};
                }

                for (var row in rawData) {
                  final sid = (row['student_id'] ?? '').toString();
                  final st = (row['status'] ?? '').toString().toLowerCase();
                  if (studentStats.containsKey(sid) &&
                      studentStats[sid]!.containsKey(st)) {
                    studentStats[sid]![st] = (studentStats[sid]![st] ?? 0) + 1;
                  }
                }

                // Compute overall batch percentage
                int totalPresentAll = 0;
                int totalSlotsAll =
                    enrolled.length * (totalSessions > 0 ? totalSessions : 1);
                for (var s in enrolled) {
                  final stats = studentStats[s.id]!;
                  totalPresentAll +=
                      stats['present']! +
                      (stats['late']! > 0 ? (stats['late']! ~/ 2) : 0);
                }
                final batchPercentage = totalSlotsAll > 0 && totalSessions > 0
                    ? ((totalPresentAll / (enrolled.length * totalSessions)) *
                              100)
                          .clamp(0.0, 100.0)
                    : 0.0;

                const monthNames = [
                  'January',
                  'February',
                  'March',
                  'April',
                  'May',
                  'June',
                  'July',
                  'August',
                  'September',
                  'October',
                  'November',
                  'December',
                ];

                return Container(
                  height: MediaQuery.of(modalCtx).size.height * 0.85,
                  padding: const EdgeInsets.only(
                    top: 20,
                    left: 16,
                    right: 16,
                    bottom: 16,
                  ),
                  child: Column(
                    children: [
                      // Header & Month Navigator
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.analytics_rounded,
                                    color: Color(0xFF38BDF8),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Monthly Overview: $_selectedCourse',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$totalSessions classes conducted this month',
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white38,
                              size: 20,
                            ),
                            onPressed: () => Navigator.pop(modalCtx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Month Switcher Ribbon
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A0E1A),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF1F293D)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.chevron_left_rounded,
                                color: Colors.white70,
                                size: 18,
                              ),
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                setModalState(() {
                                  overviewMonth = DateTime(
                                    overviewMonth.year,
                                    overviewMonth.month - 1,
                                  );
                                });
                              },
                            ),
                            Text(
                              '${monthNames[overviewMonth.month - 1]} ${overviewMonth.year}',
                              style: const TextStyle(
                                color: Color(0xFF38BDF8),
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.chevron_right_rounded,
                                color: Colors.white70,
                                size: 18,
                              ),
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                setModalState(() {
                                  overviewMonth = DateTime(
                                    overviewMonth.year,
                                    overviewMonth.month + 1,
                                  );
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Metric Summary Banner
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          color: const Color(0xFF1E293B).withValues(alpha: 0.6),
                          border: Border.all(color: const Color(0xFF334155)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            Column(
                              children: [
                                Text(
                                  '${batchPercentage.toStringAsFixed(1)}%',
                                  style: const TextStyle(
                                    color: Color(0xFF4ADE80),
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Batch Average',
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              width: 1,
                              height: 28,
                              color: const Color(0xFF334155),
                            ),
                            Column(
                              children: [
                                Text(
                                  '$totalSessions',
                                  style: const TextStyle(
                                    color: Color(0xFF38BDF8),
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Total Sessions',
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            Container(
                              width: 1,
                              height: 28,
                              color: const Color(0xFF334155),
                            ),
                            Column(
                              children: [
                                Text(
                                  '${enrolled.length}',
                                  style: const TextStyle(
                                    color: Color(0xFFA855F7),
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Enrolled',
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Student Breakdown List
                      Expanded(
                        child: enrolled.isEmpty
                            ? const Center(
                                child: Text(
                                  'No students enrolled in this course.',
                                  style: TextStyle(
                                    color: Colors.white38,
                                    fontSize: 13,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: enrolled.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (itemCtx, idx) {
                                  final s = enrolled[idx];
                                  final stats =
                                      studentStats[s.id] ??
                                      {'present': 0, 'absent': 0, 'late': 0};
                                  final present = stats['present']!;
                                  final absent = stats['absent']!;
                                  final lateCount = stats['late']!;

                                  final double pct = totalSessions > 0
                                      ? (((present + (lateCount * 0.5)) /
                                                    totalSessions) *
                                                100)
                                            .clamp(0.0, 100.0)
                                      : 0.0;

                                  final Color badgeColor = pct >= 75.0
                                      ? const Color(0xFF22C55E)
                                      : (pct >= 60.0
                                            ? const Color(0xFFF59E0B)
                                            : const Color(0xFFEF4444));

                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0A0E1A),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: const Color(0xFF1F293D),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 16,
                                          backgroundColor: const Color(
                                            0xFF2563EB,
                                          ).withValues(alpha: 0.2),
                                          child: Text(
                                            s.name.isNotEmpty
                                                ? s.name[0].toUpperCase()
                                                : '?',
                                            style: const TextStyle(
                                              color: Color(0xFF38BDF8),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                s.name,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13.5,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 3),
                                              Row(
                                                children: [
                                                  _statusCount(
                                                    'P',
                                                    present,
                                                    const Color(0xFF4ADE80),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  _statusCount(
                                                    'A',
                                                    absent,
                                                    const Color(0xFFF87171),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  _statusCount(
                                                    'L',
                                                    lateCount,
                                                    const Color(0xFFFBBF24),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),

                                        // Percentage Pill
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: badgeColor.withValues(
                                              alpha: 0.15,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                            border: Border.all(
                                              color: badgeColor.withValues(
                                                alpha: 0.4,
                                              ),
                                            ),
                                          ),
                                          child: Text(
                                            '${pct.toStringAsFixed(1)}%',
                                            style: TextStyle(
                                              color: badgeColor,
                                              fontSize: 12,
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
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _statusCount(String label, int count, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label: ',
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          '$count',
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Future<void> _fetchCourses() async {
    try {
      final data = await _supabase
          .from('courses')
          .select('name')
          .order('name', ascending: true);

      if (mounted) {
        setState(() {
          _dynamicCourses = (data as List)
              .map((row) => (row['name'] ?? '').toString().trim())
              .where((name) => name.isNotEmpty)
              .toList();
        });
      }
    } catch (e) {
      debugPrint('Error loading courses for attendance: $e');
    }
  }

  Future<void> _fetchStudents() async {
    try {
      final data = await _supabase
          .from('students')
          .select()
          .order('name', ascending: true);

      if (mounted) {
        setState(() {
          _allStudents = (data as List)
              .map((row) => Student.fromMap(row))
              .toList();
        });
      }
    } catch (e) {
      debugPrint('Error loading students for attendance: $e');
    }
  }

  List<String> get _courseCatalog {
    final sorted = List<String>.from(_dynamicCourses);
    sorted.sort((a, b) {
      final countA = _allStudents.where((s) {
        final list = s.course.split(',').map((c) => c.trim().toLowerCase());
        return list.contains(a.toLowerCase());
      }).length;
      final countB = _allStudents.where((s) {
        final list = s.course.split(',').map((c) => c.trim().toLowerCase());
        return list.contains(b.toLowerCase());
      }).length;
      return countB.compareTo(countA);
    });
    return sorted;
  }

  Future<void> _fetchAttendance() async {
    if (_selectedCourse.isEmpty) return;

    final dateStr = _formatDate(_selectedDate);
    try {
      final data = await _supabase
          .from('attendance')
          .select('student_id, status')
          .eq('course', _selectedCourse)
          .eq('date', dateStr);

      final Map<String, String> map = {};
      for (var row in (data as List)) {
        final sid = (row['student_id'] ?? '').toString().trim();
        final st = (row['status'] ?? '').toString().trim().toLowerCase();
        if (sid.isNotEmpty) {
          map[sid] = st;
        }
      }

      if (mounted) {
        setState(() => _attendanceMap = map);
      }
    } catch (e) {
      debugPrint('Error fetching attendance records: $e');
    }
  }

  List<Student> get _enrolledStudents {
    if (_selectedCourse.isEmpty) return [];
    return _allStudents.where((s) {
      final list = s.course.split(',').map((c) => c.trim().toLowerCase());
      return list.contains(_selectedCourse.toLowerCase());
    }).toList();
  }

  Future<void> _setStatus(String studentId, String status) async {
    if (!guardDemoAction(context)) return;
    if (!_isToday) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text(
            'Past attendance records are locked and cannot be edited.',
          ),
        ),
      );
      return;
    }

    final prevStatus = _attendanceMap[studentId];
    setState(() {
      _attendanceMap[studentId] = status;
    });

    try {
      await _supabase.from('attendance').upsert({
        'student_id': studentId.trim(),
        'course': _selectedCourse,
        'date': _formatDate(_selectedDate),
        'status': status,
      }, onConflict: 'student_id,course,date');
    } catch (e) {
      if (mounted) {
        setState(() {
          if (prevStatus == null) {
            _attendanceMap.remove(studentId);
          } else {
            _attendanceMap[studentId] = prevStatus;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            content: Text('Failed to update attendance: $e'),
          ),
        );
      }
    }
  }

  Future<void> _markAllPresent() async {
    if (!guardDemoAction(context)) return;
    if (!_isToday) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFFDC2626),
          content: Text(
            'Past attendance records are locked and cannot be edited.',
          ),
        ),
      );
      return;
    }

    final students = _enrolledStudents;
    if (students.isEmpty) return;

    setState(() => _isSaving = true);
    final dateStr = _formatDate(_selectedDate);

    final payload = students
        .map(
          (s) => {
            'student_id': s.id.trim(),
            'course': _selectedCourse,
            'date': dateStr,
            'status': 'present',
          },
        )
        .toList();

    try {
      await _supabase
          .from('attendance')
          .upsert(payload, onConflict: 'student_id,course,date');

      setState(() {
        for (var s in students) {
          _attendanceMap[s.id] = 'present';
        }
        _isSaving = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFF22C55E),
            content: Text('All enrolled students marked Present!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            content: Text('Failed to mark all present: $e'),
          ),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(now) ? now : _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year, now.month, now.day),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF2563EB),
              onPrimary: Colors.white,
              surface: Color(0xFF131B2E),
              onSurface: Colors.white,
            ), dialogTheme: DialogThemeData(backgroundColor: const Color(0xFF131B2E)),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      await _fetchAttendance();
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = _courseCatalog;
    final students = _enrolledStudents;

    final presentCount = students
        .where((s) => _attendanceMap[s.id] == 'present')
        .length;
    final absentCount = students
        .where((s) => _attendanceMap[s.id] == 'absent')
        .length;
    final lateCount = students
        .where((s) => _attendanceMap[s.id] == 'late')
        .length;
    final unmarkedCount =
        students.length - (presentCount + absentCount + lateCount);

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF131B2E),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded, color: Colors.white, size: 20),
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
        title: const Text(
          'Daily Attendance',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Colors.white,
            letterSpacing: 0.3,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.bar_chart_rounded,
              color: Color(0xFF38BDF8),
              size: 20,
            ),
            tooltip: 'Monthly Overview',
            onPressed: _showMonthlyOverviewModal,
          ),
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white70,
              size: 19,
            ),
            tooltip: 'Sync Attendance',
            onPressed: () async {
              setState(() => _isLoading = true);
              await _loadInitialData();
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 12.0,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      // Date Selector Ribbon
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131B2E),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF1F293D)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // LEFT: Previous Day (<)
                            IconButton(
                              icon: const Icon(
                                Icons.chevron_left_rounded,
                                color: Colors.white70,
                                size: 20,
                              ),
                              visualDensity: VisualDensity.compact,
                              onPressed: () async {
                                setState(() {
                                  _selectedDate = _selectedDate.subtract(
                                    const Duration(days: 1),
                                  );
                                });
                                await _fetchAttendance();
                              },
                            ),

                            // CENTER: Date Picker (Limited up to Today)
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: _pickDate,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.calendar_month_rounded,
                                      color: Color(0xFF38BDF8),
                                      size: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _formatDate(_selectedDate),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.arrow_drop_down_rounded,
                                      color: Colors.white38,
                                      size: 18,
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // RIGHT: Next Day (>) - Clamped to Today
                            IconButton(
                              icon: Icon(
                                Icons.chevron_right_rounded,
                                color: _isToday
                                    ? Colors.white24
                                    : Colors.white70,
                                size: 20,
                              ),
                              visualDensity: VisualDensity.compact,
                              onPressed: _isToday
                                  ? null
                                  : () async {
                                      final now = DateTime.now();
                                      final todayOnly = DateTime(
                                        now.year,
                                        now.month,
                                        now.day,
                                      );
                                      final nextDate = _selectedDate.add(
                                        const Duration(days: 1),
                                      );

                                      if (DateTime(
                                        nextDate.year,
                                        nextDate.month,
                                        nextDate.day,
                                      ).isAfter(todayOnly)) {
                                        return;
                                      }

                                      setState(() {
                                        _selectedDate = nextDate;
                                      });
                                      await _fetchAttendance();
                                    },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Course Selection Horizontal Ribbon
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: catalog.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (ctx, idx) {
                            final cName = catalog[idx];
                            final isSelected = _selectedCourse == cName;
                            final count = _allStudents.where((s) {
                              final list = s.course
                                  .split(',')
                                  .map((c) => c.trim().toLowerCase());
                              return list.contains(cName.toLowerCase());
                            }).length;

                            return ChoiceChip(
                              label: Text('$cName ($count)'),
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.white60,
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                              selected: isSelected,
                              selectedColor: const Color(0xFF2563EB),
                              backgroundColor: const Color(0xFF131B2E),
                              side: BorderSide(
                                color: isSelected
                                    ? const Color(0xFF38BDF8)
                                    : const Color(0xFF1F293D),
                              ),
                              onSelected: (_) async {
                                setState(() => _selectedCourse = cName);
                                await _fetchAttendance();
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Attendance Summary Header Card
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF131B2E),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF1F293D)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _StatPill(
                                  label: 'Present',
                                  val: presentCount.toString(),
                                  color: const Color(0xFF22C55E),
                                ),
                                _StatPill(
                                  label: 'Absent',
                                  val: absentCount.toString(),
                                  color: const Color(0xFFEF4444),
                                ),
                                _StatPill(
                                  label: 'Late',
                                  val: lateCount.toString(),
                                  color: const Color(0xFFF59E0B),
                                ),
                                _StatPill(
                                  label: 'Unmarked',
                                  val: unmarkedCount.toString(),
                                  color: Colors.white38,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _isToday
                                      ? '${students.length} students enrolled in $_selectedCourse'
                                      : 'Viewing archive (${students.length} enrolled)',
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11.5,
                                  ),
                                ),
                                if (_isToday)
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      foregroundColor: const Color(0xFF38BDF8),
                                    ),
                                    onPressed: _isSaving
                                        ? null
                                        : _markAllPresent,
                                    icon: const Icon(
                                      Icons.done_all_rounded,
                                      size: 15,
                                    ),
                                    label: const Text(
                                      'Mark All Present',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white10,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.lock_outline_rounded,
                                          color: Colors.white54,
                                          size: 12,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Locked (Read-Only)',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ]),
                  ),
                ),

                // Roster with 1-tap toggles
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  sliver: students.isEmpty
                      ? const SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(
                              child: Text(
                                'No students enrolled in this course.',
                                style: TextStyle(
                                  color: Colors.white38,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        )
                      : SliverList.separated(
                          itemCount: students.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 8),
                          itemBuilder: (ctx, idx) {
                            final s = students[idx];
                            final status = _attendanceMap[s.id];

                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF131B2E),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: status == 'absent'
                                      ? const Color(0xFFEF4444)
                                            .withValues(alpha: 0.35)
                                      : const Color(0xFF1F293D),
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: const Color(0xFF2563EB)
                                        .withValues(alpha: 0.2),
                                    child: Text(
                                      s.name.isNotEmpty
                                          ? s.name[0].toUpperCase()
                                          : '?',
                                      style: const TextStyle(
                                        color: Color(0xFF38BDF8),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.name,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          s.id,
                                          style: const TextStyle(
                                            color: Colors.white38,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),

                                  // 1-Tap Toggle Action Pills (Locked on past dates)
                                  _StatusActionPill(
                                    label: 'P',
                                    fullName: 'Present',
                                    isActive: status == 'present',
                                    isLocked: !_isToday,
                                    activeColor: const Color(0xFF22C55E),
                                    onTap: () => _setStatus(s.id, 'present'),
                                  ),
                                  const SizedBox(width: 6),
                                  _StatusActionPill(
                                    label: 'A',
                                    fullName: 'Absent',
                                    isActive: status == 'absent',
                                    isLocked: !_isToday,
                                    activeColor: const Color(0xFFEF4444),
                                    onTap: () => _setStatus(s.id, 'absent'),
                                  ),
                                  const SizedBox(width: 6),
                                  _StatusActionPill(
                                    label: 'L',
                                    fullName: 'Late',
                                    isActive: status == 'late',
                                    isLocked: !_isToday,
                                    activeColor: const Color(0xFFF59E0B),
                                    onTap: () => _setStatus(s.id, 'late'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 32)),
              ],
            ),
    );
  }
}

class _StatusActionPill extends StatelessWidget {
  final String label;
  final String fullName;
  final bool isActive;
  final bool isLocked;
  final Color activeColor;
  final VoidCallback onTap;

  const _StatusActionPill({
    required this.label,
    required this.fullName,
    required this.isActive,
    this.isLocked = false,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: isLocked ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 32,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive
              ? (isLocked
                    ? activeColor.withValues(alpha: 0.15)
                    : activeColor.withValues(alpha: 0.25))
              : (isLocked ? const Color(0xFF0F1524) : const Color(0xFF0A0E1A)),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isActive
                ? (isLocked ? activeColor.withValues(alpha: 0.5) : activeColor)
                : const Color(0xFF1F293D),
            width: isActive ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive
                ? (isLocked ? activeColor.withValues(alpha: 0.7) : activeColor)
                : (isLocked ? Colors.white24 : Colors.white54),
            fontWeight: FontWeight.bold,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String val;
  final Color color;

  const _StatPill({
    required this.label,
    required this.val,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          val,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: Colors.white38, fontSize: 11),
        ),
      ],
    );
  }
}

