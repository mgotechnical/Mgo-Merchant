import '../../core/models/metal_rate.dart';
import '../../core/models/money.dart';
import '../repositories/repositories.dart';

/// Sample rates, so the screen can be tried without the server.
class MockMetalRateRepository implements MetalRateRepository {
  final _entries = <MetalRateEntry>[
    const MetalRateEntry(
      gradeId: 'g24',
      metalName: 'Gold',
      gradeName: '24K',
      perCarat: false,
      globalRate: Money.rupees(7400),
      customRate: null,
      useCustom: false,
    ),
    const MetalRateEntry(
      gradeId: 'g22',
      metalName: 'Gold',
      gradeName: '22K',
      perCarat: false,
      globalRate: Money.rupees(6800),
      customRate: null,
      useCustom: false,
    ),
    const MetalRateEntry(
      gradeId: 's999',
      metalName: 'Silver',
      gradeName: '999',
      perCarat: false,
      globalRate: Money.rupees(95),
      customRate: null,
      useCustom: false,
    ),
  ];

  MetalRateEntry _replace(
    String gradeId,
    MetalRateEntry Function(MetalRateEntry old) change,
  ) {
    final i = _entries.indexWhere((e) => e.gradeId == gradeId);
    return _entries[i] = change(_entries[i]);
  }

  @override
  Future<List<MetalRateEntry>> list() async => List.of(_entries);

  @override
  Future<MetalRateEntry> save(
    String gradeId, {
    Money? rate,
    required bool useCustom,
  }) async => _replace(
    gradeId,
    (old) => MetalRateEntry(
      gradeId: old.gradeId,
      metalName: old.metalName,
      gradeName: old.gradeName,
      perCarat: old.perCarat,
      globalRate: old.globalRate,
      customRate: rate ?? old.customRate,
      useCustom: useCustom,
    ),
  );

  @override
  Future<MetalRateEntry> clear(String gradeId) async => _replace(
    gradeId,
    (old) => MetalRateEntry(
      gradeId: old.gradeId,
      metalName: old.metalName,
      gradeName: old.gradeName,
      perCarat: old.perCarat,
      globalRate: old.globalRate,
      customRate: null,
      useCustom: false,
    ),
  );
}
