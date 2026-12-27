import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/student.dart';
import '../utils/app_events.dart';
import '../widgets/student_profile_dialog.dart';

class AdminDashboardScreen extends StatefulWidget {
  final VoidCallback onSignOut;

  const AdminDashboardScreen({super.key, required this.onSignOut});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _supabase = Supabase.instance.client;
  List<Student> _allStudents = [];
  bool _isLoading = true;

  String _activeViewTab = '';
  String _searchQuery = '';
  String _selectedCourseFilter = 'All';
  Timer? _searchDebounce;

  final Map<String, double> _courseRates = {
    'C': 2000.0,
    'DSA': 2000.0,
    'Maths': 1000.0,
    'Web Development': 4000.0,
    'DBMS': 1000.0,
  };

  @override
  void initState() {
    super.initState();
    _fetchStudents();
    _fetchCourses();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _fetchCourses() async {
    try {
      final data = await _supabase
          .from('courses')
          .select('name, fee_amount')
          .order('name', ascending: true);

      if (mounted) {
        setState(() {
          _courseRates.clear();
          for (var item in (data as List)) {
            final name = (item['name'] ?? '').toString();
            final fee = (item['fee_amount'] as num?)?.toDouble() ?? 1000.0;
            if (name.isNotEmpty) {
              _courseRates[name] = fee;
            }
          }
        });
      }
    } catch (e) {
      debugPrint('Failed to fetch dynamic courses: $e');
    }
  }

  Future<void> _fetchStudents() async {
    try {
      final data = await _supabase
          .from('students')
          .select()
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _allStudents = (data as List)
              .map((row) => Student.fromMap(row))
              .toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            content: Text('Database error: $e'),
          ),
        );
      }
    }
  }

  void _confirmDeleteStudent(Student student) {
    if (!guardDemoAction(context)) return;
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF131B2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Delete Student',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        content: Text(
          'Are you sure you want to remove ${student.name} (${student.id})? This cannot be undone.',
          style: const TextStyle(color: Colors.white70, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white54, fontSize: 13),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              try {
                await _supabase.from('students').delete().eq('id', student.id);
                setState(() {
                  _allStudents.removeWhere((s) => s.id == student.id);
                });
                triggerRosterSync();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: const Color(0xFF22C55E),
                      content: Text('${student.name} removed from roster.'),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: Colors.redAccent,
                      content: Text('Delete failed: $e'),
                    ),
                  );
                }
              }
            },
            child: const Text(
              'Delete',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showEditStudentDialog(Student student) {
    if (!guardDemoAction(context)) return;
    final nameCtrl = TextEditingController(text: student.name);
    final phoneCtrl = TextEditingController(text: student.phone);
    final parentPhoneCtrl = TextEditingController(text: student.parentPhone);
    final paidFeeCtrl = TextEditingController(
      text: student.paidFee.toInt().toString(),
    );

    final Set<String> selectedCourses = student.course
        .split(',')
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toSet();

    final List<String> safeCourseList = _courseRates.keys.toList();

    double calculateCombinedFee() {
      return selectedCourses.fold(
        0.0,
        (sum, course) => sum + (_courseRates[course] ?? 1000.0),
      );
    }

    final totalFeeCtrl = TextEditingController(
      text: student.totalFee.toInt().toString(),
    );
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF131B2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 24,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.edit_note_rounded,
                              color: Color(0xFF38BDF8),
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Edit ${student.name.split(' ').first} (${student.id})',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: Colors.white54,
                            size: 18,
                          ),
                          onPressed: () => Navigator.pop(modalCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildInput(
                      label: 'Full Name',
                      controller: nameCtrl,
                      icon: Icons.person_outline,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildInput(
                            label: 'Student Phone',
                            controller: phoneCtrl,
                            icon: Icons.phone_android_rounded,
                            isNumber: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildInput(
                            label: 'Parent Phone',
                            controller: parentPhoneCtrl,
                            icon: Icons.contact_phone_outlined,
                            isNumber: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: const Color(0xFF0A0E1A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: const BorderSide(color: Color(0xFF1F293D)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Theme(
                        data: Theme.of(modalCtx)
                            .copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          initiallyExpanded: false,
                          leading: const Icon(
                            Icons.school_outlined,
                            color: Color(0xFF38BDF8),
                            size: 17,
                          ),
                          title: Text(
                            selectedCourses.isEmpty
                                ? 'Select Courses'
                                : selectedCourses.join(', '),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB)
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${selectedCourses.length} selected',
                              style: const TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          children: safeCourseList.map((course) {
                            final isChecked = selectedCourses.contains(course);
                            final fee = (_courseRates[course] ?? 1000.0)
                                .toInt();

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.0,
                                vertical: 2.0,
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isChecked
                                      ? const Color(0xFF2563EB)
                                            .withValues(alpha: 0.18)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isChecked
                                        ? const Color(0xFF38BDF8)
                                              .withValues(alpha: 0.4)
                                        : Colors.transparent,
                                  ),
                                ),
                                child: CheckboxListTile(
                                  dense: true,
                                  activeColor: const Color(0xFF2563EB),
                                  checkColor: Colors.white,
                                  side: BorderSide(
                                    color: isChecked
                                        ? const Color(0xFF38BDF8)
                                        : Colors.white38,
                                    width: 1.5,
                                  ),
                                  title: Text(
                                    course,
                                    style: TextStyle(
                                      color: isChecked
                                          ? Colors.white
                                          : Colors.white60,
                                      fontSize: 13,
                                      fontWeight: isChecked
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '₹$fee',
                                    style: TextStyle(
                                      color: isChecked
                                          ? const Color(0xFF38BDF8)
                                          : Colors.white38,
                                      fontSize: 11,
                                    ),
                                  ),
                                  value: isChecked,
                                  onChanged: (val) {
                                    setModalState(() {
                                      if (val == true) {
                                        selectedCourses.add(course);
                                      } else if (selectedCourses.length > 1) {
                                        selectedCourses.remove(course);
                                      }
                                      totalFeeCtrl.text = calculateCombinedFee()
                                          .toInt()
                                          .toString();
                                    });
                                  },
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildInput(
                            label: 'Total Fee (₹)',
                            controller: totalFeeCtrl,
                            icon: Icons.currency_rupee_rounded,
                            isNumber: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildInput(
                            label: 'Paid Fee (₹)',
                            controller: paidFeeCtrl,
                            icon: Icons.payments_outlined,
                            isNumber: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final name = nameCtrl.text.trim();
                              final phone = phoneCtrl.text.trim();
                              final parentPhone = parentPhoneCtrl.text.trim();
                              final totalFee =
                                  double.tryParse(totalFeeCtrl.text.trim()) ??
                                  student.totalFee;
                              final paidFee =
                                  double.tryParse(paidFeeCtrl.text.trim()) ??
                                  student.paidFee;

                              if (name.isEmpty || phone.isEmpty) {
                                ScaffoldMessenger.of(modalCtx).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: Colors.redAccent,
                                    content: Text(
                                      'Name and Phone are required.',
                                    ),
                                  ),
                                );
                                return;
                              }

                              setModalState(() => isSubmitting = true);
                              final updatedCourses = selectedCourses.join(', ');

                              final updatedStudent = Student(
                                id: student.id,
                                name: name,
                                course: updatedCourses,
                                phone: phone,
                                totalFee: totalFee,
                                paidFee: paidFee,
                                parentPhone: parentPhone.isEmpty
                                    ? phone
                                    : parentPhone,
                              );

                              try {
                                await _supabase
                                    .from('students')
                                    .update(updatedStudent.toMap())
                                    .eq('id', student.id);

                                if (modalCtx.mounted) Navigator.pop(modalCtx);

                                setState(() {
                                  final idx = _allStudents.indexWhere(
                                    (s) => s.id == student.id,
                                  );
                                  if (idx != -1) {
                                    _allStudents[idx] = updatedStudent;
                                  }
                                });

                                triggerRosterSync();

                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: const Color(0xFF22C55E),
                                      content: Text(
                                        'Updated details for ${updatedStudent.name}!',
                                      ),
                                    ),
                                  );
                                }
                              } catch (err) {
                                setModalState(() => isSubmitting = false);
                                if (modalCtx.mounted) {
                                  ScaffoldMessenger.of(modalCtx).showSnackBar(
                                    SnackBar(
                                      backgroundColor: Colors.redAccent,
                                      content: Text('Update failed: $err'),
                                    ),
                                  );
                                }
                              }
                            },
                      child: isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Save Changes',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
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

  Future<void> _showAddStudentDialog() async {
    if (!guardDemoAction(context)) return;
    try {
      final courseData = await _supabase
          .from('courses')
          .select('name, fee_amount')
          .order('name', ascending: true);

      if (mounted) {
        setState(() {
          _courseRates.clear();
          for (var item in (courseData as List)) {
            final name = (item['name'] ?? '').toString();
            final fee = (item['fee_amount'] as num?)?.toDouble() ?? 1000.0;
            if (name.isNotEmpty) {
              _courseRates[name] = fee;
            }
          }
        });
      }
    } catch (e) {
      debugPrint('Error fetching latest course rates: $e');
    }

    if (!mounted) return;

    int nextSerial = 1;
    if (_allStudents.isNotEmpty) {
      final serials = _allStudents
          .map((s) {
            final idStr = s.id.trim();
            if (idStr.toUpperCase().startsWith('STU-')) {
              final numberPart = idStr.substring(3);
              return int.tryParse(numberPart) ?? 0;
            }
            return int.tryParse(idStr) ?? 0;
          })
          .where((num) => num > 0)
          .toList();

      if (serials.isNotEmpty) {
        serials.sort();
        nextSerial = serials.last + 1;
      } else {
        nextSerial = _allStudents.length + 1;
      }
    }

    final defaultId = 'STU-${nextSerial.toString().padLeft(3, '0')}';
    final idCtrl = TextEditingController(text: defaultId);
    final nameCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final parentContactCtrl = TextEditingController();

    final List<String> safeCourseList = _courseRates.keys.toList();
    final Set<String> selectedCourses = {
      if (safeCourseList.isNotEmpty) safeCourseList.first else 'C',
    };

    double calculateCombinedFee() {
      return selectedCourses.fold(
        0.0,
        (sum, course) => sum + (_courseRates[course] ?? 1000.0),
      );
    }

    final totalFeeCtrl = TextEditingController(
      text: calculateCombinedFee().toInt().toString(),
    );
    final paidFeeCtrl = TextEditingController(text: '0');
    bool isSubmitting = false;

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF131B2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 24,
                bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'New Student Admission',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.close,
                            color: Colors.white54,
                            size: 18,
                          ),
                          onPressed: () => Navigator.pop(modalCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _buildInput(
                      label: 'Student ID',
                      controller: idCtrl,
                      icon: Icons.badge_outlined,
                    ),
                    const SizedBox(height: 8),
                    _buildInput(
                      label: 'Full Name',
                      controller: nameCtrl,
                      icon: Icons.person_outline,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildInput(
                            label: 'Contact Number',
                            controller: contactCtrl,
                            icon: Icons.phone_android_rounded,
                            isNumber: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildInput(
                            label: 'Parent Contact',
                            controller: parentContactCtrl,
                            icon: Icons.contact_phone_outlined,
                            isNumber: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Material(
                      color: const Color(0xFF0A0E1A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: const BorderSide(color: Color(0xFF1F293D)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Theme(
                        data: Theme.of(modalCtx)
                            .copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          leading: const Icon(
                            Icons.school_outlined,
                            color: Color(0xFF38BDF8),
                            size: 17,
                          ),
                          title: Text(
                            selectedCourses.isEmpty
                                ? 'Select Courses'
                                : selectedCourses.join(', '),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB)
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '${selectedCourses.length} selected',
                              style: const TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          children: safeCourseList.map((course) {
                            final isChecked = selectedCourses.contains(course);
                            final fee = (_courseRates[course] ?? 1000.0)
                                .toInt();

                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.0,
                                vertical: 2.0,
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isChecked
                                      ? const Color(0xFF2563EB)
                                            .withValues(alpha: 0.18)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isChecked
                                        ? const Color(0xFF38BDF8)
                                              .withValues(alpha: 0.4)
                                        : Colors.transparent,
                                  ),
                                ),
                                child: CheckboxListTile(
                                  dense: true,
                                  activeColor: const Color(0xFF2563EB),
                                  checkColor: Colors.white,
                                  side: BorderSide(
                                    color: isChecked
                                        ? const Color(0xFF38BDF8)
                                        : Colors.white38,
                                    width: 1.5,
                                  ),
                                  title: Text(
                                    course,
                                    style: TextStyle(
                                      color: isChecked
                                          ? Colors.white
                                          : Colors.white60,
                                      fontSize: 13.5,
                                      fontWeight: isChecked
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '₹$fee',
                                    style: TextStyle(
                                      color: isChecked
                                          ? const Color(0xFF38BDF8)
                                          : Colors.white38,
                                      fontSize: 11.5,
                                      fontWeight: isChecked
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
                                  ),
                                  value: isChecked,
                                  onChanged: (val) {
                                    setModalState(() {
                                      if (val == true) {
                                        selectedCourses.add(course);
                                      } else if (selectedCourses.length > 1) {
                                        selectedCourses.remove(course);
                                      }
                                      totalFeeCtrl.text = calculateCombinedFee()
                                          .toInt()
                                          .toString();
                                    });
                                  },
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildInput(
                            label: 'Total Fee (₹)',
                            controller: totalFeeCtrl,
                            icon: Icons.currency_rupee_rounded,
                            isNumber: true,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildInput(
                            label: 'Paid at Admission (₹)',
                            controller: paidFeeCtrl,
                            icon: Icons.payments_outlined,
                            isNumber: true,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final studentId = idCtrl.text.trim();
                              final name = nameCtrl.text.trim();
                              final contact = contactCtrl.text.trim();
                              final parentContact = parentContactCtrl.text
                                  .trim();
                              final totalFee =
                                  double.tryParse(totalFeeCtrl.text.trim()) ??
                                  calculateCombinedFee();
                              final initialPaid =
                                  double.tryParse(paidFeeCtrl.text.trim()) ??
                                  0.0;

                              if (name.isEmpty ||
                                  contact.isEmpty ||
                                  studentId.isEmpty) {
                                ScaffoldMessenger.of(modalCtx).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: Colors.redAccent,
                                    content: Text(
                                      'Please fill all required fields.',
                                    ),
                                  ),
                                );
                                return;
                              }

                              if (initialPaid > totalFee) {
                                ScaffoldMessenger.of(modalCtx).showSnackBar(
                                  const SnackBar(
                                    backgroundColor: Colors.redAccent,
                                    content: Text(
                                      'Paid fee cannot exceed total course fee.',
                                    ),
                                  ),
                                );
                                return;
                              }

                              setModalState(() => isSubmitting = true);
                              final combinedCourseNames = selectedCourses.join(
                                ', ',
                              );

                              final newStudent = Student(
                                id: studentId,
                                name: name,
                                course: combinedCourseNames,
                                phone: contact,
                                totalFee: totalFee,
                                paidFee: initialPaid,
                                parentPhone: parentContact.isEmpty
                                    ? contact
                                    : parentContact,
                              );

                              try {
                                await _supabase
                                    .from('students')
                                    .insert(newStudent.toMap());
                                if (initialPaid > 0) {
                                  final receiptNo =
                                      'REC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                                  await _supabase
                                      .from('fee_transactions')
                                      .insert({
                                        'student_id': newStudent.id.trim(),
                                        'amount': initialPaid,
                                        'payment_mode': 'Admission',
                                        'receipt_no': receiptNo,
                                      });
                                }
                                if (modalCtx.mounted) Navigator.pop(modalCtx);

                                setState(() {
                                  _allStudents.insert(0, newStudent);
                                });
                                triggerRosterSync();

                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: const Color(0xFF2563EB),
                                      content: Text(
                                        '${newStudent.name} admitted successfully!',
                                      ),
                                    ),
                                  );
                                }
                              } catch (err) {
                                setModalState(() => isSubmitting = false);
                                if (modalCtx.mounted) {
                                  ScaffoldMessenger.of(modalCtx).showSnackBar(
                                    SnackBar(
                                      backgroundColor: Colors.redAccent,
                                      content: Text(
                                        'Failed to save student: $err',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                      child: isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Confirm Admission',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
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

  Widget _buildInput({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    bool isNumber = false,
  }) {
    return TextField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        isDense: true,
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54, fontSize: 11.5),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: const Color(0xFF0A0E1A),
        prefixIcon: Icon(icon, color: Colors.white38, size: 14),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 32,
          minHeight: 32,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF1F293D)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF1F293D)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF2563EB)),
        ),
      ),
    );
  }

  List<Student> get _filteredStudents {
    return _allStudents.where((s) {
      final matchesSearch =
          s.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.id.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.course.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesCourse =
          _selectedCourseFilter == 'All' ||
          s.course
              .split(',')
              .map((c) => c.trim().toLowerCase())
              .contains(_selectedCourseFilter.toLowerCase());

      return matchesSearch && matchesCourse;
    }).toList();
  }

  Map<String, List<Student>> get _courseGroups {
    final Map<String, List<Student>> groups = {};
    for (var course in _courseRates.keys) {
      final enrolled = _allStudents
          .where(
            (s) => s.course
                .split(',')
                .map((c) => c.trim().toLowerCase())
                .contains(course.toLowerCase()),
          )
          .toList();
      groups[course] = enrolled;
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final totalCollected = _allStudents.fold(0.0, (sum, s) => sum + s.paidFee);
    final totalPending = _allStudents.fold(
      0.0,
      (sum, s) => sum + (s.totalFee - s.paidFee),
    );
    final overallFee = totalCollected + totalPending;
    final collectionRatio = overallFee > 0
        ? (totalCollected / overallFee)
        : 0.0;
    final filtered = _filteredStudents;
    final courseGroups = _courseGroups;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF131B2E),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded, color: Colors.white, size: 20),
          tooltip: 'Open Modules',
          onPressed: () => Scaffold.of(context).openDrawer(),
        ),
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: Image.asset(
                'assets/images/EduTrack LMS_logo.png',
                height: 24,
                width: 24,
                fit: BoxFit.contain,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.terminal_rounded,
                  color: Color(0xFF38BDF8),
                  size: 18,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'EduTrack LMS Console',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.white,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white70,
              size: 19,
            ),
            tooltip: 'Sync Cloud',
            onPressed: () {
              setState(() => _isLoading = true);
              _fetchStudents();
              _fetchCourses();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        elevation: 4,
        icon: const Icon(Icons.person_add_rounded, size: 18),
        label: const Text(
          'New Admission',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.3,
          ),
        ),
        onPressed: _showAddStudentDialog,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : RefreshIndicator(
              onRefresh: () async {
                await Future.wait([_fetchStudents(), _fetchCourses()]);
              },
              color: const Color(0xFF2563EB),
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 12.0,
                    ),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            border: Border.all(color: const Color(0xFF334155)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'FEE COLLECTION RECOVERY',
                                    style: TextStyle(
                                      color: Colors.white60,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  Text(
                                    '${(collectionRatio * 100).toStringAsFixed(1)}%',
                                    style: const TextStyle(
                                      color: Color(0xFF38BDF8),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: collectionRatio.clamp(0.0, 1.0),
                                  backgroundColor: Colors.white12,
                                  valueColor:
                                      const AlwaysStoppedAnimation<Color>(
                                        Color(0xFF22C55E),
                                      ),
                                  minHeight: 6,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Collected',
                                        style: TextStyle(
                                          color: Colors.white54,
                                          fontSize: 12,
                                        ),
                                      ),
                                      Text(
                                        '₹${totalCollected.toInt()}',
                                        style: const TextStyle(
                                          color: Color(0xFF4ADE80),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 17.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text(
                                        'Pending Due',
                                        style: TextStyle(
                                          color: Colors.white54,
                                          fontSize: 12,
                                        ),
                                      ),
                                      Text(
                                        '₹${totalPending.toInt()}',
                                        style: const TextStyle(
                                          color: Color(0xFFF87171),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 17.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  setState(() {
                                    _activeViewTab =
                                        _activeViewTab == 'students'
                                        ? ''
                                        : 'students';
                                  });
                                },
                                child: _SmallMetricCard(
                                  label: 'Total Students',
                                  val: '${_allStudents.length}',
                                  icon: Icons.groups_rounded,
                                  color: const Color(0xFF38BDF8),
                                  isSelected: _activeViewTab == 'students',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  setState(() {
                                    _activeViewTab = _activeViewTab == 'courses'
                                        ? ''
                                        : 'courses';
                                  });
                                },
                                child: _SmallMetricCard(
                                  label: 'Active Courses',
                                  val: '${_courseRates.length}',
                                  icon: Icons.school_rounded,
                                  color: const Color(0xFFA855F7),
                                  isSelected: _activeViewTab == 'courses',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        if (_activeViewTab.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            alignment: Alignment.center,
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.touch_app_outlined,
                                  size: 36,
                                  color: Colors.white24,
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'Select an option above',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Tap "Total Students" or "Active Courses" to inspect roster',
                                  style: TextStyle(
                                    color: Colors.white38,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_activeViewTab == 'students') ...[
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Container(
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF131B2E),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFF1F293D),
                                    ),
                                  ),
                                  child: TextField(
                                    onChanged: (val) {
                                      if (_searchDebounce?.isActive ?? false) {
                                        _searchDebounce!.cancel();
                                      }
                                      _searchDebounce = Timer(
                                        const Duration(milliseconds: 250),
                                        () {
                                          if (mounted) {
                                            setState(() => _searchQuery = val);
                                          }
                                        },
                                      );
                                    },
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                    ),
                                    decoration: InputDecoration(
                                      hintText:
                                          'Search student, ID, or course...',
                                      hintStyle: const TextStyle(
                                        color: Colors.white38,
                                        fontSize: 12,
                                      ),
                                      prefixIcon: const Icon(
                                        Icons.search_rounded,
                                        color: Colors.white38,
                                        size: 16,
                                      ),
                                      suffixIcon: _searchQuery.isNotEmpty
                                          ? IconButton(
                                              icon: const Icon(
                                                Icons.clear,
                                                color: Colors.white38,
                                                size: 14,
                                              ),
                                              onPressed: () {
                                                _searchDebounce?.cancel();
                                                setState(
                                                  () => _searchQuery = '',
                                                );
                                              },
                                            )
                                          : null,
                                      border: InputBorder.none,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 2,
                                child: Container(
                                  height: 44,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF131B2E),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _selectedCourseFilter == 'All'
                                          ? const Color(0xFF1F293D)
                                          : const Color(0xFF2563EB),
                                    ),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: _selectedCourseFilter,
                                      dropdownColor: const Color(0xFF131B2E),
                                      isExpanded: true,
                                      icon: const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: Color(0xFF38BDF8),
                                        size: 18,
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12.5,
                                      ),
                                      items: ['All', ..._courseRates.keys].map((
                                        courseName,
                                      ) {
                                        final count = courseName == 'All'
                                            ? _allStudents.length
                                            : _allStudents
                                                  .where(
                                                    (s) => s.course
                                                        .split(',')
                                                        .map(
                                                          (c) => c
                                                              .trim()
                                                              .toLowerCase(),
                                                        )
                                                        .contains(
                                                          courseName
                                                              .toLowerCase(),
                                                        ),
                                                  )
                                                  .length;

                                        return DropdownMenuItem<String>(
                                          value: courseName,
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  courseName == 'All'
                                                      ? 'All Courses'
                                                      : courseName,
                                                  style: TextStyle(
                                                    color:
                                                        _selectedCourseFilter ==
                                                            courseName
                                                        ? const Color(
                                                            0xFF38BDF8,
                                                          )
                                                        : Colors.white,
                                                    fontWeight:
                                                        _selectedCourseFilter ==
                                                            courseName
                                                        ? FontWeight.bold
                                                        : FontWeight.normal,
                                                    fontSize: 12,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '($count)',
                                                style: const TextStyle(
                                                  color: Colors.white38,
                                                  fontSize: 10.5,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                      onChanged: (val) {
                                        if (val != null) {
                                          setState(
                                            () => _selectedCourseFilter = val,
                                          );
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Enrolled Students',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${filtered.length} found',
                                style: const TextStyle(
                                  color: Colors.white38,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                        ] else if (_activeViewTab == 'courses') ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Active Courses',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '${courseGroups.length} courses total',
                                style: const TextStyle(
                                  color: Colors.white38,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                        ],
                      ]),
                    ),
                  ),
                  if (_activeViewTab == 'students')
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      sliver: filtered.isEmpty
                          ? const SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.all(32),
                                child: Center(
                                  child: Text(
                                    'No students match the criteria.',
                                    style: TextStyle(
                                      color: Colors.white38,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              ),
                            )
                          : SliverList.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (ctx, idx) {
                                final student = filtered[idx];
                                final dueAmount =
                                    (student.totalFee - student.paidFee).clamp(
                                      0.0,
                                      student.totalFee,
                                    );
                                final isDue = dueAmount > 0;

                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF131B2E),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDue
                                          ? const Color(0xFFEF4444)
                                                .withValues(alpha: 0.35)
                                          : const Color(0xFF1F293D),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 17,
                                        backgroundColor: const Color(0xFF2563EB)
                                            .withValues(alpha: 0.2),
                                        child: Text(
                                          student.name.isNotEmpty
                                              ? student.name[0].toUpperCase()
                                              : '?',
                                          style: const TextStyle(
                                            color: Color(0xFF38BDF8),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          onTap: () {
                                            showDialog(
                                              context: context,
                                              builder: (_) =>
                                                  StudentProfileDialog(
                                                    student: student,
                                                  ),
                                            );
                                          },
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      student.name,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 14.5,
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    student.id,
                                                    style: const TextStyle(
                                                      color: Colors.white38,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Row(
                                                children: [
                                                  Flexible(
                                                    child: Text(
                                                      student.course,
                                                      style: const TextStyle(
                                                        color: Color(
                                                          0xFF38BDF8,
                                                        ),
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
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
                                                    student.phone,
                                                    style: const TextStyle(
                                                      color: Colors.white38,
                                                      fontSize: 11,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDue
                                              ? const Color(0xFFEF4444)
                                                    .withValues(alpha: 0.15)
                                              : const Color(0xFF22C55E)
                                                    .withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                        ),
                                        child: Text(
                                          isDue
                                              ? 'Due: ₹${dueAmount.toInt()}'
                                              : 'Paid',
                                          style: TextStyle(
                                            color: isDue
                                                ? const Color(0xFFF87171)
                                                : const Color(0xFF4ADE80),
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          color: Color(0xFF38BDF8),
                                          size: 16,
                                        ),
                                        tooltip: 'Edit Student',
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.all(4),
                                        constraints: const BoxConstraints(),
                                        onPressed: () =>
                                            _showEditStudentDialog(student),
                                      ),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: Colors.white38,
                                          size: 16,
                                        ),
                                        tooltip: 'Remove',
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.all(4),
                                        constraints: const BoxConstraints(),
                                        onPressed: () =>
                                            _confirmDeleteStudent(student),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    )
                  else if (_activeViewTab == 'courses')
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      sliver: SliverList.separated(
                        itemCount: courseGroups.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (ctx, idx) {
                          final courseName = courseGroups.keys.elementAt(idx);
                          final studentsInCourse = courseGroups[courseName]!;
                          final fee = (_courseRates[courseName] ?? 1000.0)
                              .toInt();

                          return Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF131B2E),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFF1F293D),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Material(
                              color: Colors.transparent,
                              child: Theme(
                                data: Theme.of(context)
                                    .copyWith(dividerColor: Colors.transparent),
                                child: ExpansionTile(
                                  initiallyExpanded: false,
                                  leading: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFA855F7)
                                          .withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.school_rounded,
                                      color: Color(0xFFA855F7),
                                      size: 16,
                                    ),
                                  ),
                                  title: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        courseName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                      Text(
                                        '₹$fee',
                                        style: const TextStyle(
                                          color: Color(0xFF38BDF8),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                  trailing: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFA855F7)
                                          .withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '${studentsInCourse.length} enrolled',
                                      style: const TextStyle(
                                        color: Color(0xFFD8B4FE),
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  children: [
                                    const Divider(
                                      color: Color(0xFF1F293D),
                                      height: 1,
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(8.0),
                                      child: studentsInCourse.isEmpty
                                          ? const Padding(
                                              padding: EdgeInsets.all(8.0),
                                              child: Text(
                                                'No students currently enrolled.',
                                                style: TextStyle(
                                                  color: Colors.white38,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            )
                                          : Column(
                                              children: studentsInCourse.map((
                                                s,
                                              ) {
                                                return Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        vertical: 4,
                                                        horizontal: 6,
                                                      ),
                                                  child: Row(
                                                    children: [
                                                      const Icon(
                                                        Icons
                                                            .person_outline_rounded,
                                                        size: 14,
                                                        color: Color(
                                                          0xFF38BDF8,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                        child: Text(
                                                          '${s.name} (${s.id})',
                                                          style:
                                                              const TextStyle(
                                                                color: Colors
                                                                    .white,
                                                                fontSize: 13,
                                                              ),
                                                        ),
                                                      ),
                                                      Text(
                                                        s.phone,
                                                        style: const TextStyle(
                                                          color: Colors.white38,
                                                          fontSize: 11.5,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              }).toList(),
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 80)),
                ],
              ),
            ),
    );
  }
}

class _SmallMetricCard extends StatelessWidget {
  final String label;
  final String val;
  final IconData icon;
  final Color color;
  final bool isSelected;

  const _SmallMetricCard({
    required this.label,
    required this.val,
    required this.icon,
    required this.color,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isSelected
            ? color.withValues(alpha: 0.15)
            : const Color(0xFF131B2E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? color : const Color(0xFF1F293D),
          width: isSelected ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 16),
              if (isSelected)
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            val,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white70 : Colors.white38,
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

