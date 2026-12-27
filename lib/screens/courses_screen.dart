import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/course.dart';
import '../models/student.dart';
import '../utils/app_events.dart';

class CoursesScreen extends StatefulWidget {
  final VoidCallback? onSignOut;

  const CoursesScreen({super.key, this.onSignOut});

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  final _supabase = Supabase.instance.client;
  List<Course> _courses = [];
  List<Student> _allStudents = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCoursesAndEnrollments();
    rosterSyncNotifier.addListener(_onRosterChanged);
  }

  @override
  void dispose() {
    rosterSyncNotifier.removeListener(_onRosterChanged);
    super.dispose();
  }

  void _onRosterChanged() {
    if (mounted) {
      _loadCoursesAndEnrollments();
    }
  }

  Future<void> _loadCoursesAndEnrollments() async {
    setState(() => _isLoading = true);
    try {
      final coursesRes = await _supabase
          .from('courses')
          .select()
          .order('name', ascending: true);
      final studentsRes = await _supabase.from('students').select('course');

      if (mounted) {
        setState(() {
          _courses = (coursesRes as List)
              .map((row) => Course.fromMap(row))
              .toList();
          _allStudents = (studentsRes as List)
              .map((row) => Student.fromMap(row))
              .toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading courses: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  int _getEnrollmentCount(String courseName) {
    return _allStudents.where((s) {
      final list = s.course.split(',').map((c) => c.trim().toLowerCase());
      return list.contains(courseName.toLowerCase());
    }).length;
  }

  void _showAddEditCourseDialog([Course? course]) {
    if (!guardDemoAction(context)) return;
    final nameCtrl = TextEditingController(text: course?.name ?? '');
    final feeCtrl = TextEditingController(
      text: course != null ? course.feeAmount.toInt().toString() : '2000',
    );
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF131B2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            course == null ? 'Add Track / Course' : 'Edit Rate: ${course.name}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: const InputDecoration(
                  labelText: 'Course Name',
                  labelStyle: TextStyle(color: Colors.white54, fontSize: 12),
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: feeCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: const InputDecoration(
                  labelText: 'Default Fee Amount (₹)',
                  labelStyle: TextStyle(color: Colors.white54, fontSize: 12),
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text(
                'Cancel',
                style: TextStyle(color: Colors.white54),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final fee =
                          double.tryParse(feeCtrl.text.trim()) ?? 1000.0;
                      if (name.isEmpty) return;

                      setDialogState(() => isSaving = true);
                      try {
                        if (course == null) {
                          await _supabase.from('courses').insert({
                            'name': name,
                            'fee_amount': fee,
                          });
                        } else {
                          await _supabase
                              .from('courses')
                              .update({'name': name, 'fee_amount': fee})
                              .eq('id', course.id);
                        }
                        triggerRosterSync();
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        _loadCoursesAndEnrollments();
                      } catch (err) {
                        setDialogState(() => isSaving = false);
                        if (dialogCtx.mounted) {
                          ScaffoldMessenger.of(dialogCtx).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFFDC2626),
                              content: Text('Error: $err'),
                            ),
                          );
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text('Save Track'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          'Courses & Catalog',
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
              Icons.refresh_rounded,
              color: Colors.white70,
              size: 19,
            ),
            tooltip: 'Sync Courses',
            onPressed: _loadCoursesAndEnrollments,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text(
          'Add Track',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        onPressed: () => _showAddEditCourseDialog(),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              itemCount: _courses.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (ctx, idx) {
                final course = _courses[idx];
                final count = _getEnrollmentCount(course.name);

                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131B2E),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF1F293D)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFA855F7)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.school_rounded,
                          color: Color(0xFFA855F7),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              course.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$count active students enrolled',
                              style: const TextStyle(
                                color: Colors.white38,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2563EB)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '₹${course.feeAmount.toInt()}',
                          style: const TextStyle(
                            color: Color(0xFF38BDF8),
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: Colors.white38,
                          size: 16,
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _showAddEditCourseDialog(course),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

