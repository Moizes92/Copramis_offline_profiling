import 'package:flutter/foundation.dart';

/// Notifies dashboard widgets after a local certification draft changes state.
final certificationDraftStatusChanged = ValueNotifier<int>(0);
final certificationPushRequested = ValueNotifier<int>(0);

void notifyCertificationDraftStatusChanged() {
  certificationDraftStatusChanged.value++;
}
