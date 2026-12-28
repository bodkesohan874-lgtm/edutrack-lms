import '../utils/app_events.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/student.dart';

typedef PortalRecord = Map<String, dynamic>;

class StudentPortalScreen extends StatefulWidget {
  final VoidCallback onSignOut;
  final String userPhone;
  final String userPassword;

  const StudentPortalScreen({
    super.key,
    required this.onSignOut,
    required this.userPhone,
    required this.userPassword,
  });

  @override
  State<StudentPortalScreen> createState() => _StudentPortalScreenState();
}

class _StudentPortalScreenState extends State<StudentPortalScreen> {
  final _supabase = Supabase.instance.client;
  Student? _currentStudent;
  List<PortalRecord> _attendanceHistory = [];
  List<PortalRecord> _feeHistory = [];
  List<PortalRecord> _notices = [];
  List _leaveHistory = [];
  bool _isLoading = true;
  String _errorMessage = '';
  String _selectedCourseFilter = 'All';
  int _activeTab = 0; // 0 = Attendance Log, 1 = Payment History

  @override
  void initState() {
    super.initState();
    _loadPortalData();
  }

  Future<void> _loadPortalData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    final rawInput = widget.userPhone.trim();
    final digitsOnly = rawInput.replaceAll(RegExp(r'\D'), '');
    final last10 = digitsOnly.length >= 10
        ? digitsOnly.substring(digitsOnly.length - 10)
        : digitsOnly;

    try {
      var res = await _supabase
          .from('students')
          .select()
          .eq('phone', rawInput)
          .maybeSingle();

      if (res == null && last10.isNotEmpty) {
        res = await _supabase
            .from('students')
            .select()
            .ilike('phone', '%$last10')
            .maybeSingle();
      }

      if (res == null) {
        if (mounted) {
          setState(() {
            _errorMessage = 'Unable to load student profile.';
            _isLoading = false;
          });
        }
        return;
      }

      final student = Student.fromMap(res);

      final attendanceRes = await _supabase
          .from('attendance')
          .select('date, course, status')
          .eq('student_id', student.id.trim())
          .order('date', ascending: false);

      List<PortalRecord> txList = [];
      try {
        final feeRes = await _supabase
            .from('fee_transactions')
            .select('amount, payment_mode, receipt_no, paid_on')
            .eq('student_id', student.id.trim())
            .order('paid_on', ascending: false);
        txList = List<PortalRecord>.from(feeRes);
      } catch (_) {}

      List<PortalRecord> noticeList = [];
      try {
        final noticeRes = await _supabase
            .from('notices')
            .select('title, message, course, created_at')
            .order('created_at', ascending: false);

        final myCourses = student.course
            .split(',')
            .map((c) => c.trim().toLowerCase())
            .toSet();

        noticeList = List<PortalRecord>.from(noticeRes).where((n) {
          final target = (n['course'] ?? 'All').toString().trim().toLowerCase();
          return target == 'all' || myCourses.contains(target);
        }).toList();
      } catch (_) {}

      List leaveList = [];
      try {
        final leaveRes = await _supabase
            .from('leave_requests')
            .select('id, course, leave_date, reason, status')
            .eq('student_id', student.id.trim())
            .order('created_at', ascending: false);
        leaveList = List.from(leaveRes);
      } catch (_) {}

      if (mounted) {
        setState(() {
          _currentStudent = student;
          _notices = noticeList;
          _attendanceHistory = List<PortalRecord>.from(attendanceRes);
          _leaveHistory = leaveList;
          
          _feeHistory = txList;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load portal data: $e';
          _isLoading = false;
        });
      }
    }
  }

  void _showApplyLeaveDialog() {
    if (!guardDemoAction(context)) return;
    if (_currentStudent == null) return;

    final student = _currentStudent!;
    final courses = student.course
        .split(',')
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();
    String selectedCourse = courses.isNotEmpty ? courses.first : 'General';
    final now = DateTime.now().add(const Duration(days: 1));
    final dateCtrl = TextEditingController(
      text: '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
    );
    final reasonCtrl = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF131B2E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.event_busy_rounded, color: Color(0xFF38BDF8), size: 20),
              SizedBox(width: 8),
              Text(
                'Apply for Leave',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: dateCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: InputDecoration(
                  isDense: true,
                  labelText: 'Leave Date (YYYY-MM-DD)',
                  labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  filled: true,
                  fillColor: const Color(0xFF0A0E1A),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFF1F293D)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonCtrl,
                maxLines: 2,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: InputDecoration(
                  isDense: true,
                  labelText: 'Reason',
                  hintText: 'e.g. Family function / Medical',
                  hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
                  labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  filled: true,
                  fillColor: const Color(0xFF0A0E1A),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFF1F293D)),
                  ),
                ),
              ),
              if (courses.length > 1) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  children: courses.map((crs) {
                    final sel = selectedCourse == crs;
                    return ChoiceChip(
                      label: Text(crs),
                      selected: sel,
                      selectedColor: const Color(0xFF2563EB),
                      backgroundColor: const Color(0xFF0A0E1A),
                      labelStyle: TextStyle(color: sel ? Colors.white : Colors.white60, fontSize: 11.5),
                      onSelected: (_) => setDialogState(() => selectedCourse = crs),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      final d = dateCtrl.text.trim();
                      final r = reasonCtrl.text.trim();
                      if (d.isEmpty || r.isEmpty) return;
                      setDialogState(() => isSaving = true);
                      try {
                        await _supabase.from('leave_requests').insert({
                          'student_id': student.id.trim(),
                          'student_name': student.name.trim(),
                          'course': selectedCourse,
                          'leave_date': d,
                          'reason': r,
                          'status': 'Pending',
                        });
                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        _loadPortalData();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: Color(0xFF22C55E),
                              content: Text('Leave request submitted!'),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        if (dialogCtx.mounted) {
                          ScaffoldMessenger.of(dialogCtx).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFFDC2626),
                              content: Text('Failed: $e'),
                            ),
                          );
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Text('Submit', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    if (!guardDemoAction(context)) return;
    if (_currentStudent == null) return;

    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    bool obscureNew = true;
    bool obscureConfirm = true;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF131B2E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.lock_reset_rounded,
                color: Color(0xFF38BDF8),
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Update Password / PIN',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: newPassCtrl,
                obscureText: obscureNew,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: InputDecoration(
                  isDense: true,
                  labelText: 'New Password / PIN',
                  labelStyle: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  filled: true,
                  fillColor: const Color(0xFF0A0E1A),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscureNew ? Icons.visibility_off : Icons.visibility,
                      color: Colors.white38,
                      size: 16,
                    ),
                    onPressed: () =>
                        setDialogState(() => obscureNew = !obscureNew),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFF1F293D)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmPassCtrl,
                obscureText: obscureConfirm,
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: InputDecoration(
                  isDense: true,
                  labelText: 'Confirm Password / PIN',
                  labelStyle: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  filled: true,
                  fillColor: const Color(0xFF0A0E1A),
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscureConfirm ? Icons.visibility_off : Icons.visibility,
                      color: Colors.white38,
                      size: 16,
                    ),
                    onPressed: () =>
                        setDialogState(() => obscureConfirm = !obscureConfirm),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: Color(0xFF1F293D)),
                  ),
                ),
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
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: isSaving
                  ? null
                  : () async {
                      final newPass = newPassCtrl.text.trim();
                      final confirmPass = confirmPassCtrl.text.trim();

                      if (newPass.length < 4) {
                        ScaffoldMessenger.of(dialogCtx).showSnackBar(
                          const SnackBar(
                            backgroundColor: Color(0xFFDC2626),
                            content: Text(
                              'Password/PIN must be at least 4 characters.',
                            ),
                          ),
                        );
                        return;
                      }

                      if (newPass != confirmPass) {
                        ScaffoldMessenger.of(dialogCtx).showSnackBar(
                          const SnackBar(
                            backgroundColor: Color(0xFFDC2626),
                            content: Text('Passwords do not match.'),
                          ),
                        );
                        return;
                      }

                      setDialogState(() => isSaving = true);
                      try {
                        await _supabase
                            .from('students')
                            .update({'password': newPass})
                            .eq('id', _currentStudent!.id.trim());

                        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: Color(0xFF22C55E),
                              content: Text(
                                'Password updated! Use it on your next login.',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        if (dialogCtx.mounted) {
                          ScaffoldMessenger.of(dialogCtx).showSnackBar(
                            SnackBar(
                              backgroundColor: const Color(0xFFDC2626),
                              content: Text('Failed to update password: $e'),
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
                  : const Text(
                      'Save PIN',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<PortalRecord> get _filteredHistory {
    if (_selectedCourseFilter == 'All') return _attendanceHistory;
    return _attendanceHistory
        .where(
          (r) =>
              (r['course'] ?? '').toString().trim().toLowerCase() ==
              _selectedCourseFilter.toLowerCase(),
        )
        .toList();
  }

  String _formatTimestamp(String raw) {
    if (raw.isEmpty) return '';
    return raw.split('T').first;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF131B2E),
        elevation: 0,
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: Image.asset(
                'assets/images/codecravers_logo.png',
                height: 22,
                width: 22,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.terminal_rounded,
                  color: Color(0xFF38BDF8),
                  size: 18,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Student ERP Portal',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.event_busy_rounded,
              color: Color(0xFF38BDF8),
              size: 19,
            ),
            tooltip: 'Apply for Leave',
            onPressed: _showApplyLeaveDialog,
          ),
          IconButton(
            icon: const Icon(
              Icons.key_rounded,
              color: Color(0xFF38BDF8),
              size: 19,
            ),
            tooltip: 'Change Password / PIN',
            onPressed: _showChangePasswordDialog,
          ),
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: Colors.white70,
              size: 19,
            ),
            tooltip: 'Sync Data',
            onPressed: _loadPortalData,
          ),
          IconButton(
            icon: const Icon(
              Icons.logout_rounded,
              color: Color(0xFFF87171),
              size: 19,
            ),
            tooltip: 'Sign Out',
            onPressed: widget.onSignOut,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF2563EB)),
            )
          : _errorMessage.isNotEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.person_off_rounded,
                      color: Color(0xFFF87171),
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _errorMessage,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: widget.onSignOut,
                      child: const Text('Back to Login'),
                    ),
                  ],
                ),
              ),
            )
          : _buildDashboardBody(),
    );
  }

  Widget _buildDashboardBody() {
    final student = _currentStudent!;
    final dueAmount = (student.totalFee - student.paidFee).clamp(
      0.0,
      student.totalFee,
    );
    final feeRatio = student.totalFee > 0
        ? (student.paidFee / student.totalFee).clamp(0.0, 1.0)
        : 1.0;

    final enrolledCourses = student.course
        .split(',')
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();

    final logs = _filteredHistory;
    final presentCount = logs
        .where((r) => (r['status'] ?? '').toString().toLowerCase() == 'present')
        .length;
    final lateCount = logs
        .where((r) => (r['status'] ?? '').toString().toLowerCase() == 'late')
        .length;
    final totalSessions = logs.length;
    final attendancePct = totalSessions > 0
        ? (((presentCount + (lateCount * 0.5)) / totalSessions) * 100).clamp(
            0.0,
            100.0,
          )
        : 0.0;

    final Color attColor = attendancePct >= 75.0
        ? const Color(0xFF22C55E)
        : (attendancePct >= 60.0
              ? const Color(0xFFF59E0B)
              : const Color(0xFFEF4444));

    return RefreshIndicator(
      onRefresh: _loadPortalData,
      color: const Color(0xFF2563EB),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16.0),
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
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: const Color(0xFF2563EB)
                            .withValues(alpha: 0.25),
                        child: Text(
                          student.name.isNotEmpty
                              ? student.name[0].toUpperCase()
                              : 'S',
                          style: const TextStyle(
                            color: Color(0xFF38BDF8),
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              student.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${student.id} • ${student.phone}',
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: enrolledCourses.map((course) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2563EB)
                                        .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: const Color(0xFF38BDF8)
                                          .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Text(
                                    course,
                                    style: const TextStyle(
                                      color: Color(0xFF38BDF8),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131B2E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF1F293D)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.account_balance_wallet_rounded,
                                color: Color(0xFF38BDF8),
                                size: 17,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'FEE LEDGER SUMMARY',
                                style: TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: dueAmount > 0
                                  ? const Color(0xFFEF4444)
                                        .withValues(alpha: 0.15)
                                  : const Color(0xFF22C55E)
                                        .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              dueAmount > 0 ? 'Balance Due' : 'All Cleared',
                              style: TextStyle(
                                color: dueAmount > 0
                                    ? const Color(0xFFF87171)
                                    : const Color(0xFF4ADE80),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: feeRatio,
                          backgroundColor: Colors.white12,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF22C55E),
                          ),
                          minHeight: 6,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _FeeMetric(
                            label: 'Total Fee',
                            value: '₹${student.totalFee.toInt()}',
                            color: Colors.white,
                          ),
                          _FeeMetric(
                            label: 'Paid',
                            value: '₹${student.paidFee.toInt()}',
                            color: const Color(0xFF4ADE80),
                          ),
                          _FeeMetric(
                            label: 'Remaining',
                            value: '₹${dueAmount.toInt()}',
                            color: dueAmount > 0
                                ? const Color(0xFFF87171)
                                : Colors.white38,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131B2E),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF1F293D)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.fact_check_rounded,
                                color: Color(0xFFA855F7),
                                size: 17,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'ATTENDANCE STANDING',
                                style: TextStyle(
                                  color: Colors.white60,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.7,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            totalSessions == 0
                                ? 'No sessions recorded yet'
                                : '$presentCount Present • $lateCount Late • ${totalSessions - presentCount - lateCount} Absent',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: attColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: attColor.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          totalSessions == 0
                              ? '--%'
                              : '${attendancePct.toStringAsFixed(1)}%',
                          style: TextStyle(
                            color: attColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                if (_notices.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131B2E),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.campaign_rounded, color: Color(0xFF38BDF8), size: 17),
                            SizedBox(width: 8),
                            Text(
                              'LATEST NOTICES',
                              style: TextStyle(
                                color: Colors.white60,
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ..._notices.take(3).map((n) => Padding(
                              padding: const EdgeInsets.only(bottom: 8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (n['title'] ?? '').toString(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    (n['message'] ?? '').toString(),
                                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                                  ),
                                ],
                              ),
                            )),
                      ],
                    ),
                  ),
                ],
                // Section Switcher (Attendance Log vs Payment Receipts)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131B2E),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF1F293D)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _activeTab = 0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _activeTab == 0
                                  ? const Color(0xFF2563EB)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Attendance (${logs.length})',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _activeTab == 0
                                    ? Colors.white
                                    : Colors.white54,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _activeTab = 1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _activeTab == 1
                                  ? const Color(0xFF2563EB)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Payments (${_feeHistory.length})',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _activeTab == 1
                                    ? Colors.white
                                    : Colors.white54,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _activeTab = 2),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _activeTab == 2
                                  ? const Color(0xFF2563EB)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Leaves (${_leaveHistory.length})',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: _activeTab == 2
                                    ? Colors.white
                                    : Colors.white54,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                if (_activeTab == 0 && enrolledCourses.length > 1) ...[
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: enrolledCourses.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (ctx, idx) {
                        final label = idx == 0
                            ? 'All'
                            : enrolledCourses[idx - 1];
                        final isSelected = _selectedCourseFilter == label;
                        return ChoiceChip(
                          label: Text(label),
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : Colors.white60,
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
                          onSelected: (_) =>
                              setState(() => _selectedCourseFilter = label),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ]),
            ),
          ),
          if (_activeTab == 0)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              sliver: logs.isEmpty
                  ? const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'No attendance records found.',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    )
                  : SliverList.separated(
                      itemCount: logs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, idx) {
                        final entry = logs[idx];
                        final date = (entry['date'] ?? '').toString();
                        final course = (entry['course'] ?? '').toString();
                        final status = (entry['status'] ?? '')
                            .toString()
                            .toLowerCase();

                        Color badgeColor;
                        String statusText;
                        if (status == 'present') {
                          badgeColor = const Color(0xFF22C55E);
                          statusText = 'Present';
                        } else if (status == 'late') {
                          badgeColor = const Color(0xFFF59E0B);
                          statusText = 'Late';
                        } else {
                          badgeColor = const Color(0xFFEF4444);
                          statusText = 'Absent';
                        }

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF131B2E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF1F293D)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today_rounded,
                                    color: Colors.white38,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    date,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white10,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      course,
                                      style: const TextStyle(
                                        color: Color(0xFF38BDF8),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: badgeColor.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Text(
                                  statusText,
                                  style: TextStyle(
                                    color: badgeColor,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            )
          else if (_activeTab == 2)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              sliver: _leaveHistory.isEmpty
                  ? const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'No leave requests submitted yet.',
                            style: TextStyle(color: Colors.white38, fontSize: 13),
                          ),
                        ),
                      ),
                    )
                  : SliverList.separated(
                      itemCount: _leaveHistory.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, idx) {
                        final lr = _leaveHistory[idx];
                        final lDate = (lr['leave_date'] ?? '').toString();
                        final lCourse = (lr['course'] ?? '').toString();
                        final lReason = (lr['reason'] ?? '').toString();
                        final lStatus = (lr['status'] ?? 'Pending').toString();
                        final Color lColor = lStatus == 'Approved'
                            ? const Color(0xFF22C55E)
                            : (lStatus == 'Rejected'
                                ? const Color(0xFFEF4444)
                                : const Color(0xFFF59E0B));

                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: const Color(0xFF131B2E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF1F293D)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '$lDate • $lCourse',
                                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      lReason,
                                      style: const TextStyle(color: Colors.white60, fontSize: 12),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: lColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: lColor.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  lStatus,
                                  style: TextStyle(color: lColor, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              sliver: _feeHistory.isEmpty
                  ? const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'No installment receipts logged yet.',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    )
                  : SliverList.separated(
                      itemCount: _feeHistory.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, idx) {
                        final tx = _feeHistory[idx];
                        final amount = (tx['amount'] as num?)?.toInt() ?? 0;
                        final mode = (tx['payment_mode'] ?? 'Cash').toString();
                        final receipt = (tx['receipt_no'] ?? '').toString();
                        final paidOn = _formatTimestamp(
                          (tx['paid_on'] ?? '').toString(),
                        );

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF131B2E),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFF1F293D)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        receipt,
                                        style: const TextStyle(
                                          color: Color(0xFF38BDF8),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white10,
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                        child: Text(
                                          mode,
                                          style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Paid on $paidOn',
                                    style: const TextStyle(
                                      color: Colors.white38,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '+ ₹$amount',
                                style: const TextStyle(
                                  color: Color(0xFF4ADE80),
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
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
    );
  }
}

class _FeeMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _FeeMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white54, fontSize: 11.5),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}










