import 'package:sqflite/sqflite.dart';

import '../data/db.dart';
import '../data/models.dart';
import 'accounting_service.dart';

/// المخزون: الأصناف، التصنيفات، الحركات، التسويات، التقييم
class InventoryService {
  InventoryService._();
  static final InventoryService instance = InventoryService._();

  final _db = AppDatabase.instance;

  // ───────────── التصنيفات ─────────────
  Future<List<ProductCategory>> categories() async {
    final d = await _db.db;
    final r = await d.query('categories', orderBy: 'name');
    return r.map(ProductCategory.fromMap).toList();
  }

  Future<int> addCategory(String name) async {
    final d = await _db.db;
    final count = (await d.rawQuery('SELECT COUNT(*) AS c FROM categories')).first['c'] as int? ?? 0;
    final id = await d.insert('categories', {'name': name.trim(), 'color': count % ProductCategory.palette.length});
    DataBus.instance.changed();
    return id;
  }

  Future<void> deleteCategory(int id) async {
    final d = await _db.db;
    await d.delete('categories', where: 'id = ?', whereArgs: [id]);
    DataBus.instance.changed();
  }

  // ───────────── الأصناف ─────────────
  Future<List<Product>> products({String query = '', int? categoryId, bool activeOnly = true, String filter = 'all'}) async {
    final d = await _db.db;
    final where = <String>[];
    final args = <Object>[];
    if (activeOnly) where.add('active = 1');
    if (categoryId != null) {
      where.add('category_id = ?');
      args.add(categoryId);
    }
    final q = query.trim();
    if (q.isNotEmpty) {
      where.add('(name LIKE ? OR barcode = ? OR sku LIKE ?)');
      args.addAll(['%$q%', q, '%$q%']);
    }
    if (filter == 'low') where.add('track_stock = 1 AND stock <= min_stock AND stock > 0');
    if (filter == 'out') where.add('track_stock = 1 AND stock <= 0');
    final r = await d.query(
      'products',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'name COLLATE NOCASE',
    );
    return r.map(Product.fromMap).toList();
  }

  Future<Product?> byId(int id) async {
    final d = await _db.db;
    final r = await d.query('products', where: 'id = ?', whereArgs: [id], limit: 1);
    return r.isEmpty ? null : Product.fromMap(r.first);
  }

  Future<Product?> byBarcode(String code) async {
    final c = code.trim();
    if (c.isEmpty) return null;
    final d = await _db.db;
    final r = await d.query('products', where: 'barcode = ? AND active = 1', whereArgs: [c], limit: 1);
    return r.isEmpty ? null : Product.fromMap(r.first);
  }

  /// إضافة صنف مع رصيد افتتاحي (يُسجل قيد: مدين المخزون / دائن رأس المال)
  Future<int> addProduct({
    required String name,
    String sku = '',
    String barcode = '',
    int? categoryId,
    String unit = 'قطعة',
    required double cost,
    required double price,
    double openingStock = 0,
    double minStock = 0,
    double taxRate = 0,
    bool trackStock = true,
  }) async {
    final d = await _db.db;
    final now = DateTime.now();
    late int id;
    await d.transaction((txn) async {
      id = await txn.insert('products', {
        'name': name.trim(),
        'sku': sku.trim(),
        'barcode': barcode.trim().isEmpty ? null : barcode.trim(),
        'category_id': categoryId,
        'unit': unit,
        'cost': cost,
        'price': price,
        'stock': openingStock,
        'min_stock': minStock,
        'tax_rate': taxRate,
        'track_stock': trackStock ? 1 : 0,
        'active': 1,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      });
      if (openingStock != 0 && trackStock) {
        await txn.insert('stock_movements', {
          'product_id': id,
          'type': 'opening',
          'qty': openingStock,
          'unit_cost': cost,
          'note': '',
          'date': now.toIso8601String(),
        });
        final value = openingStock * cost;
        await AccountingService.post(txn,
            date: now,
            memo: 'رصيد افتتاحي: ${name.trim()}',
            refType: 'opening',
            refId: id,
            lines: [
              JournalLine(Acc.inventory, debit: value),
              JournalLine(Acc.capital, credit: value),
            ]);
      }
    });
    DataBus.instance.changed();
    return id;
  }

  /// تعديل بيانات الصنف (الكمية تُعدل عبر التسوية فقط)
  Future<void> updateProduct(
    int id, {
    required String name,
    String sku = '',
    String barcode = '',
    int? categoryId,
    String unit = 'قطعة',
    required double price,
    required double cost,
    double minStock = 0,
    double taxRate = 0,
    bool trackStock = true,
  }) async {
    final d = await _db.db;
    await d.update(
      'products',
      {
        'name': name.trim(),
        'sku': sku.trim(),
        'barcode': barcode.trim().isEmpty ? null : barcode.trim(),
        'category_id': categoryId,
        'unit': unit,
        'price': price,
        'cost': cost,
        'min_stock': minStock,
        'tax_rate': taxRate,
        'track_stock': trackStock ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    DataBus.instance.changed();
  }

  /// أرشفة الصنف (لا يُحذف للحفاظ على سجل الفواتير)
  Future<void> archiveProduct(int id) async {
    final d = await _db.db;
    await d.update('products', {'active': 0}, where: 'id = ?', whereArgs: [id]);
    DataBus.instance.changed();
  }

  /// تسوية مخزون: [delta] موجب = إضافة، سالب = نقص/تلف
  Future<void> adjustStock(int productId, double delta, {String note = ''}) async {
    if (delta == 0) return;
    final d = await _db.db;
    final now = DateTime.now();
    await d.transaction((txn) async {
      final r = await txn.query('products', where: 'id = ?', whereArgs: [productId], limit: 1);
      if (r.isEmpty) return;
      final p = Product.fromMap(r.first);
      await txn.rawUpdate('UPDATE products SET stock = stock + ?, updated_at = ? WHERE id = ?',
          [delta, now.toIso8601String(), productId]);
      await txn.insert('stock_movements', {
        'product_id': productId,
        'type': 'adjust',
        'qty': delta,
        'unit_cost': p.cost,
        'note': note,
        'date': now.toIso8601String(),
      });
      final value = (delta * p.cost).abs();
      await AccountingService.post(txn,
          date: now,
          memo: 'تسوية مخزون: ${p.name}${note.isEmpty ? '' : ' ($note)'}',
          refType: 'adjust',
          refId: productId,
          lines: delta > 0
              ? [JournalLine(Acc.inventory, debit: value), JournalLine(Acc.inventoryAdjust, credit: value)]
              : [JournalLine(Acc.inventoryAdjust, debit: value), JournalLine(Acc.inventory, credit: value)]);
    });
    DataBus.instance.changed();
  }

  /// إدخال كمية بتكلفة جديدة (من المشتريات) مع حساب متوسط التكلفة المرجح
  static Future<void> receive(DatabaseExecutor ex, int productId, double qty, double unitCost,
      {required String refType, int? refId, required DateTime date}) async {
    final r = await ex.query('products', where: 'id = ?', whereArgs: [productId], limit: 1);
    if (r.isEmpty) return;
    final p = Product.fromMap(r.first);
    final oldQty = p.stock < 0 ? 0.0 : p.stock;
    final newQty = oldQty + qty;
    final avg = newQty <= 0 ? unitCost : ((oldQty * p.cost) + (qty * unitCost)) / newQty;
    await ex.rawUpdate('UPDATE products SET stock = stock + ?, cost = ?, updated_at = ? WHERE id = ?',
        [qty, avg, date.toIso8601String(), productId]);
    await ex.insert('stock_movements', {
      'product_id': productId,
      'type': refType == 'return' ? 'return' : 'purchase',
      'qty': qty,
      'unit_cost': unitCost,
      'ref_type': refType,
      'ref_id': refId,
      'note': '',
      'date': date.toIso8601String(),
    });
  }

  Future<List<StockMovement>> movements(int productId, {int limit = 100}) async {
    final d = await _db.db;
    final r = await d.query('stock_movements',
        where: 'product_id = ?', whereArgs: [productId], orderBy: 'id DESC', limit: limit);
    return r.map(StockMovement.fromMap).toList();
  }

  /// قيمة المخزون بالتكلفة وبسعر البيع
  Future<({double cost, double retail, int items, double units})> valuation() async {
    final d = await _db.db;
    final r = await d.rawQuery('''
      SELECT COALESCE(SUM(stock * cost), 0) AS c, COALESCE(SUM(stock * price), 0) AS p,
             COUNT(*) AS n, COALESCE(SUM(stock), 0) AS u
      FROM products WHERE active = 1 AND track_stock = 1 AND stock > 0
    ''');
    final m = r.first;
    return (
      cost: (m['c'] as num).toDouble(),
      retail: (m['p'] as num).toDouble(),
      items: (m['n'] as num).toInt(),
      units: (m['u'] as num).toDouble(),
    );
  }

  Future<int> productsCount() async {
    final d = await _db.db;
    return ((await d.rawQuery('SELECT COUNT(*) AS c FROM products WHERE active = 1')).first['c'] as int?) ?? 0;
  }
}
