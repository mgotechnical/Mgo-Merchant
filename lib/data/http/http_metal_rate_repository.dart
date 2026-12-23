import '../../core/models/metal_rate.dart';
import '../../core/models/money.dart';
import '../repositories/repositories.dart';
import 'api_client.dart';
import 'json.dart';

class HttpMetalRateRepository implements MetalRateRepository {
  const HttpMetalRateRepository(this.api);

  final ApiClient api;

  @override
  Future<List<MetalRateEntry>> list() async {
    final data = asMap(await api.get('/merchant/metal-rates'));
    return [for (final r in asMaps(data['rates'])) _entry(r)];
  }

  @override
  Future<MetalRateEntry> save(
    String gradeId, {
    Money? rate,
    required bool useCustom,
  }) async => _entry(
    asMap(
      await api.put(
        '/merchant/metal-rates/$gradeId',
        data: {
          if (rate != null) 'ratePerUnit': rate.toDecimalString(),
          'useCustom': useCustom,
        },
      ),
    ),
  );

  @override
  Future<MetalRateEntry> clear(String gradeId) async =>
      _entry(asMap(await api.delete('/merchant/metal-rates/$gradeId')));

  MetalRateEntry _entry(Map<String, dynamic> r) => MetalRateEntry(
    gradeId: str(r['gradeId']),
    metalName: str(r['metalName']),
    gradeName: str(r['gradeName']),
    perCarat: r['rateUnit'] == 'PER_CARAT',
    globalRate: r['globalRate'] == null ? null : money(r['globalRate']),
    customRate: r['customRate'] == null ? null : money(r['customRate']),
    useCustom: r['useCustom'] == true,
  );
}
