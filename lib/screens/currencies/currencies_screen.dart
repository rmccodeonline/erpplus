import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models.dart';
import '../../services/currency_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/db_builder.dart';
import '../../widgets/ios_page.dart';
import '../../widgets/ios_widgets.dart';

/// العملات وأسعار الصرف + محوّل العملات
class CurrenciesScreen extends StatefulWidget {
  const CurrenciesScreen({super.key});

  @override
  State<CurrenciesScreen> createState() => _CurrenciesScreenState();
}

class _CurrenciesScreenState extends State<CurrenciesScreen> {
  final svc = CurrencyService.instance;
  final _amount = TextEditingController(text: '1');
  String _from = 'USD';

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _editRate(Currency c) async {
    final s = AppStrings.of(context);
    final v = await iosPrompt(context,
        title: '${s.tr('سعر', 'Rate of')} ${c.name(s.isArabic)}',
        message: s.tr('كم ريال يمني يساوي 1 ${c.code}؟', 'How many YER is 1 ${c.code}?'),
        initial: c.hasRate ? formatQty(c.rate) : '',
        number: true);
    if (v == null) return;
    final rate = parseNum(v);
    if (rate <= 0) {
      if (mounted) showSnack(context, s.tr('أدخل سعراً صحيحاً', 'Enter a valid rate'), error: true);
      return;
    }
    await svc.setRate(c.code, rate);
    if (mounted) showSnack(context, s.tr('تم تحديث سعر الصرف', 'Rate updated'), success: true);
  }

  Future<void> _addCurrency() async {
    final s = AppStrings.of(context);
    final code = await iosPrompt(context, title: s.tr('رمز العملة (3 أحرف)', 'Currency code (3 letters)'), placeholder: 'JOD');
    if (code == null || code.trim().length != 3 || !mounted) return;
    final name = await iosPrompt(context, title: s.tr('اسم العملة', 'Currency name'), placeholder: s.tr('دينار أردني', 'Jordanian Dinar'));
    if (name == null || name.trim().isEmpty || !mounted) return;
    final symbol = await iosPrompt(context, title: s.tr('الرمز', 'Symbol'), placeholder: 'د.أ');
    if (!mounted) return;
    final rate = await iosPrompt(context, title: s.tr('سعر الصرف مقابل الريال اليمني', 'Rate vs YER'), number: true);
    try {
      await svc.add(
        code: code.trim(),
        nameAr: name.trim(),
        nameEn: name.trim(),
        symbol: (symbol ?? '').trim().isEmpty ? code.trim().toUpperCase() : symbol!.trim(),
        rate: parseNum(rate ?? '0'),
      );
    } catch (e) {
      if (mounted) showSnack(context, s.tr('العملة موجودة مسبقاً', 'Currency already exists'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return IosPage(
      title: s.tr('العملات والصرف', 'Currencies'),
      trailing: CupertinoButton(padding: EdgeInsets.zero, onPressed: _addCurrency, child: const Icon(CupertinoIcons.add_circled_solid)),
      slivers: [
        SliverToBoxAdapter(
          child: DbBuilder<List<Currency>>(
            load: svc.all,
            builder: (context, list) {
              final base = list.firstWhere((c) => c.isBase);
              final withRate = list.where((c) => c.hasRate && c.active).toList();
              final from = withRate.where((c) => c.code == _from).firstOrNull ?? base;
              final amount = parseNum(_amount.text);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // المحوّل
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(20)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(s.tr('محوّل العملات', 'Converter'),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: CupertinoTextField(
                                  controller: _amount,
                                  keyboardType: numKeyboard,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white),
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: () async {
                                  final code = await iosPick<String>(context,
                                      title: s.tr('من عملة', 'From'),
                                      selected: from.code,
                                      options: [for (final c in withRate) (c.code, '${c.code} — ${c.name(s.isArabic)}')]);
                                  if (code != null) setState(() => _from = code);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                                  child: Text(from.code,
                                      style: const TextStyle(color: AppColors.royal, fontWeight: FontWeight.w800)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          for (final c in withRate.where((c) => c.code != from.code))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Text(c.code, style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
                                  const Spacer(),
                                  Text(
                                    '${formatMoney(CurrencyService.convert(amount, from, c), decimals: c.decimals == 0 ? 0 : 2)} ${c.symbol}',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15),
                                  ),
                                ],
                              ),
                            ),
                          if (withRate.length < 2)
                            Text(s.tr('حدد أسعار الصرف بالأسفل لتفعيل التحويل', 'Set rates below to enable conversion'),
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
                        ],
                      ),
                    ),
                  ),
                  IosGroup(
                    header: s.tr('أسعار الصرف (مقابل 1 وحدة بالريال اليمني)', 'Rates (YER per 1 unit)'),
                    footer: s.tr(
                        'العملات بدون سعر لا تظهر في الكاشير. اضغط على العملة لتحديث سعرها، ويُحفظ سجل الأسعار.',
                        'Currencies without a rate are hidden in the cashier. Tap to update; history is kept.'),
                    children: [
                      for (final c in list)
                        IosRow(
                          title: '${c.code}  ${c.name(s.isArabic)}',
                          value: c.isBase
                              ? s.tr('الأساسية', 'Base')
                              : (c.hasRate ? formatMoney(c.rate, decimals: c.rate < 10 ? 4 : 2) : s.tr('حدد السعر', 'Set rate')),
                          trailing: c.isBase
                              ? null
                              : Padding(
                                  padding: const EdgeInsetsDirectional.only(start: 8),
                                  child: CupertinoSwitch(
                                    value: c.active,
                                    onChanged: (v) => svc.setActive(c.code, v),
                                  ),
                                ),
                          onTap: c.isBase ? null : () => _editRate(c),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
