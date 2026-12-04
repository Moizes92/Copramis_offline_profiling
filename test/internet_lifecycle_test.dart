import 'dart:async';

import 'package:copramis_tool/app/core/providers/app_lifecycle_provider.dart';
import 'package:copramis_tool/app/core/providers/internet_connection_checker_provider.dart';
import 'package:copramis_tool/app/core/providers/internet_status_stream_provider.dart';
import 'package:copramis_tool/app/core/services/internet_connection/internet_connection_checker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'backgrounding cancels connectivity checks even with unchanged status',
    () async {
      final checker = _Checker();
      final container = ProviderContainer(
        overrides: [
          internetConnectionCheckerProvider.overrideWithValue(checker),
        ],
      );
      final subscription = container.listen(
        internetStatusStreamProvider,
        (_, _) {},
      );
      try {
        await container.pump();
        checker.events.add(InternetStatus.connected);
        await container.pump();
        expect(
          container.read(internetStatusStreamProvider).value,
          InternetStatus.connected,
        );
        container
            .read(appLifecycleProvider.notifier)
            .setLifecycleState(AppLifecycleState.paused);
        await container.pump();
        await Future<void>.delayed(Duration.zero);
        await container.pump();
        expect(checker.events.hasListener, isFalse);
        expect(
          container.read(internetStatusStreamProvider).value,
          InternetStatus.pausedAfterConnected,
        );
        container
            .read(appLifecycleProvider.notifier)
            .setLifecycleState(AppLifecycleState.resumed);
        await container.pump();
        expect(checker.events.hasListener, isTrue);
      } finally {
        subscription.close();
        container.dispose();
        await checker.events.close();
        checker.dispose();
      }
    },
  );
}

class _Checker extends InternetConnectionChecker {
  _Checker()
    : super.createInstance(
        checkInterval: const Duration(days: 1),
        options: const [],
      );
  final events = StreamController<InternetStatus>.broadcast();
  @override
  Stream<InternetStatus> get onStatusChange => events.stream;
}
