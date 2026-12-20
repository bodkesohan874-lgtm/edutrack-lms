import 'package:flutter/foundation.dart';

/// Global notifier triggered whenever student records change (add, edit, delete)
final ValueNotifier<int> rosterSyncNotifier = ValueNotifier<int>(0);

void triggerRosterSync() {
  rosterSyncNotifier.value++;
}
