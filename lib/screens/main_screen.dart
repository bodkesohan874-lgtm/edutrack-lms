import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'admin_dashboard_screen.dart';
import 'attendance_screen.dart';
import 'courses_screen.dart';
import 'fees_screen.dart';
import 'notices_screen.dart';
import 'leave_requests_screen.dart';
import 'student_portal_screen.dart';

class MainScreen extends StatefulWidget {
  final VoidCallback onLogout;
  final String? currentRole;
  final String? userEmail;
  final String? userPassword;

  const MainScreen({
    super.key,
    required this.onLogout,
    this.currentRole,
    this.userEmail,
    this.userPassword,
  });

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  final _supabase = Supabase.instance.client;

  List<Widget> get _screens => [
    AdminDashboardScreen(onSignOut: _handleSignOut),
    const FeesScreen(),
    const CoursesScreen(),
    const AttendanceScreen(),
    const NoticesScreen(),
    const LeaveRequestsScreen(),
  ];

  void _handleSignOut() {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: const Color(0xFF131B2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Color(0xFFEF4444), size: 20),
            SizedBox(width: 8),
            Text(
              'Sign Out',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: const Text(
          'Are you sure you want to end your active session?',
          style: TextStyle(color: Colors.white70, fontSize: 13.5),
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
                await _supabase.auth.signOut();
              } catch (_) {}
              widget.onLogout();
            },
            child: const Text(
              'Sign Out',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isStudent = (widget.currentRole?.toLowerCase() == 'student');

    if (isStudent) {
      return StudentPortalScreen(
        onSignOut: _handleSignOut,
        userPhone: widget.userEmail ?? '',
        userPassword: widget.userPassword ?? '',
      );
    }

    final userEmail =
        widget.userEmail ??
        _supabase.auth.currentUser?.email ??
        'admin@EduTrack LMS.edu';

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E1A),
      drawer: Drawer(
        width: MediaQuery.of(context).size.width * 0.78,
        backgroundColor: const Color(0xFF0F172A),
        child: ClipRect(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.only(
                  top: MediaQuery.of(context).padding.top + 18,
                  left: 18,
                  right: 18,
                  bottom: 18,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xFF131B2E),
                  border: Border(
                    bottom: BorderSide(color: Color(0xFF1F293D), width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      height: 42,
                      width: 42,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2563EB), Color(0xFF38BDF8)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      padding: const EdgeInsets.all(2),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'assets/images/EduTrack LMS_logo.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.terminal_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'EduTrack LMS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Color(0xFF22C55E),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  userEmail,
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (widget.currentRole != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2563EB)
                                        .withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: const Color(0xFF38BDF8)
                                          .withValues(alpha: 0.4),
                                    ),
                                  ),
                                  child: Text(
                                    widget.currentRole!.toUpperCase(),
                                    style: const TextStyle(
                                      color: Color(0xFF38BDF8),
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  children: [
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        'CORE MODULES',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    _buildDrawerTile(
                      index: 0,
                      icon: Icons.dashboard_rounded,
                      title: 'Admin Dashboard',
                      subtitle: 'Roster, metrics & courses',
                    ),
                    const SizedBox(height: 4),
                    _buildDrawerTile(
                      index: 1,
                      icon: Icons.payments_rounded,
                      title: 'Fees & Accounts',
                      subtitle: 'Collection & course recovery',
                    ),
                    const SizedBox(height: 4),
                    _buildDrawerTile(
                      index: 2,
                      icon: Icons.school_rounded,
                      title: 'Courses & Catalog',
                      subtitle: 'Manage tracks & standard rates',
                    ),
                    _buildDrawerTile(
                      index: 3,
                      icon: Icons.fact_check_rounded,
                      title: 'Daily Attendance',
                      subtitle: 'Track presence by course & date',
                    ),
                    _buildDrawerTile(
                      index: 4,
                      icon: Icons.campaign_rounded,
                      title: 'Notice Board',
                      subtitle: 'Send announcements to students',
                    ),
                    _buildDrawerTile(
                      index: 5,
                      icon: Icons.event_busy_rounded,
                      title: 'Leave Requests',
                      subtitle: 'Approve or reject student leaves',
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      child: Divider(color: Color(0xFF1F293D), height: 1),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Text(
                        'PREFERENCES & SYSTEM',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      leading: const Icon(
                        Icons.cloud_done_rounded,
                        color: Color(0xFF22C55E),
                        size: 19,
                      ),
                      title: const Text(
                        'Cloud Sync Status',
                        style: TextStyle(color: Colors.white, fontSize: 13.5),
                      ),
                      subtitle: const Text(
                        'Connected to Supabase',
                        style: TextStyle(color: Colors.white38, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFF131B2E),
                  border: Border(
                    top: BorderSide(color: Color(0xFF1F293D), width: 1),
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    Navigator.pop(context);
                    _handleSignOut();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.logout_rounded,
                          color: Color(0xFFF87171),
                          size: 16,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Sign Out Console',
                          style: TextStyle(
                            color: Color(0xFFF87171),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      body: IndexedStack(
        index: _selectedIndex.clamp(0, _screens.length - 1),
        children: _screens,
      ),
    );
  }

  Widget _buildDrawerTile({
    required int index,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _selectedIndex == index;

    return Material(
      color: Colors.transparent,
      child: ListTile(
        dense: true,
        selected: isSelected,
        selectedTileColor: const Color(0xFF2563EB).withValues(alpha: 0.15),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isSelected
                ? const Color(0xFF38BDF8).withValues(alpha: 0.4)
                : Colors.transparent,
          ),
        ),
        leading: Icon(
          icon,
          color: isSelected ? const Color(0xFF38BDF8) : Colors.white60,
          size: 20,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white70,
            fontSize: 13.5,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            color: isSelected
                ? const Color(0xFF38BDF8).withValues(alpha: 0.8)
                : Colors.white38,
            fontSize: 11,
          ),
        ),
        trailing: isSelected
            ? Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF38BDF8),
                ),
              )
            : null,
        onTap: () {
          setState(() => _selectedIndex = index);
          Navigator.pop(context);
        },
      ),
    );
  }
}


