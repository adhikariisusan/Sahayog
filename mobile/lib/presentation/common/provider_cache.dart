import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps an `autoDispose` provider's value for [duration] after its last
/// listener goes away, then lets it dispose.
///
/// `.family` providers keyed by id — one per job, bid or conversation — grow
/// without bound if they never dispose. But plain `autoDispose` is the wrong
/// cure for a scrolling list: the provider dies the moment a row scrolls off
/// and refetches when it scrolls back, turning one request into many. This
/// keeps the value briefly so a scroll reversal is free, while still
/// releasing everything the user has genuinely moved on from.
void cacheFor(Ref ref, [Duration duration = const Duration(minutes: 2)]) {
  final link = ref.keepAlive();
  Timer? timer;

  ref.onCancel(() {
    timer?.cancel();
    timer = Timer(duration, link.close);
  });
  ref.onResume(() => timer?.cancel());
  ref.onDispose(() => timer?.cancel());
}
