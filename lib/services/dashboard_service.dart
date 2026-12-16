import 'package:flutter/material.dart';

/// وحدات النظام التي تظهر في لوحة التحكم.
///
/// الوحدات المتاحة تعمل على قاعدة البيانات المحلية (SQLite) — [ErpModule.available] = true.
class ErpModule {
  final String key; // مفتاح الترجمة للاسم في AppStrings
  final String descKey; // مفتاح الترجمة للوصف
  final IconData icon;
  final List<Color> colors; // تدرج أيقونة التطبيق (بنمط iOS)
  final bool available;

  const ErpModule(
    this.key,
    this.icon,
    this.colors, {
    required this.descKey,
    this.available = false,
  });
}

class DashboardService {
  DashboardService._();

  static const List<ErpModule> modules = [
    ErpModule('sales', Icons.point_of_sale_rounded, [Color(0xFF4CD964), Color(0xFF1E9E4A)],
        descKey: 'sales_desc', available: true),
    ErpModule('purchases', Icons.shopping_cart_rounded, [Color(0xFFFFB340), Color(0xFFFF7A00)],
        descKey: 'purchases_desc', available: true),
    ErpModule('inventory', Icons.inventory_2_rounded, [Color(0xFF5AC8FA), Color(0xFF0A84C6)],
        descKey: 'inventory_desc', available: true),
    ErpModule('customers', Icons.people_alt_rounded, [Color(0xFF3D9BFF), Color(0xFF0057E7)],
        descKey: 'customers_desc', available: true),
    ErpModule('suppliers', Icons.local_shipping_rounded, [Color(0xFF7D7AFF), Color(0xFF3634A3)],
        descKey: 'suppliers_desc', available: true),
    ErpModule('accounts', Icons.account_balance_rounded, [Color(0xFFD17BFF), Color(0xFF8E2DE2)],
        descKey: 'accounts_desc', available: true),
    ErpModule('currencies', Icons.currency_exchange_rounded, [Color(0xFF4CD964), Color(0xFF0A84C6)],
        descKey: 'currencies_desc', available: true),
    ErpModule('hr', Icons.badge_rounded, [Color(0xFFFF6482), Color(0xFFD70040)],
        descKey: 'hr_desc'),
    ErpModule('reports', Icons.insert_chart_rounded, [Color(0xFF8E8E93), Color(0xFF3A3A3C)],
        descKey: 'reports_desc', available: true),
  ];
}
