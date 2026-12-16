import '../data/db.dart';
import '../data/models.dart';
import 'accounting_service.dart';

/// العملاء (C) والموردون (S) وحساباتهم
class PartyService {
  PartyService._();
  static final PartyService instance = PartyService._();

  final _db = AppDatabase.instance;

  Future<List<Party>> list(String type, {String query = ''}) async {
    final d = await _db.db;
    final q = query.trim();
    final r = await d.query(
      'parties',
      where: q.isEmpty ? 'type = ?' : 'type = ? AND (name LIKE ? OR phone LIKE ?)',
      whereArgs: q.isEmpty ? [type] : [type, '%$q%', '%$q%'],
      orderBy: 'name COLLATE NOCASE',
    );
    return r.map(Party.fromMap).toList();
  }

  Future<Party?> byId(int id) async {
    final d = await _db.db;
    final r = await d.query('parties', where: 'id = ?', whereArgs: [id], limit: 1);
    return r.isEmpty ? null : Party.fromMap(r.first);
  }

  Future<int> add(String type, {required String name, String phone = '', String note = ''}) async {
    final d = await _db.db;
    final id = await d.insert('parties', {
      'type': type,
      'name': name.trim(),
      'phone': phone.trim(),
      'note': note.trim(),
      'balance': 0.0,
      'created_at': DateTime.now().toIso8601String(),
    });
    DataBus.instance.changed();
    return id;
  }

  Future<void> update(int id, {required String name, String phone = '', String note = ''}) async {
    final d = await _db.db;
    await d.update('parties', {'name': name.trim(), 'phone': phone.trim(), 'note': note.trim()},
        where: 'id = ?', whereArgs: [id]);
    DataBus.instance.changed();
  }

  /// سداد: من العميل لنا (يقلل ذممه) أو منا للمورد (يقلل ما علينا)
  Future<void> settle(Party party, {required double amountFc, required Currency currency, required PayMethod method, String note = ''}) async {
    final d = await _db.db;
    final now = DateTime.now();
    final amount = amountFc * currency.rate;
    await d.transaction((txn) async {
      await txn.rawUpdate('UPDATE parties SET balance = balance - ? WHERE id = ?', [amount, party.id]);
      await txn.insert('payments', {
        'date': now.toIso8601String(),
        'direction': party.isCustomer ? 'in' : 'out',
        'kind': party.isCustomer ? 'customer_payment' : 'supplier_payment',
        'party_id': party.id,
        'method': method.name,
        'currency': currency.code,
        'rate': currency.rate,
        'amount_fc': amountFc,
        'amount': amount,
        'note': note,
      });
      final cashAcc = Acc.forMethod(method == PayMethod.credit ? PayMethod.cash : method);
      await AccountingService.post(txn,
          date: now,
          memo: party.isCustomer ? 'تحصيل من العميل: ${party.name}' : 'سداد للمورد: ${party.name}',
          refType: 'settlement',
          refId: party.id,
          lines: party.isCustomer
              ? [JournalLine(cashAcc, debit: amount), JournalLine(Acc.receivable, credit: amount)]
              : [JournalLine(Acc.payable, debit: amount), JournalLine(cashAcc, credit: amount)]);
    });
    DataBus.instance.changed();
  }

  /// كشف حساب مبسط: الفواتير والدفعات
  Future<List<({DateTime date, String label, double debit, double credit})>> statement(Party party) async {
    final d = await _db.db;
    final out = <({DateTime date, String label, double debit, double credit})>[];
    if (party.isCustomer) {
      final sales = await d.query('sales', where: 'customer_id = ?', whereArgs: [party.id]);
      for (final s in sales) {
        final total = (s['total'] as num).toDouble();
        final paid = (s['paid'] as num).toDouble();
        final returned = s['status'] == 'returned';
        out.add((date: DateTime.parse(s['date'] as String), label: '${s['number']}', debit: total, credit: 0));
        if (paid > 0) {
          out.add((date: DateTime.parse(s['date'] as String), label: '${s['number']} ✓', debit: 0, credit: paid));
        }
        if (returned && total - paid > 0) {
          out.add((date: DateTime.parse(s['date'] as String), label: '${s['number']} ↩', debit: 0, credit: total - paid));
        }
      }
    } else {
      final purchases = await d.query('purchases', where: 'supplier_id = ?', whereArgs: [party.id]);
      for (final p in purchases) {
        final total = (p['total'] as num).toDouble();
        final paid = (p['paid'] as num).toDouble();
        out.add((date: DateTime.parse(p['date'] as String), label: '${p['number']}', debit: 0, credit: total));
        if (paid > 0) {
          out.add((date: DateTime.parse(p['date'] as String), label: '${p['number']} ✓', debit: paid, credit: 0));
        }
      }
    }
    final pays = await d.query('payments',
        where: 'party_id = ? AND kind IN (?, ?)', whereArgs: [party.id, 'customer_payment', 'supplier_payment']);
    for (final p in pays) {
      final amount = (p['amount'] as num).toDouble();
      final label = '${p['note'] ?? ''}'.isEmpty ? '${p['currency']} ${(p['amount_fc'] as num).toStringAsFixed(2)}' : '${p['note']}';
      out.add(party.isCustomer
          ? (date: DateTime.parse(p['date'] as String), label: label, debit: 0, credit: amount)
          : (date: DateTime.parse(p['date'] as String), label: label, debit: amount, credit: 0));
    }
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

  Future<double> totalBalance(String type) async {
    final d = await _db.db;
    final r = await d.rawQuery('SELECT COALESCE(SUM(balance), 0) AS b FROM parties WHERE type = ?', [type]);
    return (r.first['b'] as num).toDouble();
  }
}
