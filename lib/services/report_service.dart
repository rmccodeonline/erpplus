import '../data/db.dart';
import '../data/models.dart';

class SalesSummary {
  final int count;
  final double total;
  final double tax;
  final double discount;
  final double cost;
  final double paid;
  final int returnedCount;
  final double returnedTotal;

  const SalesSummary({
    required this.count,
    required this.total,
    required this.tax,
    required this.discount,
    required this.cost,
    required this.paid,
    required this.returnedCount,
    required this.returnedTotal,
  });

  double get netRevenue => total - tax;
  double get profit => netRevenue - cost;
  double get margin => netRevenue <= 0 ? 0 : profit / netRevenue;
  double get average => count == 0 ? 0 : total / count;
  double get due => total - paid;
}

/// التقارير والإحصائيات (تُستخدم في الواجهة والمساعد الذكي)
class ReportService {
  ReportService._();
  static final ReportService instance = ReportService._();

  final _db = AppDatabase.instance;

  Future<SalesSummary> salesSummary(DateRange r) async {
    final d = await _db.db;
    final m = (await d.rawQuery('''
      SELECT COUNT(*) AS n, COALESCE(SUM(total),0) AS t, COALESCE(SUM(tax),0) AS tx,
             COALESCE(SUM(discount),0) AS ds, COALESCE(SUM(cost_total),0) AS c, COALESCE(SUM(paid),0) AS pd
      FROM sales WHERE status != 'returned' AND date >= ? AND date < ?
    ''', [r.fromIso, r.toIso])).first;
    final ret = (await d.rawQuery('''
      SELECT COUNT(*) AS n, COALESCE(SUM(total),0) AS t FROM sales
      WHERE status = 'returned' AND date >= ? AND date < ?
    ''', [r.fromIso, r.toIso])).first;
    double n(Object? v) => (v as num).toDouble();
    return SalesSummary(
      count: (m['n'] as num).toInt(),
      total: n(m['t']),
      tax: n(m['tx']),
      discount: n(m['ds']),
      cost: n(m['c']),
      paid: n(m['pd']),
      returnedCount: (ret['n'] as num).toInt(),
      returnedTotal: n(ret['t']),
    );
  }

  /// الأصناف الأكثر (أو الأقل) مبيعاً
  Future<List<({String name, double qty, double revenue, double profit})>> topProducts(DateRange r,
      {int limit = 5, bool ascending = false, bool byRevenue = false}) async {
    final d = await _db.db;
    final order = byRevenue ? 'rev' : 'q';
    final rows = await d.rawQuery('''
      SELECT i.name, SUM(i.qty) AS q, SUM(i.price * i.qty - i.discount) AS rev,
             SUM(i.price * i.qty - i.discount - i.cost * i.qty) AS pr
      FROM sale_items i JOIN sales s ON s.id = i.sale_id
      WHERE s.status != 'returned' AND s.date >= ? AND s.date < ?
      GROUP BY COALESCE(i.product_id, i.name)
      ORDER BY $order ${ascending ? 'ASC' : 'DESC'} LIMIT $limit
    ''', [r.fromIso, r.toIso]);
    return rows
        .map((m) => (
              name: m['name'] as String,
              qty: (m['q'] as num).toDouble(),
              revenue: (m['rev'] as num).toDouble(),
              profit: (m['pr'] as num).toDouble(),
            ))
        .toList();
  }

  /// أصناف لم تُبع إطلاقاً في الفترة (راكدة)
  Future<List<Product>> unsoldProducts(DateRange r, {int limit = 10}) async {
    final d = await _db.db;
    final rows = await d.rawQuery('''
      SELECT * FROM products p WHERE p.active = 1 AND NOT EXISTS (
        SELECT 1 FROM sale_items i JOIN sales s ON s.id = i.sale_id
        WHERE i.product_id = p.id AND s.status != 'returned' AND s.date >= ? AND s.date < ?
      ) ORDER BY p.stock * p.cost DESC LIMIT $limit
    ''', [r.fromIso, r.toIso]);
    return rows.map(Product.fromMap).toList();
  }

  Future<Map<String, double>> byMethod(DateRange r) async {
    final d = await _db.db;
    final rows = await d.rawQuery('''
      SELECT method, COALESCE(SUM(total),0) AS t FROM sales
      WHERE status != 'returned' AND date >= ? AND date < ? GROUP BY method
    ''', [r.fromIso, r.toIso]);
    return {for (final m in rows) m['method'] as String: (m['t'] as num).toDouble()};
  }

  /// المبيعات حسب العملة: (المبلغ بالعملة، المعادل بالأساسية، العدد)
  Future<List<({String currency, double amountFc, double amount, int count})>> byCurrency(DateRange r) async {
    final d = await _db.db;
    final rows = await d.rawQuery('''
      SELECT currency, COALESCE(SUM(total / rate),0) AS fc, COALESCE(SUM(total),0) AS t, COUNT(*) AS n FROM sales
      WHERE status != 'returned' AND date >= ? AND date < ? GROUP BY currency ORDER BY t DESC
    ''', [r.fromIso, r.toIso]);
    return rows
        .map((m) => (
              currency: m['currency'] as String,
              amountFc: (m['fc'] as num).toDouble(),
              amount: (m['t'] as num).toDouble(),
              count: (m['n'] as num).toInt(),
            ))
        .toList();
  }

  /// المبيعات حسب اليوم
  Future<List<({DateTime day, double total, int count})>> byDay(DateRange r) async {
    final d = await _db.db;
    final rows = await d.rawQuery('''
      SELECT substr(date, 1, 10) AS dy, COALESCE(SUM(total),0) AS t, COUNT(*) AS n FROM sales
      WHERE status != 'returned' AND date >= ? AND date < ? GROUP BY dy ORDER BY dy
    ''', [r.fromIso, r.toIso]);
    return rows
        .map((m) => (
              day: DateTime.parse(m['dy'] as String),
              total: (m['t'] as num).toDouble(),
              count: (m['n'] as num).toInt(),
            ))
        .toList();
  }

  /// المبيعات حسب الساعة (لمعرفة أوقات الذروة)
  Future<List<({int hour, double total, int count})>> byHour(DateRange r) async {
    final d = await _db.db;
    final rows = await d.rawQuery('''
      SELECT CAST(substr(date, 12, 2) AS INTEGER) AS h, COALESCE(SUM(total),0) AS t, COUNT(*) AS n FROM sales
      WHERE status != 'returned' AND date >= ? AND date < ? GROUP BY h ORDER BY t DESC
    ''', [r.fromIso, r.toIso]);
    return rows
        .map((m) => (hour: (m['h'] as num).toInt(), total: (m['t'] as num).toDouble(), count: (m['n'] as num).toInt()))
        .toList();
  }

  /// أفضل العملاء شراءً
  Future<List<({String name, double total, int count})>> topCustomers(DateRange r, {int limit = 5}) async {
    final d = await _db.db;
    final rows = await d.rawQuery('''
      SELECT p.name, COALESCE(SUM(s.total),0) AS t, COUNT(*) AS n FROM sales s JOIN parties p ON p.id = s.customer_id
      WHERE s.status != 'returned' AND s.date >= ? AND s.date < ? GROUP BY p.id ORDER BY t DESC LIMIT $limit
    ''', [r.fromIso, r.toIso]);
    return rows
        .map((m) => (name: m['name'] as String, total: (m['t'] as num).toDouble(), count: (m['n'] as num).toInt()))
        .toList();
  }

  /// النقدية الفعلية في الصندوق حسب كل عملة (وارد - صادر) للمدفوعات النقدية
  Future<List<({String currency, double amountFc, double amount})>> cashByCurrency({DateRange? range}) async {
    final d = await _db.db;
    final rows = await d.rawQuery('''
      SELECT currency,
             COALESCE(SUM(CASE WHEN direction = 'in' THEN amount_fc ELSE -amount_fc END),0) AS fc,
             COALESCE(SUM(CASE WHEN direction = 'in' THEN amount ELSE -amount END),0) AS t
      FROM payments WHERE method = 'cash' ${range == null ? '' : 'AND date >= ? AND date < ?'}
      GROUP BY currency ORDER BY t DESC
    ''', range == null ? [] : [range.fromIso, range.toIso]);
    return rows
        .map((m) => (
              currency: m['currency'] as String,
              amountFc: (m['fc'] as num).toDouble(),
              amount: (m['t'] as num).toDouble(),
            ))
        .toList();
  }

  Future<double> expensesTotal(DateRange r) async {
    final d = await _db.db;
    final m = (await d.rawQuery(
        'SELECT COALESCE(SUM(amount),0) AS t FROM expenses WHERE date >= ? AND date < ?', [r.fromIso, r.toIso])).first;
    return (m['t'] as num).toDouble();
  }

  Future<List<({String name, double amount})>> expensesByAccount(DateRange r) async {
    final d = await _db.db;
    final rows = await d.rawQuery('''
      SELECT a.name_ar AS n, COALESCE(SUM(x.amount),0) AS t FROM expenses x JOIN accounts a ON a.code = x.account_code
      WHERE x.date >= ? AND x.date < ? GROUP BY a.code ORDER BY t DESC
    ''', [r.fromIso, r.toIso]);
    return rows.map((m) => (name: m['n'] as String, amount: (m['t'] as num).toDouble())).toList();
  }

  Future<double> purchasesTotal(DateRange r) async {
    final d = await _db.db;
    final m = (await d.rawQuery(
        'SELECT COALESCE(SUM(total),0) AS t FROM purchases WHERE date >= ? AND date < ?', [r.fromIso, r.toIso])).first;
    return (m['t'] as num).toDouble();
  }
}
