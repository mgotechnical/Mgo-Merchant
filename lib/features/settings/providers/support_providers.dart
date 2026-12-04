import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/support.dart';
import '../../../data/providers/repository_providers.dart';

final supportRequestsProvider =
    FutureProvider.autoDispose<List<SupportRequest>>((ref) {
      ref.watch(dataRevisionProvider);
      return ref.watch(supportRepositoryProvider).requests();
    });

final supportRequestProvider = FutureProvider.autoDispose
    .family<SupportRequest, String>((ref, id) {
      ref.watch(dataRevisionProvider);
      return ref.watch(supportRepositoryProvider).request(id);
    });
