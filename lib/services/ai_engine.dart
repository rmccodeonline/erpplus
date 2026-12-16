import '../core/utils/format.dart';
import '../data/db.dart';
import '../data/models.dart';
import 'accounting_service.dart';
import 'currency_service.dart';
import 'inventory_service.dart';
import 'party_service.dart';
import 'report_service.dart';
import 'sales_service.dart';

/// محرك الاستعلامات الذكي (محلي بالكامل):
/// يفهم السؤال بالعربية أو الإنجليزية، يستخرج (النية + الفترة + الصنف/العميل/العملة)،
/// ثم يجيب من قاعدة البيانات مباشرة.
class AiEngine {
  AiEngine._();
  static final AiEngine instance = AiEngine._();

  final _reports = ReportService.instance;
  final _inv = InventoryService.instance;
  final _parties = PartyService.instance;
  final _cur = CurrencyService.instance;
  final _acc = AccountingService.instance;

  late bool _ar;
  String _t(String ar, String en) => _ar ? ar : en;
  String _m(num v) => '${formatMoney(v)} ${_t('ر.ي', 'YER')}';
  String _q(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  /// اقتراحات أسئلة للواجهة
  static List<String> suggestions(bool ar) => ar
      ? [
          'ملخص اليوم',
          'أرباح هذا الشهر',
          'الأكثر مبيعاً هذا الأسبوع',
          'نواقص المخزون',
          'كم في الصندوق؟',
          'ديون العملاء',
          'قارن مبيعات هذا الشهر بالشهر الماضي',
          'قيمة المخزون',
          'حول 100 دولار',
          'أوقات الذروة',
          'المبيعات حسب العملة',
          'الأصناف الراكدة',
        ]
      : [
          "Today's summary",
          'Profit this month',
          'Top sellers this week',
          'Low stock',
          'Cash in drawer',
          'Customer debts',
          'Compare this month vs last month',
          'Inventory value',
          'Convert 100 USD',
          'Peak hours',
          'Sales by currency',
          'Dead stock',
        ];

  // ───────────── تطبيع النص ─────────────
  static String normalize(String s) {
    var t = s.toLowerCase();
    t = t.replaceAll(RegExp('[ً-ْـ]'), '');
    t = t.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه').replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
    const ar = '٠١٢٣٤٥٦٧٨٩';
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    for (var i = 0; i < 10; i++) {
      t = t.replaceAll(ar[i], '$i').replaceAll(fa[i], '$i');
    }
    t = t.replaceAll('٫', '.').replaceAll('،', ' ').replaceAll('؟', ' ').replaceAll('?', ' ');
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  bool _has(String t, List<String> words) => words.any(t.contains);

  // ───────────── استخراج الفترة ─────────────
  ({DateRange range, String label})? _period(String t) {
    final m = RegExp(r'(?:اخر|آخر|last)\s*(\d+)\s*(?:يوم|ايام|days?)').firstMatch(t);
    if (m != null) {
      final n = int.parse(m.group(1)!);
      return (range: DateRange.lastDays(n), label: _t('آخر $n يوم', 'last $n days'));
    }
    if (_has(t, ['امس', 'البارحه', 'yesterday'])) return (range: DateRange.yesterday(), label: _t('أمس', 'yesterday'));
    if (_has(t, ['الاسبوع الماضي', 'الاسبوع السابق', 'last week'])) {
      return (range: DateRange.lastWeek(), label: _t('الأسبوع الماضي', 'last week'));
    }
    if (_has(t, ['الشهر الماضي', 'الشهر السابق', 'last month'])) {
      return (range: DateRange.lastMonth(), label: _t('الشهر الماضي', 'last month'));
    }
    if (_has(t, ['السنه الماضيه', 'العام الماضي', 'last year'])) {
      return (range: DateRange.lastYear(), label: _t('العام الماضي', 'last year'));
    }
    if (_has(t, ['اليوم', 'today'])) return (range: DateRange.today(), label: _t('اليوم', 'today'));
    if (_has(t, ['الاسبوع', 'اسبوع', 'week'])) return (range: DateRange.thisWeek(), label: _t('هذا الأسبوع', 'this week'));
    if (_has(t, ['الشهر', 'شهر', 'month'])) return (range: DateRange.thisMonth(), label: _t('هذا الشهر', 'this month'));
    if (_has(t, ['السنه', 'العام', 'سنه', 'year'])) return (range: DateRange.thisYear(), label: _t('هذا العام', 'this year'));
    if (_has(t, ['كل الوقت', 'منذ البدايه', 'الاجمالي الكلي', 'all time', 'ever'])) {
      return (range: DateRange.all(), label: _t('منذ البداية', 'all time'));
    }
    return null;
  }

  // ───────────── السؤال الرئيسي ─────────────
  Future<String> ask(String question, {required bool ar}) async {
    _ar = ar;
    final t = normalize(question);
    if (t.isEmpty) return _help();
    try {
      await AppDatabase.instance.db;
      final p = _period(t);
      final range = p?.range ?? DateRange.today();
      final label = p?.label ?? _t('اليوم', 'today');

      // 1) تحويل عملات: رقم + عملة
      final conv = await _tryConvert(t);
      if (conv != null) return conv;

      // 2) أسعار الصرف
      if (_has(t, ['سعر الصرف', 'اسعار الصرف', 'سعر الدولار', 'سعر العمله', 'الصرف', 'exchange', 'rate'])) {
        return _rates(t);
      }

      // 3) سؤال عن صنف محدد
      final product = await _findProduct(t);
      if (product != null) return _productAnswer(product, t, p?.range ?? DateRange.thisMonth(), p?.label ?? _t('هذا الشهر', 'this month'));

      // 4) سؤال عن عميل/مورد محدد
      final party = await _findParty(t);
      if (party != null) return _partyAnswer(party);

      // 5) باقي النوايا
      if (_has(t, ['قارن', 'مقارنه', 'مقابل', 'compare', ' vs '])) return _compare(range, label);
      if (_has(t, ['نفد', 'نفذ', 'منتهي', 'out of stock'])) return _outOfStock();
      if (_has(t, ['نواقص', 'ناقص', 'قليل', 'اعاده طلب', 'low stock', 'reorder', 'low'])) return _lowStock();
      if (_has(t, ['قيمه المخزون', 'تقييم المخزون', 'inventory value', 'stock value'])) return _inventoryValue();
      if (_has(t, ['راكد', 'لم تبع', 'لا تباع', 'بطيئه', 'dead stock', 'unsold', 'slow'])) {
        return _unsold(p?.range ?? DateRange.lastDays(30), p?.label ?? _t('آخر 30 يوم', 'last 30 days'));
      }
      if (_has(t, ['الاقل مبيعا', 'اقل', 'اسوا', 'least', 'worst'])) return _top(range, label, ascending: true);
      if (_has(t, ['افضل العملاء', 'اكثر العملاء', 'اهم العملاء', 'top customers', 'best customers'])) {
        return _topCustomers(p?.range ?? DateRange.thisMonth(), p?.label ?? _t('هذا الشهر', 'this month'));
      }
      if (_has(t, ['الاكثر', 'افضل', 'اعلي', 'top', 'best'])) return _top(range, label);
      if (_has(t, ['ديون الموردين', 'للموردين', 'علينا', 'مستحق للموردين', 'payable', 'suppliers'])) return _debts('S');
      if (_has(t, ['ديون', 'دين', 'مديون', 'ذمم', 'اجل', 'مستحق', 'receivable', 'owe', 'debt'])) return _debts('C');
      if (_has(t, ['صندوق', 'نقديه', 'نقد', 'كاش', 'درج', 'cash', 'drawer'])) return _cash();
      if (_has(t, ['حسب العمله', 'بالعملات', 'العملات', 'by currency', 'currencies', 'currency'])) {
        return _byCurrency(range, label);
      }
      if (_has(t, ['طريقه الدفع', 'طرق الدفع', 'بطاقه', 'تحويل', 'payment', 'method', 'card'])) return _byMethod(range, label);
      if (_has(t, ['ذروه', 'ساعه', 'ساعات', 'وقت', 'اوقات', 'peak', 'hour', 'busiest'])) {
        return _peak(p?.range ?? DateRange.lastDays(30), p?.label ?? _t('آخر 30 يوم', 'last 30 days'));
      }
      if (_has(t, ['يومي', 'كل يوم', 'حسب اليوم', 'daily', 'per day', 'trend'])) {
        return _daily(p?.range ?? DateRange.lastDays(7), p?.label ?? _t('آخر 7 أيام', 'last 7 days'));
      }
      if (_has(t, ['مرتجع', 'مرتجعات', 'ارجاع', 'return'])) return _returns(range, label);
      if (_has(t, ['ميزان', 'trial balance'])) return _trial();
      if (_has(t, ['مصروف', 'مصاريف', 'نفقات', 'expense'])) return _expenses(range, label);
      if (_has(t, ['مشتريات', 'شراء', 'توريد', 'purchase'])) return _purchases(range, label);
      if (_has(t, ['ربح', 'ارباح', 'الربح', 'خساره', 'هامش', 'profit', 'margin', 'loss', 'net'])) {
        return _profit(p?.range ?? DateRange.thisMonth(), p?.label ?? _t('هذا الشهر', 'this month'));
      }
      if (_has(t, ['متوسط', 'average', 'avg'])) return _average(range, label);
      if (_has(t, ['عدد الفواتير', 'فواتير', 'فاتوره', 'invoices', 'invoice', 'orders'])) return _invoices(range, label);
      if (_has(t, ['مبيعات', 'بيع', 'مبيع', 'دخل', 'ايراد', 'sales', 'revenue', 'income', 'sold'])) {
        return _sales(range, label);
      }
      if (_has(t, ['عدد الاصناف', 'كم صنف', 'الاصناف', 'منتجات', 'products', 'items'])) return _productsCount();
      if (_has(t, ['العملاء', 'customers'])) return _debts('C');
      if (_has(t, ['ملخص', 'تقرير', 'نظره عامه', 'وضع', 'summary', 'overview', 'report', 'how'])) {
        return _overview(range, label);
      }
      return _help();
    } catch (e) {
      return _t('تعذّر تنفيذ الاستعلام: $e', 'Query failed: $e');
    }
  }

  // ───────────── الإجابات ─────────────
  String _help() => _t(
        'اسألني عن أي شيء في نظامك، مثلاً:\n'
            '• مبيعات اليوم / أمس / هذا الأسبوع / الشهر الماضي / آخر 10 أيام\n'
            '• أرباح هذا الشهر، الهامش، المصروفات، المشتريات\n'
            '• الأكثر والأقل مبيعاً، الأصناف الراكدة\n'
            '• نواقص المخزون، الأصناف المنتهية، قيمة المخزون\n'
            '• كم باقي من [اسم الصنف]؟ سعر [اسم الصنف]\n'
            '• ديون العملاء، ديون الموردين، رصيد [اسم العميل]\n'
            '• كم في الصندوق بكل عملة؟ المبيعات حسب العملة\n'
            '• سعر الصرف، حول 100 دولار إلى ريال سعودي\n'
            '• أوقات الذروة، المبيعات اليومية، قارن هذا الشهر بالماضي\n'
            '• ميزان المراجعة، المرتجعات، أفضل العملاء',
        'Ask me anything about your business, e.g.:\n'
            "• Sales today / yesterday / this week / last month / last 10 days\n"
            '• Profit this month, margin, expenses, purchases\n'
            '• Top and least sellers, dead stock\n'
            '• Low stock, out of stock, inventory value\n'
            '• Stock of [product], price of [product]\n'
            '• Customer debts, supplier payables, balance of [customer]\n'
            '• Cash in drawer per currency, sales by currency\n'
            '• Exchange rates, convert 100 USD to SAR\n'
            '• Peak hours, daily sales, compare this month vs last\n'
            '• Trial balance, returns, top customers',
      );

  Future<String> _sales(DateRange r, String label) async {
    final s = await _reports.salesSummary(r);
    if (s.count == 0) return _t('لا توجد مبيعات $label.', 'No sales $label.');
    return '${_t('مبيعات', 'Sales')} $label:\n'
        '• ${_t('الإجمالي', 'Total')}: ${_m(s.total)}\n'
        '• ${_t('عدد الفواتير', 'Invoices')}: ${s.count}\n'
        '• ${_t('متوسط الفاتورة', 'Average')}: ${_m(s.average)}\n'
        '• ${_t('الربح الإجمالي', 'Gross profit')}: ${_m(s.profit)} (${(s.margin * 100).toStringAsFixed(1)}%)\n'
        '${s.discount > 0 ? '• ${_t('الخصومات', 'Discounts')}: ${_m(s.discount)}\n' : ''}'
        '${s.due > 0.01 ? '• ${_t('آجل غير محصّل', 'Uncollected')}: ${_m(s.due)}\n' : ''}'
        '${s.returnedCount > 0 ? '• ${_t('مرتجعات', 'Returns')}: ${s.returnedCount} (${_m(s.returnedTotal)})' : ''}'
            .trimRight();
  }

  Future<String> _invoices(DateRange r, String label) async {
    final s = await _reports.salesSummary(r);
    return '${_t('عدد الفواتير', 'Invoices')} $label: ${s.count}'
        '${s.returnedCount > 0 ? '\n${_t('المرتجعة', 'Returned')}: ${s.returnedCount}' : ''}';
  }

  Future<String> _average(DateRange r, String label) async {
    final s = await _reports.salesSummary(r);
    return '${_t('متوسط قيمة الفاتورة', 'Average ticket')} $label: ${_m(s.average)} (${s.count} ${_t('فاتورة', 'invoices')})';
  }

  Future<String> _profit(DateRange r, String label) async {
    final pl = await _acc.profitAndLoss(r);
    if (pl.netSales == 0 && pl.totalExpenses == 0) return _t('لا توجد حركات $label.', 'No activity $label.');
    final margin = pl.netSales == 0 ? 0 : pl.netProfit / pl.netSales * 100;
    final lines = StringBuffer('${_t('الأرباح والخسائر', 'Profit & loss')} $label:\n')
      ..writeln('• ${_t('صافي المبيعات', 'Net sales')}: ${_m(pl.netSales)}')
      ..writeln('• ${_t('تكلفة البضاعة', 'COGS')}: ${_m(pl.cogs)}')
      ..writeln('• ${_t('مجمل الربح', 'Gross profit')}: ${_m(pl.grossProfit)}')
      ..writeln('• ${_t('المصروفات', 'Expenses')}: ${_m(pl.totalExpenses)}');
    for (final e in pl.expenses) {
      lines.writeln('   - ${e.account.name(_ar)}: ${_m(e.balance)}');
    }
    lines.write('• ${_t('صافي الربح', 'Net profit')}: ${_m(pl.netProfit)} (${margin.toStringAsFixed(1)}%) ${pl.netProfit >= 0 ? '📈' : '📉'}');
    return lines.toString();
  }

  Future<String> _compare(DateRange r, String label) async {
    final prev = r.previous();
    final a = await _reports.salesSummary(r);
    final b = await _reports.salesSummary(prev);
    String pct(double x, double y) {
      if (y == 0) return x == 0 ? '0%' : '+∞';
      final v = (x - y) / y * 100;
      return '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)}%';
    }

    return '${_t('مقارنة', 'Comparison')} $label ${_t('بالفترة السابقة', 'vs previous period')}:\n'
        '• ${_t('المبيعات', 'Sales')}: ${_m(a.total)} ← ${_m(b.total)} (${pct(a.total, b.total)})\n'
        '• ${_t('الفواتير', 'Invoices')}: ${a.count} ← ${b.count} (${pct(a.count.toDouble(), b.count.toDouble())})\n'
        '• ${_t('الربح', 'Profit')}: ${_m(a.profit)} ← ${_m(b.profit)} (${pct(a.profit, b.profit)})\n'
        '• ${_t('متوسط الفاتورة', 'Average')}: ${_m(a.average)} ← ${_m(b.average)}';
  }

  Future<String> _top(DateRange r, String label, {bool ascending = false}) async {
    final list = await _reports.topProducts(r, limit: 7, ascending: ascending);
    if (list.isEmpty) return _t('لا توجد مبيعات $label.', 'No sales $label.');
    final title = ascending ? _t('الأقل مبيعاً', 'Least sold') : _t('الأكثر مبيعاً', 'Top sellers');
    final rows = list.asMap().entries.map((e) =>
        '${e.key + 1}. ${e.value.name} — ${_q(e.value.qty)} ${_t('وحدة', 'units')} • ${_m(e.value.revenue)} • ${_t('ربح', 'profit')} ${_m(e.value.profit)}');
    return '$title $label:\n${rows.join('\n')}';
  }

  Future<String> _unsold(DateRange r, String label) async {
    final list = await _reports.unsoldProducts(r);
    if (list.isEmpty) return _t('كل الأصناف تحركت $label ✅', 'All items sold $label ✅');
    return '${_t('أصناف لم تُبع', 'Unsold items')} $label:\n'
        '${list.map((p) => '• ${p.name} — ${_t('مخزون', 'stock')} ${_q(p.stock)} (${_m(p.stock * p.cost)})').join('\n')}';
  }

  Future<String> _lowStock() async {
    final low = await _inv.products(filter: 'low');
    final out = await _inv.products(filter: 'out');
    if (low.isEmpty && out.isEmpty) return _t('المخزون جيد، لا توجد نواقص ✅', 'Stock is healthy ✅');
    final b = StringBuffer();
    if (out.isNotEmpty) {
      b.writeln('${_t('منتهية', 'Out of stock')} (${out.length}):');
      for (final p in out.take(15)) {
        b.writeln('• ${p.name}');
      }
    }
    if (low.isNotEmpty) {
      b.writeln('${_t('قاربت على النفاد', 'Running low')} (${low.length}):');
      for (final p in low.take(15)) {
        b.writeln('• ${p.name} — ${_q(p.stock)} / ${_t('الحد الأدنى', 'min')} ${_q(p.minStock)}');
      }
    }
    return b.toString().trim();
  }

  Future<String> _outOfStock() async {
    final out = await _inv.products(filter: 'out');
    if (out.isEmpty) return _t('لا توجد أصناف منتهية ✅', 'Nothing is out of stock ✅');
    return '${_t('الأصناف المنتهية', 'Out of stock')} (${out.length}):\n${out.map((p) => '• ${p.name}').join('\n')}';
  }

  Future<String> _inventoryValue() async {
    final v = await _inv.valuation();
    return '${_t('قيمة المخزون', 'Inventory value')}:\n'
        '• ${_t('بالتكلفة', 'At cost')}: ${_m(v.cost)}\n'
        '• ${_t('بسعر البيع', 'At retail')}: ${_m(v.retail)}\n'
        '• ${_t('الربح المتوقع', 'Potential profit')}: ${_m(v.retail - v.cost)}\n'
        '• ${_t('عدد الأصناف', 'Items')}: ${v.items} • ${_t('الوحدات', 'Units')}: ${_q(v.units)}';
  }

  Future<String> _productsCount() async {
    final n = await _inv.productsCount();
    final v = await _inv.valuation();
    return '${_t('عدد الأصناف النشطة', 'Active products')}: $n\n${_t('أصناف لها رصيد', 'In stock')}: ${v.items}';
  }

  Future<String> _debts(String type) async {
    final list = (await _parties.list(type)).where((p) => p.balance > 0.01).toList()
      ..sort((a, b) => b.balance.compareTo(a.balance));
    final total = list.fold(0.0, (s, p) => s + p.balance);
    if (list.isEmpty) {
      return type == 'C' ? _t('لا توجد ديون على العملاء ✅', 'No customer debts ✅') : _t('لا توجد مستحقات للموردين ✅', 'No supplier payables ✅');
    }
    final title = type == 'C' ? _t('ديون العملاء', 'Customer debts') : _t('المستحق للموردين', 'Supplier payables');
    return '$title: ${_m(total)}\n${list.take(10).map((p) => '• ${p.name}: ${_m(p.balance)}').join('\n')}';
  }

  Future<String> _cash() async {
    final all = await _reports.cashByCurrency();
    final today = await _reports.cashByCurrency(range: DateRange.today());
    if (all.isEmpty) return _t('لا توجد حركات نقدية بعد.', 'No cash movements yet.');
    final total = all.fold(0.0, (s, c) => s + c.amount);
    final b = StringBuffer('${_t('النقدية في الصندوق', 'Cash in drawer')}:\n');
    for (final c in all) {
      b.writeln('• ${c.currency}: ${formatMoney(c.amountFc, decimals: c.currency == 'YER' ? 0 : 2)}'
          '${c.currency == AppDatabase.baseCurrency ? '' : ' (≈ ${_m(c.amount)})'}');
    }
    b.writeln('${_t('الإجمالي بالريال', 'Total in YER')}: ${_m(total)}');
    if (today.isNotEmpty) {
      b.write('${_t('صافي حركة اليوم', "Today's net")}: ${_m(today.fold(0.0, (s, c) => s + c.amount))}');
    }
    return b.toString().trim();
  }

  Future<String> _byCurrency(DateRange r, String label) async {
    final list = await _reports.byCurrency(r);
    if (list.isEmpty) return _t('لا توجد مبيعات $label.', 'No sales $label.');
    return '${_t('المبيعات حسب العملة', 'Sales by currency')} $label:\n'
        '${list.map((c) => '• ${c.currency}: ${formatMoney(c.amountFc, decimals: c.currency == 'YER' ? 0 : 2)} (${c.count} ${_t('فاتورة', 'inv')})${c.currency == 'YER' ? '' : ' ≈ ${_m(c.amount)}'}').join('\n')}';
  }

  Future<String> _byMethod(DateRange r, String label) async {
    final m = await _reports.byMethod(r);
    if (m.isEmpty) return _t('لا توجد مبيعات $label.', 'No sales $label.');
    return '${_t('المبيعات حسب طريقة الدفع', 'Sales by method')} $label:\n'
        '${m.entries.map((e) => '• ${PayMethodX.parse(e.key).label(_ar)}: ${_m(e.value)}').join('\n')}';
  }

  Future<String> _peak(DateRange r, String label) async {
    final hours = await _reports.byHour(r);
    if (hours.isEmpty) return _t('لا توجد بيانات كافية $label.', 'Not enough data $label.');
    final top = hours.take(3).map((h) => '• ${h.hour.toString().padLeft(2, '0')}:00 — ${_m(h.total)} (${h.count} ${_t('فاتورة', 'inv')})');
    return '${_t('أوقات الذروة', 'Peak hours')} $label:\n${top.join('\n')}';
  }

  Future<String> _daily(DateRange r, String label) async {
    final days = await _reports.byDay(r);
    if (days.isEmpty) return _t('لا توجد مبيعات $label.', 'No sales $label.');
    final best = days.reduce((a, b) => a.total >= b.total ? a : b);
    return '${_t('المبيعات اليومية', 'Daily sales')} $label:\n'
        '${days.map((d) => '• ${d.day.year}/${two(d.day.month)}/${two(d.day.day)}: ${_m(d.total)} (${d.count})').join('\n')}\n'
        '${_t('أفضل يوم', 'Best day')}: ${best.day.year}/${two(best.day.month)}/${two(best.day.day)}';
  }

  Future<String> _returns(DateRange r, String label) async {
    final s = await _reports.salesSummary(r);
    return '${_t('المرتجعات', 'Returns')} $label: ${s.returnedCount} ${_t('فاتورة', 'invoices')} (${_m(s.returnedTotal)})';
  }

  Future<String> _expenses(DateRange r, String label) async {
    final total = await _reports.expensesTotal(r);
    if (total == 0) return _t('لا توجد مصروفات $label.', 'No expenses $label.');
    final by = await _reports.expensesByAccount(r);
    return '${_t('المصروفات', 'Expenses')} $label: ${_m(total)}\n${by.map((e) => '• ${e.name}: ${_m(e.amount)}').join('\n')}';
  }

  Future<String> _purchases(DateRange r, String label) async {
    final total = await _reports.purchasesTotal(r);
    return '${_t('المشتريات', 'Purchases')} $label: ${_m(total)}';
  }

  Future<String> _topCustomers(DateRange r, String label) async {
    final list = await _reports.topCustomers(r);
    if (list.isEmpty) return _t('لا توجد مبيعات مسجلة لعملاء $label.', 'No customer sales $label.');
    return '${_t('أفضل العملاء', 'Top customers')} $label:\n'
        '${list.asMap().entries.map((e) => '${e.key + 1}. ${e.value.name} — ${_m(e.value.total)} (${e.value.count})').join('\n')}';
  }

  Future<String> _trial() async {
    final tb = (await _acc.trialBalance()).where((b) => b.debit != 0 || b.credit != 0).toList();
    if (tb.isEmpty) return _t('لا توجد قيود بعد.', 'No journal entries yet.');
    final dr = tb.fold(0.0, (s, b) => s + b.debit);
    final cr = tb.fold(0.0, (s, b) => s + b.credit);
    return '${_t('ميزان المراجعة', 'Trial balance')}:\n'
        '${tb.map((b) => '• ${b.account.code} ${b.account.name(_ar)}: ${_m(b.balance)}').join('\n')}\n'
        '${_t('إجمالي المدين', 'Total debit')}: ${_m(dr)} • ${_t('إجمالي الدائن', 'Total credit')}: ${_m(cr)} ${(dr - cr).abs() < 1 ? '✅' : '⚠️'}';
  }

  Future<String> _overview(DateRange r, String label) async {
    final s = await _reports.salesSummary(r);
    final v = await _inv.valuation();
    final low = await _inv.products(filter: 'low');
    final out = await _inv.products(filter: 'out');
    final debts = await _parties.totalBalance('C');
    final top = await _reports.topProducts(r, limit: 3);
    return '${_t('ملخص', 'Summary')} $label:\n'
        '• ${_t('المبيعات', 'Sales')}: ${_m(s.total)} (${s.count} ${_t('فاتورة', 'invoices')})\n'
        '• ${_t('الربح الإجمالي', 'Gross profit')}: ${_m(s.profit)}\n'
        '${top.isEmpty ? '' : '• ${_t('الأكثر مبيعاً', 'Top')}: ${top.map((e) => e.name).join('، ')}\n'}'
        '• ${_t('قيمة المخزون', 'Inventory')}: ${_m(v.cost)}\n'
        '• ${_t('نواقص', 'Low')}: ${low.length} • ${_t('منتهية', 'Out')}: ${out.length}\n'
        '• ${_t('ديون العملاء', 'Receivables')}: ${_m(debts)}';
  }

  // ───────────── العملات ─────────────
  Future<String> _rates(String t) async {
    final list = await _cur.all();
    final specific = list.where((c) => !c.isBase && _currencyMentioned(t, c)).toList();
    final shown = specific.isNotEmpty ? specific : list.where((c) => !c.isBase && c.active).toList();
    final b = StringBuffer('${_t('أسعار الصرف مقابل الريال اليمني', 'Exchange rates vs YER')}:\n');
    for (final c in shown) {
      b.writeln(c.hasRate
          ? '• 1 ${c.code} (${c.name(_ar)}) = ${formatMoney(c.rate, decimals: c.rate < 10 ? 4 : 2)} ${_t('ر.ي', 'YER')}'
          : '• ${c.code}: ${_t('لم يُحدد سعر بعد', 'rate not set')}');
    }
    if (shown.any((c) => !c.hasRate)) {
      b.write(_t('يمكنك تحديد الأسعار من شاشة العملات.', 'Set rates from the Currencies screen.'));
    }
    return b.toString().trim();
  }

  static const Map<String, List<String>> _currencyWords = {
    'USD': ['دولار', 'usd', r'$', 'dollar'],
    'SAR': ['سعودي', 'sar', 'riyal saudi', 'saudi'],
    'YER': ['يمني', 'yer', 'ريال يمني', 'rial'],
    'AED': ['درهم', 'اماراتي', 'aed', 'dirham'],
    'EUR': ['يورو', 'eur', 'euro', '€'],
    'OMR': ['عماني', 'omr'],
    'KWD': ['كويتي', 'kwd', 'دينار'],
    'EGP': ['مصري', 'جنيه مصري', 'egp'],
    'GBP': ['استرليني', 'gbp', 'pound', '£'],
    'TRY': ['تركي', 'ليره', 'try', 'lira'],
  };

  bool _currencyMentioned(String t, Currency c) {
    final words = _currencyWords[c.code] ?? [c.code.toLowerCase()];
    return words.any(t.contains) || t.contains(c.code.toLowerCase()) || t.contains(normalize(c.nameAr));
  }

  /// "حول 100 دولار" / "100 usd to sar" / "كم 50 سعودي بالريال"
  Future<String?> _tryConvert(String t) async {
    final numMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(t);
    if (numMatch == null) return null;
    // "آخر 7 أيام" ليست تحويل عملة
    if (_has(t, ['يوم', 'ايام', 'day', 'فاتوره', 'فواتير', 'invoice'])) return null;
    final list = await _cur.all();
    final mentioned = <Currency>[];
    // ترتيب الظهور في النص
    final positions = <(int, Currency)>[];
    for (final c in list) {
      final words = [...?_currencyWords[c.code], c.code.toLowerCase()];
      var best = -1;
      for (final w in words) {
        final i = t.indexOf(w);
        if (i >= 0 && (best < 0 || i < best)) best = i;
      }
      if (best >= 0) positions.add((best, c));
    }
    positions.sort((a, b) => a.$1.compareTo(b.$1));
    for (final p in positions) {
      if (!mentioned.any((c) => c.code == p.$2.code)) mentioned.add(p.$2);
    }
    // "ريال" وحدها مع "سعودي" قد تطابق اليمني أيضاً — نحذف اليمني إذا ذُكر السعودي/العماني
    if (mentioned.length > 1 && mentioned.any((c) => c.code == 'SAR' || c.code == 'OMR')) {
      final idx = mentioned.indexWhere((c) => c.code == 'YER');
      if (idx >= 0 && !t.contains('يمني') && !t.contains('yer')) mentioned.removeAt(idx);
    }
    if (mentioned.isEmpty) return null;
    final isConvert = _has(t, ['حول', 'تحويل', 'كم', 'يساوي', 'يعادل', 'convert', 'to', 'in', '=', 'بال']);
    if (!isConvert && mentioned.length < 2) return null;

    final amount = double.parse(numMatch.group(1)!);
    final from = mentioned.first;
    if (!from.hasRate) return _t('لم يُحدد سعر صرف ${from.name(true)} بعد. حدده من شاشة العملات.', '${from.code} rate is not set yet.');
    final base = list.firstWhere((c) => c.isBase);
    final targets = mentioned.length > 1 ? mentioned.sublist(1) : [base, ...list.where((c) => !c.isBase && c.hasRate && c.code != from.code).take(4)];
    final b = StringBuffer('${formatMoney(amount, decimals: from.decimals)} ${from.code} =\n');
    for (final to in targets) {
      if (to.code == from.code) continue;
      if (!to.hasRate) {
        b.writeln('• ${to.code}: ${_t('لا يوجد سعر', 'no rate')}');
        continue;
      }
      final v = CurrencyService.convert(amount, from, to);
      b.writeln('• ${formatMoney(v, decimals: to.decimals == 0 ? 0 : 2)} ${to.code} (${to.name(_ar)})');
    }
    return b.toString().trim();
  }

  // ───────────── كيانات محددة ─────────────
  Future<Product?> _findProduct(String t) async {
    final all = await _inv.products(activeOnly: true);
    Product? best;
    var bestLen = 0;
    for (final p in all) {
      final n = normalize(p.name);
      if (n.length < 2) continue;
      if (t.contains(n) && n.length > bestLen) {
        best = p;
        bestLen = n.length;
      }
      if (p.barcode.isNotEmpty && t.contains(p.barcode)) return p;
    }
    return best;
  }

  Future<Party?> _findParty(String t) async {
    final all = [...await _parties.list('C'), ...await _parties.list('S')];
    Party? best;
    var bestLen = 0;
    for (final p in all) {
      final n = normalize(p.name);
      if (n.length < 3) continue;
      if (t.contains(n) && n.length > bestLen) {
        best = p;
        bestLen = n.length;
      }
    }
    return best;
  }

  Future<String> _productAnswer(Product p, String t, DateRange r, String label) async {
    final sold = (await _reports.topProducts(r, limit: 1000)).where((x) => x.name == p.name).toList();
    final soldQty = sold.isEmpty ? 0.0 : sold.first.qty;
    final soldRev = sold.isEmpty ? 0.0 : sold.first.revenue;
    final b = StringBuffer('📦 ${p.name}\n');
    if (_has(t, ['سعر', 'بكم', 'price', 'cost'])) {
      b.writeln('• ${_t('سعر البيع', 'Price')}: ${_m(p.price)}');
      b.writeln('• ${_t('متوسط التكلفة', 'Avg cost')}: ${_m(p.cost)}');
      b.write('• ${_t('هامش الربح', 'Margin')}: ${(p.margin * 100).toStringAsFixed(1)}%');
      return b.toString();
    }
    b.writeln('• ${_t('المخزون', 'Stock')}: ${p.trackStock ? '${_q(p.stock)} ${p.unit}' : _t('غير متتبع', 'not tracked')}'
        '${p.isOut ? ' ⛔' : (p.isLow ? ' ⚠️' : '')}');
    b.writeln('• ${_t('سعر البيع', 'Price')}: ${_m(p.price)} • ${_t('التكلفة', 'Cost')}: ${_m(p.cost)}');
    b.writeln('• ${_t('المباع', 'Sold')} $label: ${_q(soldQty)} (${_m(soldRev)})');
    if (p.trackStock && soldQty > 0) {
      final days = r.to.difference(r.from).inDays.clamp(1, 36500);
      final perDay = soldQty / days;
      if (perDay > 0) {
        b.write('• ${_t('يكفي تقريباً', 'Lasts about')}: ${(p.stock / perDay).floor()} ${_t('يوم', 'days')}');
      }
    }
    return b.toString().trim();
  }

  Future<String> _partyAnswer(Party p) async {
    if (p.isCustomer) {
      final sales = await SalesService.instance.list(query: p.name, limit: 1000);
      final mine = sales.where((s) => s.customerId == p.id && !s.isReturned).toList();
      final total = mine.fold(0.0, (s, x) => s + x.total);
      return '👤 ${p.name}\n'
          '• ${_t('الرصيد المستحق عليه', 'Balance due')}: ${_m(p.balance)}\n'
          '• ${_t('عدد الفواتير', 'Invoices')}: ${mine.length}\n'
          '• ${_t('إجمالي المشتريات', 'Total purchases')}: ${_m(total)}'
          '${mine.isEmpty ? '' : '\n• ${_t('آخر فاتورة', 'Last invoice')}: ${mine.first.number} (${formatDateTime(mine.first.date)})'}';
    }
    return '🏭 ${p.name}\n• ${_t('المستحق له علينا', 'We owe')}: ${_m(p.balance)}';
  }
}
