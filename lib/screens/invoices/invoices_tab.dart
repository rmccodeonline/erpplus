import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../services/report_service.dart';
import '../../services/sales_service.dart';
import '../../widgets/db_builder.dart';
import '../../widgets/ios_page.dart';
import '../../widgets/ios_widgets.dart';
import '../accounting/accounting_screen.dart';
import '../pos/pos_widgets.dart';

/// تبويب الفواتير: ملخص الفترة + البحث + قائمة الفواتير (بيانات حقيقية)
class InvoicesTab extends StatefulWidget {
  final Widget navBar;
  const InvoicesTab({super.key, required this.navBar});

  @override
  State<InvoicesTab> createState() => _InvoicesTabState();
}

class _InvoicesTabState extends State<InvoicesTab> {
  String _period = 'today';
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final periods = reportPeriods(s);
    final p = periods.firstWhere((e) => e.$1 == _period);
    final range = p.$3();
    final bottom = MediaQuery.paddingOf(context).bottom + 24;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        widget.navBar,
        // الفترة
        SliverToBoxAdapter(
          child: SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              itemCount: periods.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final sel = periods[i].$1 == _period;
                final primary = Theme.of(context).colorScheme.primary;
                return GestureDetector(
                  onTap: () => setState(() => _period = periods[i].$1),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: sel ? primary : IosColors.card(context), borderRadius: BorderRadius.circular(18)),
                    child: Text(periods[i].$2,
                        style: TextStyle(fontWeight: FontWeight.w600, color: sel ? Colors.white : IosColors.label(context))),
                  ),
                );
              },
            ),
          ),
        ),
        // الملخص
        SliverToBoxAdapter(
          child: DbBuilder<SalesSummary>(
            load: () => ReportService.instance.salesSummary(range),
            loading: const SizedBox(height: 120),
            builder: (context, sum) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Column(
                children: [
                  Row(children: [
                    Expanded(
                      child: _StatTile(
                        icon: CupertinoIcons.money_dollar_circle_fill,
                        colors: const [Color(0xFF4CD964), Color(0xFF1E9E4A)],
                        label: s.tr('المبيعات', 'Sales'),
                        value: formatMoney(sum.total),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatTile(
                        icon: CupertinoIcons.graph_circle_fill,
                        colors: const [Color(0xFFD17BFF), Color(0xFF8E2DE2)],
                        label: s.tr('الربح', 'Profit'),
                        value: formatMoney(sum.profit),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatTile(
                        icon: CupertinoIcons.doc_text_fill,
                        colors: const [Color(0xFF3D9BFF), Color(0xFF0057E7)],
                        label: s.tr('الفواتير', 'Invoices'),
                        value: '${sum.count}',
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: _StatTile(
                        icon: CupertinoIcons.chart_bar_alt_fill,
                        colors: const [Color(0xFFFFB340), Color(0xFFFF7A00)],
                        label: s.tr('متوسط الفاتورة', 'Avg. ticket'),
                        value: formatMoney(sum.average),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatTile(
                        icon: CupertinoIcons.clock_fill,
                        colors: const [Color(0xFFFF6961), Color(0xFFD70040)],
                        label: s.tr('آجل غير محصّل', 'Unpaid'),
                        value: formatMoney(sum.due),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatTile(
                        icon: CupertinoIcons.arrow_uturn_left_circle_fill,
                        colors: const [Color(0xFF8E8E93), Color(0xFF636366)],
                        label: s.tr('المرتجعات', 'Returns'),
                        value: formatMoney(sum.returnedTotal),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: DbBuilder<Map<String, double>>(
            load: () => ReportService.instance.byMethod(range),
            loading: const SizedBox.shrink(),
            builder: (context, byMethod) => IosGroup(
              header: '${s.tr('حسب طريقة الدفع', 'By payment method')} — ${p.$2}',
              children: [
                for (final m in PayMethod.values)
                  IosRow(
                    icon: m.icon,
                    iconColors: switch (m) {
                      PayMethod.cash => const [Color(0xFF4CD964), Color(0xFF1E9E4A)],
                      PayMethod.card => const [Color(0xFF7D7AFF), Color(0xFF3634A3)],
                      PayMethod.transfer => const [Color(0xFF5AC8FA), Color(0xFF0A84C6)],
                      PayMethod.credit => const [Color(0xFFFFB340), Color(0xFFFF7A00)],
                    },
                    title: m.label(s.isArabic),
                    value: money(s, byMethod[m.name] ?? 0),
                  ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: CupertinoSearchTextField(
              placeholder: s.tr('بحث برقم الفاتورة أو العميل', 'Search number or customer'),
              style: TextStyle(color: IosColors.label(context)),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: DbBuilder<List<Sale>>(
            load: () => SalesService.instance.list(range: range, query: _q),
            builder: (context, list) {
              if (list.isEmpty) {
                return EmptyState(
                  icon: CupertinoIcons.doc_text_search,
                  title: s.tr('لا توجد فواتير في هذه الفترة', 'No invoices in this period'),
                );
              }
              return Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, bottom),
                child: Column(
                  children: [
                    for (final inv in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _InvoiceTile(sale: inv),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _InvoiceTile extends StatelessWidget {
  final Sale sale;
  const _InvoiceTile({required this.sale});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final statusColor = switch (sale.status) {
      'paid' => AppColors.green,
      'partial' => AppColors.warning,
      'credit' => AppColors.warning,
      _ => IosColors.secondary(context),
    };
    return GestureDetector(
      onTap: () async {
        final full = await SalesService.instance.byId(sale.id);
        if (full != null && context.mounted) showReceiptSheet(context, full);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: IosColors.card(context), borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            IosAppIcon(
              icon: sale.isReturned ? CupertinoIcons.arrow_uturn_left : sale.method.icon,
              colors: sale.isReturned
                  ? const [Color(0xFF8E8E93), Color(0xFF636366)]
                  : const [Color(0xFF3D9BFF), Color(0xFF0057E7)],
              size: 40,
              shadow: false,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sale.customerName.isEmpty ? sale.number : '${sale.number} • ${sale.customerName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w600, color: IosColors.label(context)),
                  ),
                  Text(
                    '${formatDateTime(sale.date)}  •  ${sale.statusLabel(s.isArabic)}',
                    style: TextStyle(fontSize: 12.5, color: statusColor),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(money(s, sale.total),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: IosColors.label(context),
                      decoration: sale.isReturned ? TextDecoration.lineThrough : null,
                    )),
                if (sale.currency != 'YER')
                  Text('${formatMoney(sale.totalFc, decimals: 2)} ${sale.currency}',
                      style: TextStyle(fontSize: 11.5, color: IosColors.secondary(context))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final List<Color> colors;
  final String label;
  final String value;
  const _StatTile({required this.icon, required this.colors, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: IosColors.card(context), borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IosAppIcon(icon: icon, colors: colors, size: 30, shadow: false),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: IosColors.label(context))),
            ),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: IosColors.secondary(context))),
          ],
        ),
      );
}
