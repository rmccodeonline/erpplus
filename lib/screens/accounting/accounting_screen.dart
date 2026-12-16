import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../services/accounting_service.dart';
import '../../services/currency_service.dart';
import '../../services/report_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/db_builder.dart';
import '../../widgets/ios_page.dart';
import '../../widgets/ios_widgets.dart';
import '../pos/pos_widgets.dart';

/// الفترات المتاحة في التقارير
List<(String, String, DateRange Function())> reportPeriods(AppStrings s) => [
      ('today', s.tr('اليوم', 'Today'), DateRange.today),
      ('week', s.tr('هذا الأسبوع', 'This week'), DateRange.thisWeek),
      ('month', s.tr('هذا الشهر', 'This month'), DateRange.thisMonth),
      ('last_month', s.tr('الشهر الماضي', 'Last month'), DateRange.lastMonth),
      ('year', s.tr('هذا العام', 'This year'), DateRange.thisYear),
      ('all', s.tr('منذ البداية', 'All time'), DateRange.all),
    ];

/// المحاسبة: الأرباح والخسائر، المصروفات، ميزان المراجعة، القيود
class AccountingScreen extends StatefulWidget {
  final int initialTab;
  const AccountingScreen({super.key, this.initialTab = 0});

  @override
  State<AccountingScreen> createState() => _AccountingScreenState();
}

class _AccountingScreenState extends State<AccountingScreen> {
  final acc = AccountingService.instance;
  late int _tab = widget.initialTab;
  String _period = 'month';

  DateRange _range(AppStrings s) => reportPeriods(s).firstWhere((p) => p.$1 == _period).$3();
  String _periodLabel(AppStrings s) => reportPeriods(s).firstWhere((p) => p.$1 == _period).$2;

  Future<void> _pickPeriod() async {
    final s = AppStrings.of(context);
    final v = await iosPick<String>(context,
        title: s.tr('الفترة', 'Period'), selected: _period, options: [for (final p in reportPeriods(s)) (p.$1, p.$2)]);
    if (v != null) setState(() => _period = v);
  }

  Future<void> _addExpense() async {
    final s = AppStrings.of(context);
    final accounts = await acc.expenseAccounts();
    if (!mounted) return;
    final code = await iosPick<String>(context, title: s.tr('نوع المصروف', 'Expense type'), options: [
      for (final a in accounts) (a.code, a.name(s.isArabic)),
      ('new', s.tr('+ نوع جديد', '+ New type')),
    ]);
    if (code == null || !mounted) return;
    var accountCode = code;
    if (code == 'new') {
      final name = await iosPrompt(context, title: s.tr('اسم نوع المصروف', 'Expense type name'));
      if (name == null || name.trim().isEmpty) return;
      await acc.addExpenseAccount(name.trim(), name.trim());
      final updated = await acc.expenseAccounts();
      accountCode = updated.last.code;
    }
    final currencies = await CurrencyService.instance.usable();
    if (!mounted) return;
    final curCode = currencies.length == 1
        ? currencies.first.code
        : await iosPick<String>(context,
            title: s.tr('العملة', 'Currency'), options: [for (final c in currencies) (c.code, '${c.code} — ${c.name(s.isArabic)}')]);
    if (curCode == null || !mounted) return;
    final amountStr = await iosPrompt(context, title: s.tr('المبلغ', 'Amount'), number: true);
    if (amountStr == null || !mounted) return;
    final amount = parseNum(amountStr);
    if (amount <= 0) return;
    final note = await iosPrompt(context, title: s.tr('البيان', 'Description'), placeholder: s.tr('اختياري', 'Optional'));
    if (!mounted) return;
    await acc.addExpense(
      accountCode: accountCode,
      amountFc: amount,
      currency: currencies.firstWhere((c) => c.code == curCode),
      method: PayMethod.cash,
      note: note ?? '',
    );
    if (mounted) showSnack(context, s.tr('تم تسجيل المصروف', 'Expense recorded'), success: true);
  }

  Future<void> _addCapital() async {
    final s = AppStrings.of(context);
    final v = await iosPrompt(context,
        title: s.tr('إيداع رأس مال / رصيد افتتاحي للصندوق', 'Capital / opening cash'),
        message: s.tr('المبلغ بالريال اليمني', 'Amount in YER'),
        number: true);
    if (v == null) return;
    final amount = parseNum(v);
    if (amount <= 0) return;
    await acc.addCapital(amount, note: 'رأس مال');
    if (mounted) showSnack(context, s.tr('تم الإيداع', 'Deposited'), success: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final range = _range(s);
    return IosPage(
      title: s.tr('المحاسبة', 'Accounting'),
      trailing: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: () async {
          final v = await iosPick<int>(context, title: s.tr('إضافة', 'Add'), options: [
            (0, s.tr('مصروف', 'Expense')),
            (1, s.tr('إيداع رأس مال', 'Capital deposit')),
          ]);
          if (v == 0) await _addExpense();
          if (v == 1) await _addCapital();
        },
        child: const Icon(CupertinoIcons.add_circled_solid),
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: CupertinoSlidingSegmentedControl<int>(
              groupValue: _tab,
              children: {
                0: Text(s.tr('الأرباح', 'P&L')),
                1: Text(s.tr('المصروفات', 'Expenses')),
                2: Text(s.tr('الميزان', 'Trial')),
                3: Text(s.tr('القيود', 'Journal')),
              },
              onValueChanged: (v) => setState(() => _tab = v ?? 0),
            ),
          ),
        ),
        if (_tab != 2)
          SliverToBoxAdapter(
            child: IosGroup(children: [
              IosRow(
                icon: CupertinoIcons.calendar,
                iconColors: const [Color(0xFFFF6961), Color(0xFFE5302A)],
                title: s.tr('الفترة', 'Period'),
                value: _periodLabel(s),
                chevron: true,
                onTap: _pickPeriod,
              ),
            ]),
          ),
        SliverToBoxAdapter(
          child: switch (_tab) {
            0 => _pl(s, range),
            1 => _expenses(s, range),
            2 => _trial(s),
            _ => _journal(s, range),
          },
        ),
      ],
    );
  }

  Widget _pl(AppStrings s, DateRange range) => DbBuilder<(ProfitAndLoss, SalesSummary)>(
        load: () async => (await acc.profitAndLoss(range), await ReportService.instance.salesSummary(range)),
        builder: (context, data) {
          final pl = data.$1;
          final sum = data.$2;
          final positive = pl.netProfit >= 0;
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                        colors: positive
                            ? const [Color(0xFF4CD964), Color(0xFF1E9E4A)]
                            : const [Color(0xFFFF6961), Color(0xFFD70040)]),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.tr('صافي الربح', 'Net profit'), style: TextStyle(color: Colors.white.withValues(alpha: 0.9))),
                      Text(money(s, pl.netProfit),
                          style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                      Text(
                          '${s.tr('الهامش', 'Margin')}: ${pl.netSales == 0 ? '0' : (pl.netProfit / pl.netSales * 100).toStringAsFixed(1)}%  •  ${sum.count} ${s.tr('فاتورة', 'invoices')}',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.9))),
                    ],
                  ),
                ),
              ),
              IosGroup(header: s.tr('قائمة الدخل', 'Income statement'), children: [
                IosRow(title: s.tr('المبيعات', 'Sales'), value: money(s, pl.sales)),
                if (pl.returns != 0) IosRow(title: s.tr('مردودات المبيعات', 'Returns'), value: '- ${money(s, pl.returns)}'),
                IosRow(title: s.tr('صافي المبيعات', 'Net sales'), value: money(s, pl.netSales)),
                IosRow(title: s.tr('تكلفة البضاعة المباعة', 'COGS'), value: '- ${money(s, pl.cogs)}'),
                IosRow(title: s.tr('مجمل الربح', 'Gross profit'), value: money(s, pl.grossProfit)),
                for (final e in pl.expenses) IosRow(title: e.account.name(s.isArabic), value: '- ${money(s, e.balance)}'),
                IosRow(title: s.tr('صافي الربح', 'Net profit'), value: money(s, pl.netProfit)),
              ]),
              IosGroup(header: s.tr('مؤشرات المبيعات', 'Sales KPIs'), children: [
                IosRow(title: s.tr('متوسط الفاتورة', 'Average ticket'), value: money(s, sum.average)),
                IosRow(title: s.tr('الخصومات', 'Discounts'), value: money(s, sum.discount)),
                IosRow(title: s.tr('الضرائب المحصلة', 'Tax collected'), value: money(s, sum.tax)),
                IosRow(title: s.tr('آجل غير محصّل', 'Uncollected'), value: money(s, sum.due)),
              ]),
            ],
          );
        },
      );

  Widget _expenses(AppStrings s, DateRange range) => DbBuilder<List<Map<String, Object?>>>(
        load: () => acc.expenses(range),
        builder: (context, list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: CupertinoIcons.doc_text,
              title: s.tr('لا توجد مصروفات', 'No expenses'),
              action: s.tr('إضافة مصروف', 'Add expense'),
              onAction: _addExpense,
            );
          }
          final total = list.fold(0.0, (t, m) => t + (m['amount'] as num).toDouble());
          return IosGroup(
            header: '${s.tr('الإجمالي', 'Total')}: ${money(s, total)}',
            children: [
              for (final m in list)
                IosRow(
                  icon: CupertinoIcons.arrow_up_circle_fill,
                  iconColors: const [Color(0xFFFF6961), Color(0xFFD70040)],
                  title: '${s.isArabic ? m['name_ar'] : m['name_en']}${'${m['note'] ?? ''}'.isEmpty ? '' : ' • ${m['note']}'}',
                  value: m['currency'] == 'YER'
                      ? money(s, (m['amount'] as num).toDouble())
                      : '${formatMoney((m['amount_fc'] as num).toDouble(), decimals: 2)} ${m['currency']}',
                ),
            ],
          );
        },
      );

  Widget _trial(AppStrings s) => DbBuilder<List<AccountBalance>>(
        load: () => acc.trialBalance(),
        builder: (context, list) {
          final dr = list.fold(0.0, (t, b) => t + b.debit);
          final cr = list.fold(0.0, (t, b) => t + b.credit);
          final types = ['asset', 'liability', 'equity', 'revenue', 'expense'];
          return Column(
            children: [
              for (final type in types)
                IosGroup(
                  header: list.firstWhere((b) => b.account.type == type).account.typeLabel(s.isArabic),
                  children: [
                    for (final b in list.where((b) => b.account.type == type))
                      IosRow(title: '${b.account.code}  ${b.account.name(s.isArabic)}', value: formatMoney(b.balance)),
                  ],
                ),
              IosGroup(
                footer: (dr - cr).abs() < 1
                    ? s.tr('الميزان متوازن ✅', 'Balanced ✅')
                    : s.tr('تحذير: الميزان غير متوازن', 'Warning: not balanced'),
                children: [
                  IosRow(title: s.tr('إجمالي المدين', 'Total debit'), value: formatMoney(dr)),
                  IosRow(title: s.tr('إجمالي الدائن', 'Total credit'), value: formatMoney(cr)),
                ],
              ),
            ],
          );
        },
      );

  Widget _journal(AppStrings s, DateRange range) => DbBuilder<List<JournalEntryView>>(
        load: () => acc.journal(range: range),
        builder: (context, list) {
          if (list.isEmpty) return EmptyState(icon: CupertinoIcons.book, title: s.tr('لا توجد قيود', 'No entries'));
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              children: [
                for (final e in list)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: IosColors.card(context), borderRadius: BorderRadius.circular(14)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('#${e.id}  ${e.memo}',
                                  style: TextStyle(fontWeight: FontWeight.w600, color: IosColors.label(context))),
                            ),
                            Text(formatDateTime(e.date), style: TextStyle(fontSize: 11.5, color: IosColors.secondary(context))),
                          ],
                        ),
                        const SizedBox(height: 6),
                        for (final l in e.lines)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${l.$4 > 0 ? '    ' : ''}${l.$1} ${l.$2.split('|')[s.isArabic ? 0 : 1]}',
                                    style: TextStyle(fontSize: 13, color: IosColors.secondary(context)),
                                  ),
                                ),
                                SizedBox(
                                  width: 90,
                                  child: Text(l.$3 > 0 ? formatMoney(l.$3) : '',
                                      textAlign: TextAlign.end,
                                      style: const TextStyle(fontSize: 13, color: AppColors.green)),
                                ),
                                SizedBox(
                                  width: 90,
                                  child: Text(l.$4 > 0 ? formatMoney(l.$4) : '',
                                      textAlign: TextAlign.end,
                                      style: const TextStyle(fontSize: 13, color: IosColors.red)),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      );
}
