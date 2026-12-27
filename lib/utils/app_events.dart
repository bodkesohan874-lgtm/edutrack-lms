import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

/// Global notifier triggered whenever student records change (add, edit, delete)
final ValueNotifier<int> rosterSyncNotifier = ValueNotifier<int>(0);

void triggerRosterSync() {
  rosterSyncNotifier.value++;
}


// === DEMO MODE PROTECTION ===
bool isDemoMode = false;

bool guardDemoAction(BuildContext context) {
  if (isDemoMode || kIsWeb) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFFF59E0B),
        content: Text(
          'Demo Mode: Changes are disabled to protect live data.',
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
    );
    return false;
  }
  return true;
}

