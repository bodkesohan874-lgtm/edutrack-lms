import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/student.dart';
import '../utils/app_events.dart';
import '../widgets/student_profile_dialog.dart';

class FeesScreen extends StatefulWidget {
  final VoidCallback? onSignOut;

  const FeesScreen({super.key, this.onSignOut});

  @override
  State<FeesScreen> createState() => _FeesScreenState();
}

class _FeesScreenState extends State<FeesScreen> {
  final _supabase = Supabase.instance.client;
  List<Student> _allStudents = [];
  List<String> _dynamicCourses = [];
  bool _isLoading = true;

  String _searchQuery = '';
  String _selectedStatusFilter = 'All'; // 'All', 'Pending', 'Paid'
  String _selectedCourseFilter = 'All'; // 'All', or specific dynamic course
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadScreenData();
    rosterSyncNotifier.addListener(_onRosterChanged);
  }

  @override
  void dispose() {
    rosterSyncNotifier.removeListener(_onRosterChanged);
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _onRosterChanged() {
    if (mounted) {
      _fetchStudents();
    }
  }

  Future<void> _loadScreenData() async {
    setState(() => _isLoading = true);
    await Future.wait([_fetchCourses(), _fetchStudents()]);
    if (mounted) {
      setState(() => _isLoading = false);
    }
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
      debugPrint('Failed to load dynamic courses in FeesScreen: $e');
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFDC2626),
            content: Text('Failed to load accounts: $e'),
          ),
        );
      }
    }
  }

  List<String> get _courseCatalog {
    final sortedCourses = List<String>.from(_dynamicCourses);
    sortedCourses.sort((a, b) {
      final countA = _allStudents.where((s) {
        final courses = s.course.split(',').map((c) => c.trim().toLowerCase());
        return courses.contains(a.toLowerCase());
      }).length;

      final countB = _allStudents.where((s) {
        final courses = s.course.split(',').map((c) => c.trim().toLowerCase());
        return courses.contains(b.toLowerCase());
      }).length;

      return countB.compareTo(countA);
    });

    return ['All', ...sortedCourses];
  }

  void _showCollectFeeDialog(Student student) {
    if (!guardDemoAction(context)) return;
    final amountCtrl = TextEditingController();
    final remainingDue = (student.totalFee - student.paidFee).clamp(
      0.0,
      student.totalFee,
    );
    String selectedMode = 'UPI';

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF131B2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.account_balance_wallet_rounded,
                color: Color(0xFF22C55E),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Collect Fee: ${student.name}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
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
                    const Text(
                      'Outstanding Due:',
                      style: TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                    Text(
                      '₹${remainingDue.toInt()}',
                      style: const TextStyle(
                        color: Color(0xFFF87171),
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  isDense: true,
                  labelText: 'Amount Received (₹)',
                  hintText: remainingDue.toInt().toString(),
                  hintStyle: const TextStyle(
                    color: Colors.white24,
                    fontSize: 13,
                  ),
                  labelStyle: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  filled: true,
                  fillColor: const Color(0xFF0A0E1A),
                  prefixIcon: const Icon(
                    Icons.currency_rupee_rounded,
                    color: Color(0xFF22C55E),
                    size: 16,
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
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
              ),
              const SizedBox(height: 12),
              const Text(
                'Payment Mode',
                style: TextStyle(color: Colors.white54, fontSize: 11.5),
              ),
              const SizedBox(height: 6),
              Row(
                children: ['UPI', 'Cash', 'Bank'].map((mode) {
                  final isSelected = selectedMode == mode;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(mode),
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : Colors.white60,
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                      selected: isSelected,
                      selectedColor: const Color(0xFF2563EB),
                      backgroundColor: const Color(0xFF0A0E1A),
                      side: BorderSide(
                        color: isSelected
                            ? const Color(0xFF38BDF8)
                            : const Color(0xFF1F293D),
                      ),
                      onSelected: (_) =>
                          setDialogState(() => selectedMode = mode),
                    ),
                  );
                }).toList(),
              ),
            ],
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
                backgroundColor: const Color(0xFF22C55E),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () async {
                final paidAmount =
                    double.tryParse(amountCtrl.text.trim()) ?? 0.0;
                if (paidAmount <= 0) return;

                final updatedPaid = (student.paidFee + paidAmount).clamp(
                  0.0,
                  student.totalFee,
                );
                final receiptNo =
                    'REC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
                Navigator.pop(dialogCtx);

                try {
                  final response = await _supabase
                      .from('students')
                      .update({'paid_fee': updatedPaid})
                      .eq('id', student.id.trim())
                      .select();

                  // Log installment in fee_transactions
                  await _supabase.from('fee_transactions').insert({
                    'student_id': student.id.trim(),
                    'amount': paidAmount,
                    'payment_mode': selectedMode,
                    'receipt_no': receiptNo,
                  });

                  if (response.isNotEmpty) {
                    setState(() {
                      final index = _allStudents.indexWhere(
                        (s) => s.id == student.id,
                      );
                      if (index != -1) {
                        _allStudents[index] = Student(
                          id: student.id,
                          name: student.name,
                          course: student.course,
                          phone: student.phone,
                          totalFee: student.totalFee,
                          paidFee: updatedPaid,
                          parentPhone: student.parentPhone,
                        );
                      }
                    });

                    triggerRosterSync();

                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFF22C55E),
                          content: Text(
                            '₹${paidAmount.toInt()} ($selectedMode) logged • Receipt #$receiptNo',
                          ),
                        ),
                      );
                    }
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: const Color(0xFFDC2626),
                        content: Text('Error updating fee: $e'),
                      ),
                    );
                  }
                }
              },
              child: const Text(
                'Confirm Receipt',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Student> get _courseFilteredStudents {
    if (_selectedCourseFilter == 'All') return _allStudents;
    return _allStudents.where((s) {
      final courses = s.course.split(',').map((c) => c.trim().toLowerCase());
      return courses.contains(_selectedCourseFilter.toLowerCase());
    }).toList();
  }

  List<Student> get _filteredStudents {
    return _courseFilteredStudents.where((s) {
      final matchesSearch =
          s.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.id.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.course.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          s.phone.contains(_searchQuery);

      final isPending = (s.totalFee - s.paidFee) > 0;
      if (_selectedStatusFilter == 'Pending') return matchesSearch && isPending;
      if (_selectedStatusFilter == 'Paid') return matchesSearch && !isPending;
      return matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final activeStudents = _courseFilteredStudents;
    final totalCollected = activeStudents.fold(
      0.0,
      (sum, s) => sum + s.paidFee,
    );
    final totalPending = activeStudents.fold(
      0.0,
      (sum, s) => sum + (s.totalFee - s.paidFee),
    );
    final overallFee = totalCollected + totalPending;
    final collectionRatio = overallFee > 0
        ? (totalCollected / overallFee)
        : 0.0;
    final filtered = _filteredStudents;
    final catalog = _courseCatalog;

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
          'Fees & Accounts',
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
            tooltip: 'Sync Accounts',
            onPressed: _loadScreenData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : RefreshIndicator(
              onRefresh: _loadScreenData,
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
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: catalog.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (ctx, idx) {
                              final courseName = catalog[idx];
                              final isSelected =
                                  _selectedCourseFilter == courseName;
                              final count = courseName == 'All'
                                  ? _allStudents.length
                                  : _allStudents.where((s) {
                                      final list = s.course
                                          .split(',')
                                          .map((c) => c.trim().toLowerCase());
                                      return list.contains(
                                        courseName.toLowerCase(),
                                      );
                                    }).length;

                              return ChoiceChip(
                                label: Text(
                                  courseName == 'All'
                                      ? 'All Courses ($count)'
                                      : '$courseName ($count)',
                                ),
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
                                onSelected: (_) {
                                  setState(
                                    () => _selectedCourseFilter = courseName,
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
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
                                  Text(
                                    _selectedCourseFilter == 'All'
                                        ? 'TOTAL RECOVERY (ALL COURSES)'
                                        : '${_selectedCourseFilter.toUpperCase()} COLLECTION RECOVERY',
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 11.5,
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
                        Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFF131B2E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF1F293D)),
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
                                  'Search by student, ID, course, or phone...',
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
                                        setState(() => _searchQuery = '');
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _buildStatusFilterChip(
                              'All',
                              activeStudents.length,
                            ),
                            const SizedBox(width: 8),
                            _buildStatusFilterChip(
                              'Pending',
                              activeStudents
                                  .where((s) => (s.totalFee - s.paidFee) > 0)
                                  .length,
                            ),
                            const SizedBox(width: 8),
                            _buildStatusFilterChip(
                              'Paid',
                              activeStudents
                                  .where((s) => (s.totalFee - s.paidFee) <= 0)
                                  .length,
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _selectedCourseFilter == 'All'
                                  ? 'All Enrolled Students'
                                  : '$_selectedCourseFilter Enrolled Students',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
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
                        const SizedBox(height: 8),
                      ]),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    sliver: filtered.isEmpty
                        ? const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.all(32),
                              child: Center(
                                child: Text(
                                  'No accounts match the criteria.',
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
                                        borderRadius: BorderRadius.circular(8),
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
                                                      color: Color(0xFF38BDF8),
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
                                                  'Paid: ₹${student.paidFee.toInt()} / ₹${student.totalFee.toInt()}',
                                                  style: const TextStyle(
                                                    color: Colors.white54,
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
                                    if (isDue)
                                      ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFF22C55E,
                                          ),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6,
                                          ),
                                          visualDensity: VisualDensity.compact,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          elevation: 0,
                                        ),
                                        onPressed: () =>
                                            _showCollectFeeDialog(student),
                                        icon: const Icon(
                                          Icons.currency_rupee_rounded,
                                          size: 12,
                                        ),
                                        label: Text(
                                          'Collect ₹${dueAmount.toInt()}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF22C55E)
                                              .withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons
                                                  .check_circle_outline_rounded,
                                              color: Color(0xFF4ADE80),
                                              size: 13,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Cleared',
                                              style: TextStyle(
                                                color: Color(0xFF4ADE80),
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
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
            ),
    );
  }

  Widget _buildStatusFilterChip(String label, int count) {
    final isSelected = _selectedStatusFilter == label;
    return ChoiceChip(
      label: Text('$label ($count)'),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.white60,
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      selected: isSelected,
      selectedColor: const Color(0xFF2563EB),
      backgroundColor: const Color(0xFF131B2E),
      side: BorderSide(
        color: isSelected ? const Color(0xFF2563EB) : const Color(0xFF1F293D),
      ),
      onSelected: (_) => setState(() => _selectedStatusFilter = label),
    );
  }
}

