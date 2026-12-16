import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../services/currency_service.dart';
import '../../services/party_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/db_builder.dart';
import '../../widgets/ios_page.dart';
import '../../widgets/ios_widgets.dart';
import '../pos/pos_widgets.dart';

/// قائمة العملاء (type = 'C') أو الموردين (type = 'S')
class PartiesScreen extends StatefulWidget {
  final String type;
  const PartiesScreen({super.key, required this.type});

  @override
  State<PartiesScreen> createState() => _PartiesScreenState();
}

class _PartiesScreenState extends State<PartiesScreen> {
  String _q = '';
  bool get _customers => widget.type == 'C';

  Future<void> _add() async {
    final s = AppStrings.of(context);
    final name = await iosPrompt(context,
        title: _customers ? s.tr('عميل جديد', 'New customer') : s.tr('مورد جديد', 'New supplier'),
        placeholder: s.tr('الاسم', 'Name'));
    if (name == null || name.trim().isEmpty || !mounted) return;
    final phone = await iosPrompt(context, title: s.tr('رقم الجوال', 'Phone'), placeholder: s.tr('اختياري', 'Optional'));
    await PartyService.instance.add(widget.type, name: name, phone: phone ?? '');
    if (mounted) showSnack(context, s.tr('تمت الإضافة', 'Added'), success: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return IosPage(
      title: _customers ? s.tr('العملاء', 'Customers') : s.tr('الموردون', 'Suppliers'),
      trailing: CupertinoButton(padding: EdgeInsets.zero, onPressed: _add, child: const Icon(CupertinoIcons.person_add_solid)),
      slivers: [
        SliverToBoxAdapter(
          child: DbBuilder<double>(
            load: () => PartyService.instance.totalBalance(widget.type),
            builder: (context, total) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: _customers ? AppColors.brandGradient : const LinearGradient(colors: [Color(0xFFFFB340), Color(0xFFFF7A00)]),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Icon(_customers ? CupertinoIcons.person_2_fill : CupertinoIcons.building_2_fill, color: Colors.white, size: 30),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_customers ? s.tr('إجمالي ديون العملاء', 'Total receivables') : s.tr('إجمالي المستحق للموردين', 'Total payables'),
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
                          Text(money(s, total), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: CupertinoSearchTextField(
              placeholder: s.tr('بحث بالاسم أو الجوال', 'Search name or phone'),
              style: TextStyle(color: IosColors.label(context)),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: DbBuilder<List<Party>>(
            load: () => PartyService.instance.list(widget.type, query: _q),
            builder: (context, list) {
              if (list.isEmpty) {
                return EmptyState(
                  icon: _customers ? CupertinoIcons.person_2 : CupertinoIcons.building_2_fill,
                  title: _q.isEmpty ? (_customers ? s.tr('لا يوجد عملاء', 'No customers') : s.tr('لا يوجد موردون', 'No suppliers')) : s.t('no_results'),
                  action: _q.isEmpty ? s.tr('إضافة', 'Add') : null,
                  onAction: _add,
                );
              }
              return IosGroup(children: [
                for (final p in list)
                  IosRow(
                    icon: _customers ? CupertinoIcons.person_fill : CupertinoIcons.building_2_fill,
                    iconColors: _customers ? const [Color(0xFF3D9BFF), Color(0xFF0057E7)] : const [Color(0xFFFFB340), Color(0xFFFF7A00)],
                    title: p.name,
                    value: p.balance.abs() > 0.01 ? money(s, p.balance) : (p.phone.isEmpty ? null : p.phone),
                    chevron: true,
                    onTap: () => pushPage(context, PartyDetailScreen(partyId: p.id)),
                  ),
              ]);
            },
          ),
        ),
      ],
    );
  }
}

/// تفاصيل عميل/مورد: الرصيد، سداد، كشف حساب
class PartyDetailScreen extends StatelessWidget {
  final int partyId;
  const PartyDetailScreen({super.key, required this.partyId});

  Future<void> _settle(BuildContext context, Party p) async {
    final s = AppStrings.of(context);
    final currencies = await CurrencyService.instance.usable();
    if (!context.mounted) return;
    final code = currencies.length == 1
        ? currencies.first.code
        : await iosPick<String>(context,
            title: s.tr('عملة السداد', 'Currency'),
            options: [for (final c in currencies) (c.code, '${c.code} — ${c.name(s.isArabic)}')]);
    if (code == null || !context.mounted) return;
    final cur = currencies.firstWhere((c) => c.code == code);
    final suggested = cur.rate > 0 ? p.balance / cur.rate : 0;
    final v = await iosPrompt(context,
        title: p.isCustomer ? s.tr('تحصيل من العميل', 'Receive payment') : s.tr('سداد للمورد', 'Pay supplier'),
        message: '${s.tr('الرصيد', 'Balance')}: ${moneyIn(cur, suggested)}',
        initial: suggested > 0 ? formatQty(double.parse(suggested.toStringAsFixed(cur.decimals))) : '',
        number: true);
    if (v == null || !context.mounted) return;
    final amount = parseNum(v);
    if (amount <= 0) return;
    final method = await iosPick<PayMethod>(context, title: s.tr('طريقة الدفع', 'Method'), options: [
      for (final m in [PayMethod.cash, PayMethod.card, PayMethod.transfer]) (m, m.label(s.isArabic)),
    ]);
    if (method == null) return;
    await PartyService.instance.settle(p, amountFc: amount, currency: cur, method: method);
    if (context.mounted) showSnack(context, s.tr('تم تسجيل الدفعة', 'Payment recorded'), success: true);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return DbBuilder<Party?>(
      load: () => PartyService.instance.byId(partyId),
      loading: const Scaffold(body: Center(child: CupertinoActivityIndicator())),
      builder: (context, p) {
        if (p == null) return const Scaffold(body: SizedBox());
        return IosPage(
          title: p.name,
          trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: () async {
              final name = await iosPrompt(context, title: s.tr('الاسم', 'Name'), initial: p.name);
              if (name == null || name.trim().isEmpty || !context.mounted) return;
              final phone = await iosPrompt(context, title: s.tr('الجوال', 'Phone'), initial: p.phone);
              await PartyService.instance.update(p.id, name: name, phone: phone ?? p.phone, note: p.note);
            },
            child: Text(s.tr('تعديل', 'Edit')),
          ),
          slivers: [
            SliverList.list(children: [
              IosGroup(children: [
                IosRow(
                  icon: CupertinoIcons.money_dollar_circle_fill,
                  iconColors: p.balance > 0.01 ? const [Color(0xFFFF6961), Color(0xFFD70040)] : const [Color(0xFF4CD964), Color(0xFF1E9E4A)],
                  title: p.isCustomer ? s.tr('المستحق عليه', 'Balance due') : s.tr('المستحق له', 'We owe'),
                  value: money(s, p.balance),
                ),
                if (p.phone.isNotEmpty)
                  IosRow(icon: CupertinoIcons.phone_fill, iconColors: const [Color(0xFF4CD964), Color(0xFF1E9E4A)], title: s.tr('الجوال', 'Phone'), value: p.phone),
              ]),
              IosGroup(children: [
                IosRow(
                  icon: p.isCustomer ? CupertinoIcons.arrow_down_circle_fill : CupertinoIcons.arrow_up_circle_fill,
                  iconColors: const [Color(0xFF3D9BFF), Color(0xFF0057E7)],
                  title: p.isCustomer ? s.tr('تحصيل دفعة', 'Receive payment') : s.tr('سداد دفعة', 'Make payment'),
                  chevron: true,
                  onTap: () => _settle(context, p),
                ),
              ]),
              IosSectionHeader(s.tr('كشف الحساب', 'Statement')),
              DbBuilder<List<({DateTime date, String label, double debit, double credit})>>(
                load: () => PartyService.instance.statement(p),
                loading: const SizedBox(height: 60),
                builder: (context, rows) {
                  if (rows.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(s.tr('لا توجد حركات', 'No transactions'),
                          textAlign: TextAlign.center, style: TextStyle(color: IosColors.secondary(context))),
                    );
                  }
                  final balances = <double>[];
                  var running = 0.0;
                  for (final r in rows) {
                    running += p.isCustomer ? r.debit - r.credit : r.credit - r.debit;
                    balances.add(running);
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: ColoredBox(
                        color: IosColors.card(context),
                        child: Column(
                          children: [
                            for (var i = 0; i < rows.length; i++)
                              ListTile(
                                dense: true,
                                title: Text(rows[i].label, style: TextStyle(color: IosColors.label(context))),
                                subtitle: Text(formatDateTime(rows[i].date), style: TextStyle(color: IosColors.secondary(context))),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      rows[i].debit > 0 ? '+${formatMoney(rows[i].debit)}' : '-${formatMoney(rows[i].credit)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: (p.isCustomer ? rows[i].debit > 0 : rows[i].credit > 0) ? IosColors.red : AppColors.green,
                                      ),
                                    ),
                                    Text(formatMoney(balances[i]), style: TextStyle(fontSize: 11, color: IosColors.secondary(context))),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ]),
          ],
        );
      },
    );
  }
}
