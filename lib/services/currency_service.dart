import '../data/db.dart';
import '../data/models.dart';

/// العملات وأسعار الصرف
class CurrencyService {
  CurrencyService._();
  static final CurrencyService instance = CurrencyService._();

  final _db = AppDatabase.instance;
  List<Currency> _cache = [];

  /// آخر قائمة محمّلة (للاستخدام المتزامن في الواجهة)
  List<Currency> get cached => _cache;

  Future<List<Currency>> all() async {
    final d = await _db.db;
    final r = await d.query('currencies', orderBy: 'is_base DESC, active DESC, code');
    _cache = r.map(Currency.fromMap).toList();
    return _cache;
  }

  /// العملات المفعّلة والتي لها سعر صرف (صالحة للبيع والدفع)
  Future<List<Currency>> usable() async =>
      (await all()).where((c) => c.active && c.hasRate).toList();

  Future<Currency> base() async {
    final list = _cache.isEmpty ? await all() : _cache;
    return list.firstWhere((c) => c.isBase);
  }

  Future<Currency?> byCode(String code) async {
    final list = _cache.isEmpty ? await all() : _cache;
    for (final c in list) {
      if (c.code == code.toUpperCase()) return c;
    }
    return null;
  }

  /// تحديث سعر الصرف مع حفظ السجل التاريخي
  Future<void> setRate(String code, double rate) async {
    final d = await _db.db;
    final now = DateTime.now().toIso8601String();
    await d.transaction((txn) async {
      await txn.update('currencies', {'rate': rate, 'updated_at': now}, where: 'code = ? AND is_base = 0', whereArgs: [code]);
      await txn.insert('rate_history', {'code': code, 'rate': rate, 'date': now});
    });
    await all();
    DataBus.instance.changed();
  }

  Future<void> setActive(String code, bool active) async {
    final d = await _db.db;
    await d.update('currencies', {'active': active ? 1 : 0}, where: 'code = ? AND is_base = 0', whereArgs: [code]);
    await all();
    DataBus.instance.changed();
  }

  /// إضافة عملة غير موجودة في القائمة
  Future<void> add({
    required String code,
    required String nameAr,
    required String nameEn,
    required String symbol,
    required double rate,
    int decimals = 2,
  }) async {
    final d = await _db.db;
    await d.insert('currencies', {
      'code': code.toUpperCase(),
      'name_ar': nameAr,
      'name_en': nameEn,
      'symbol': symbol,
      'rate': rate,
      'decimals': decimals,
      'is_base': 0,
      'active': 1,
      'updated_at': DateTime.now().toIso8601String(),
    });
    await all();
    DataBus.instance.changed();
  }

  Future<List<(DateTime, double)>> history(String code, {int limit = 30}) async {
    final d = await _db.db;
    final r = await d.query('rate_history', where: 'code = ?', whereArgs: [code], orderBy: 'id DESC', limit: limit);
    return r.map((m) => (DateTime.parse(m['date'] as String), (m['rate'] as num).toDouble())).toList();
  }

  /// تحويل مبلغ بين عملتين عبر العملة الأساسية
  static double convert(double amount, Currency from, Currency to) {
    if (from.code == to.code) return amount;
    if (!from.hasRate || !to.hasRate) return 0;
    return amount * from.rate / to.rate;
  }
}
