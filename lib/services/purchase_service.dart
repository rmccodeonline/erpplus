import '../data/db.dart';
import '../data/models.dart';
import 'accounting_service.dart';
import 'inventory_service.dart';

/// سطر في فاتورة شراء: الكمية وتكلفة الوحدة بعملة الفاتورة
class PurchaseLine {
  final Product product;
  double qty;
  double costFc;
  PurchaseLine(this.product, {this.qty = 1, required this.costFc});
  double get totalFc => qty * costFc;
}

/// المشتريات (توريد بضاعة): تزيد المخزون وتحدّث متوسط التكلفة
class PurchaseService {
  PurchaseService._();
  static final PurchaseService instance = PurchaseService._();

  final _db = AppDatabase.instance;

  Future<void> create({
    required List<PurchaseLine> lines,
    required Currency currency,
    Party? supplier,
    required double paidFc,
    PayMethod method = PayMethod.cash,
    String note = '',
  }) async {
    if (lines.isEmpty) return;
    final d = await _db.db;
    final now = DateTime.now();
    final rate = currency.rate;
    final totalFc = lines.fold(0.0, (s, l) => s + l.totalFc);
    final total = totalFc * rate;
    final paid = (paidFc * rate).clamp(0, total).toDouble();
    final due = total - paid;
    if (due > 0.01 && supplier == null) throw StateError('supplier_required');

    await d.transaction((txn) async {
      final number = await AppDatabase.nextNumber(txn, 'purchases', 'PUR');
      final id = await txn.insert('purchases', {
        'number': number,
        'date': now.toIso8601String(),
        'supplier_id': supplier?.id,
        'currency': currency.code,
        'rate': rate,
        'total': total,
        'paid': paid,
        'note': note,
      });
      for (final l in lines) {
        final unitCost = l.costFc * rate;
        await txn.insert('purchase_items', {
          'purchase_id': id,
          'product_id': l.product.id,
          'name': l.product.name,
          'qty': l.qty,
          'cost': unitCost,
        });
        await InventoryService.receive(txn, l.product.id, l.qty, unitCost, refType: 'purchase', refId: id, date: now);
      }
      if (paid > 0) {
        await txn.insert('payments', {
          'date': now.toIso8601String(),
          'direction': 'out',
          'kind': 'purchase',
          'party_id': supplier?.id,
          'ref_type': 'purchase',
          'ref_id': id,
          'method': method.name,
          'currency': currency.code,
          'rate': rate,
          'amount_fc': paid / rate,
          'amount': paid,
          'note': number,
        });
      }
      if (due > 0.01 && supplier != null) {
        await txn.rawUpdate('UPDATE parties SET balance = balance + ? WHERE id = ?', [due, supplier.id]);
      }
      await AccountingService.post(txn,
          date: now,
          memo: 'فاتورة شراء $number${supplier == null ? '' : ' - ${supplier.name}'}',
          refType: 'purchase',
          refId: id,
          lines: [
            JournalLine(Acc.inventory, debit: total),
            JournalLine(Acc.forMethod(method == PayMethod.credit ? PayMethod.cash : method), credit: paid),
            JournalLine(Acc.payable, credit: due > 0.01 ? due : 0),
          ]);
    });
    DataBus.instance.changed();
  }

  Future<List<Map<String, Object?>>> list({DateRange? range, int limit = 100}) async {
    final d = await _db.db;
    return d.rawQuery('''
      SELECT pu.*, p.name AS supplier_name,
             (SELECT COUNT(*) FROM purchase_items i WHERE i.purchase_id = pu.id) AS lines
      FROM purchases pu LEFT JOIN parties p ON p.id = pu.supplier_id
      ${range == null ? '' : 'WHERE pu.date >= ? AND pu.date < ?'}
      ORDER BY pu.id DESC LIMIT $limit
    ''', range == null ? [] : [range.fromIso, range.toIso]);
  }
}
