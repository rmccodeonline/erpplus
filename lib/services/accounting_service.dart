import 'package:sqflite/sqflite.dart';

import '../data/db.dart';
import '../data/models.dart';

/// أكواد الحسابات المستخدمة في القيود التلقائية
class Acc {
  Acc._();
  static const cash = '1000';
  static const bank = '1010';
  static const receivable = '1100';
  static const inventory = '1200';
  static const payable = '2000';
  static const taxPayable = '2100';
  static const capital = '3000';
  static const sales = '4000';
  static const salesReturns = '4200';
  static const cogs = '5000';
  static const generalExpense = '5100';
  static const inventoryAdjust = '5900';

  /// حساب النقدية حسب طريقة الدفع
  static String forMethod(PayMethod m) => switch (m) {
        PayMethod.cash => cash,
        PayMethod.card || PayMethod.transfer => bank,
        PayMethod.credit => receivable,
      };
}

/// المحاسبة (قيد مزدوج): كل عملية تنشئ قيد يومية متوازن (مدين = دائن)
class AccountingService {
  AccountingService._();
  static final AccountingService instance = AccountingService._();

  final _db = AppDatabase.instance;

  /// ترحيل قيد يومية (داخل Transaction). يتجاهل السطور الصفرية.
  static Future<int> post(
    DatabaseExecutor ex, {
    required DateTime date,
    required String memo,
    required String refType,
    int? refId,
    required List<JournalLine> lines,
  }) async {
    final valid = lines.where((l) => l.debit.abs() > 0.0001 || l.credit.abs() > 0.0001).toList();
    final dr = valid.fold(0.0, (s, l) => s + l.debit);
    final cr = valid.fold(0.0, (s, l) => s + l.credit);
    if ((dr - cr).abs() > 0.01) {
      throw StateError('Unbalanced journal entry: $dr != $cr ($memo)');
    }
    if (valid.isEmpty) return 0;
    final id = await ex.insert('journal_entries', {
      'date': date.toIso8601String(),
      'memo': memo,
      'ref_type': refType,
      'ref_id': refId,
    });
    for (final l in valid) {
      await ex.insert('journal_lines', {
        'entry_id': id,
        'account_code': l.accountCode,
        'debit': l.debit,
        'credit': l.credit,
      });
    }
    return id;
  }

  Future<List<Account>> accounts() async {
    final d = await _db.db;
    final r = await d.query('accounts', orderBy: 'code');
    return r.map(Account.fromMap).toList();
  }

  Future<List<Account>> expenseAccounts() async {
    final all = await accounts();
    return all.where((a) => a.type == 'expense' && a.code != Acc.cogs && a.code != Acc.inventoryAdjust).toList();
  }

  /// إضافة حساب مصروفات جديد (مثل: تسويق)
  Future<void> addExpenseAccount(String nameAr, String nameEn) async {
    final d = await _db.db;
    final r = await d.rawQuery("SELECT MAX(CAST(code AS INTEGER)) AS m FROM accounts WHERE type = 'expense' AND code < '5900'");
    final next = (((r.first['m'] as num?)?.toInt() ?? 5600) + 10).toString();
    await d.insert('accounts', {'code': next, 'name_ar': nameAr, 'name_en': nameEn, 'type': 'expense', 'system': 0});
    DataBus.instance.changed();
  }

  /// أرصدة الحسابات (ميزان المراجعة) حتى تاريخ معين أو خلال فترة
  Future<List<AccountBalance>> trialBalance({DateRange? range}) async {
    final d = await _db.db;
    final where = range == null ? '' : 'WHERE e.date >= ? AND e.date < ?';
    final args = range == null ? <Object>[] : [range.fromIso, range.toIso];
    final r = await d.rawQuery('''
      SELECT a.code, a.name_ar, a.name_en, a.type,
             COALESCE(SUM(x.debit), 0) AS dr, COALESCE(SUM(x.credit), 0) AS cr
      FROM accounts a
      LEFT JOIN (
        SELECT l.account_code, l.debit, l.credit FROM journal_lines l
        JOIN journal_entries e ON e.id = l.entry_id $where
      ) x ON x.account_code = a.code
      GROUP BY a.code ORDER BY a.code
    ''', args);
    return r
        .map((m) => AccountBalance(Account.fromMap(m), (m['dr'] as num).toDouble(), (m['cr'] as num).toDouble()))
        .toList();
  }

  Future<double> accountBalance(String code, {DateRange? range}) async {
    final tb = await trialBalance(range: range);
    return tb.firstWhere((b) => b.account.code == code, orElse: () => AccountBalance(
          Account(code: code, nameAr: '', nameEn: '', type: 'asset'), 0, 0)).balance;
  }

  /// قائمة الدخل (الأرباح والخسائر) لفترة
  Future<ProfitAndLoss> profitAndLoss(DateRange range) async {
    final tb = await trialBalance(range: range);
    double bal(String code) =>
        tb.firstWhere((b) => b.account.code == code, orElse: () => AccountBalance(
              Account(code: code, nameAr: '', nameEn: '', type: 'revenue'), 0, 0)).balance;
    final sales = bal(Acc.sales);
    final returns = -bal(Acc.salesReturns); // رصيد مدين في حساب إيرادات
    final cogs = bal(Acc.cogs);
    final expenses = tb
        .where((b) => b.account.type == 'expense' && b.account.code != Acc.cogs)
        .where((b) => b.balance.abs() > 0.0001)
        .toList();
    return ProfitAndLoss(
      sales: sales,
      returns: returns,
      cogs: cogs,
      expenses: expenses,
    );
  }

  /// آخر القيود
  Future<List<JournalEntryView>> journal({int limit = 100, DateRange? range}) async {
    final d = await _db.db;
    final entries = await d.query(
      'journal_entries',
      where: range == null ? null : 'date >= ? AND date < ?',
      whereArgs: range == null ? null : [range.fromIso, range.toIso],
      orderBy: 'id DESC',
      limit: limit,
    );
    final out = <JournalEntryView>[];
    for (final e in entries) {
      final lines = await d.rawQuery('''
        SELECT l.account_code, a.name_ar, a.name_en, l.debit, l.credit
        FROM journal_lines l JOIN accounts a ON a.code = l.account_code
        WHERE l.entry_id = ? ORDER BY l.debit DESC
      ''', [e['id']]);
      out.add(JournalEntryView(
        (e['id'] as num).toInt(),
        DateTime.parse(e['date'] as String),
        (e['memo'] ?? '') as String,
        (e['ref_type'] ?? '') as String,
        lines
            .map((l) => (
                  l['account_code'] as String,
                  '${l['name_ar']}|${l['name_en']}',
                  (l['debit'] as num).toDouble(),
                  (l['credit'] as num).toDouble(),
                ))
            .toList(),
      ));
    }
    return out;
  }

  // ───────────── المصروفات ─────────────
  Future<void> addExpense({
    required String accountCode,
    required double amountFc,
    required Currency currency,
    required PayMethod method,
    String note = '',
    DateTime? date,
  }) async {
    final d = await _db.db;
    final when = date ?? DateTime.now();
    final amount = amountFc * currency.rate;
    await d.transaction((txn) async {
      final id = await txn.insert('expenses', {
        'date': when.toIso8601String(),
        'account_code': accountCode,
        'currency': currency.code,
        'rate': currency.rate,
        'amount_fc': amountFc,
        'amount': amount,
        'method': method.name,
        'note': note,
      });
      await txn.insert('payments', {
        'date': when.toIso8601String(),
        'direction': 'out',
        'kind': 'expense',
        'ref_type': 'expense',
        'ref_id': id,
        'method': method.name,
        'currency': currency.code,
        'rate': currency.rate,
        'amount_fc': amountFc,
        'amount': amount,
        'note': note,
      });
      await post(txn,
          date: when,
          memo: note.isEmpty ? 'مصروف' : 'مصروف: $note',
          refType: 'expense',
          refId: id,
          lines: [
            JournalLine(accountCode, debit: amount),
            JournalLine(Acc.forMethod(method), credit: amount),
          ]);
    });
    DataBus.instance.changed();
  }

  Future<List<Map<String, Object?>>> expenses(DateRange range) async {
    final d = await _db.db;
    return d.rawQuery('''
      SELECT x.*, a.name_ar, a.name_en FROM expenses x JOIN accounts a ON a.code = x.account_code
      WHERE x.date >= ? AND x.date < ? ORDER BY x.date DESC
    ''', [range.fromIso, range.toIso]);
  }

  /// إيداع رأس مال في الصندوق أو البنك
  Future<void> addCapital(double amount, {PayMethod method = PayMethod.cash, String note = ''}) async {
    final d = await _db.db;
    final now = DateTime.now();
    await d.transaction((txn) async {
      await txn.insert('payments', {
        'date': now.toIso8601String(),
        'direction': 'in',
        'kind': 'capital',
        'method': method.name,
        'currency': AppDatabase.baseCurrency,
        'rate': 1.0,
        'amount_fc': amount,
        'amount': amount,
        'note': note,
      });
      await post(txn, date: now, memo: 'إيداع رأس مال', refType: 'capital', lines: [
        JournalLine(Acc.forMethod(method), debit: amount),
        JournalLine(Acc.capital, credit: amount),
      ]);
    });
    DataBus.instance.changed();
  }
}

class ProfitAndLoss {
  final double sales;
  final double returns;
  final double cogs;
  final List<AccountBalance> expenses;

  const ProfitAndLoss({required this.sales, required this.returns, required this.cogs, required this.expenses});

  double get netSales => sales - returns;
  double get grossProfit => netSales - cogs;
  double get totalExpenses => expenses.fold(0.0, (s, e) => s + e.balance);
  double get netProfit => grossProfit - totalExpenses;
}
