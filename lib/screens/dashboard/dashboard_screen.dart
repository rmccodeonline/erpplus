import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app.dart';
import '../../core/config/app_config.dart';
import '../../core/localization/app_strings.dart';
import '../../core/localization/locale_controller.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../models/user.dart';
import '../../services/auth_service.dart';
import '../../services/dashboard_service.dart';
import '../../widgets/common_widgets.dart';
import '../../widgets/ios_tab_bar.dart';
import '../../widgets/ios_widgets.dart';
import '../../data/models.dart';
import '../../services/report_service.dart';
import '../../widgets/db_builder.dart';
import '../../widgets/ios_page.dart';
import '../accounting/accounting_screen.dart';
import '../ai/ai_assistant_sheet.dart';
import '../currencies/currencies_screen.dart';
import '../inventory/inventory_screen.dart';
import '../parties/parties_screen.dart';
import '../purchases/purchase_screen.dart';
import '../invoices/invoices_tab.dart';
import '../pos/cashier_screen.dart';

/// لوحة التحكم بتصميم iOS 17:
///  - تبويب "الرئيسية": وحدات النظام فقط (بحث + أيقونات احترافية)
///  - تبويب "الإعدادات": الترحيب، بيانات المستخدم، التفضيلات، تسجيل الخروج
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  int _tab = 0;
  bool _offline = false;
  String _query = '';

  User? get _user => AuthService.instance.currentUser;
  Subscription? get _sub => AuthService.instance.subscription;

  /// سحب للتحديث: إعادة جلب بيانات الحساب والاشتراك من /api/auth/me
  Future<void> _refresh() async {
    final s = AppStrings.of(context);
    try {
      final data = await ApiClient.instance.get(ApiEndpoints.me);
      AuthService.instance.currentUser = User.fromJson(data['user'] as Map<String, dynamic>);
      AuthService.instance.subscription =
          Subscription.fromJson(data['subscription'] as Map<String, dynamic>?);
      if (mounted) setState(() => _offline = false);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'NETWORK_ERROR' || e.code == 'TIMEOUT') setState(() => _offline = true);
      if (e.code != 'UNAUTHORIZED') showSnack(context, s.apiError(e), error: true);
    }
  }

  Future<void> _logout() async {
    if (!await showIosLogoutDialog(context)) return;
    await AuthService.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
  }

  Future<void> _chooseLanguage() async {
    final s = AppStrings.of(context);
    final picked = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoTheme(
        data: CupertinoThemeData(brightness: Theme.of(context).brightness),
        child: CupertinoActionSheet(
          title: Text(s.t('choose_language')),
          actions: [
            CupertinoActionSheetAction(
              isDefaultAction: s.isArabic,
              onPressed: () => Navigator.pop(ctx, 'ar'),
              child: const Text('العربية'),
            ),
            CupertinoActionSheetAction(
              isDefaultAction: !s.isArabic,
              onPressed: () => Navigator.pop(ctx, 'en'),
              child: const Text('English'),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.t('cancel')),
          ),
        ),
      ),
    );
    if (picked != null && picked != LocaleController.instance.value.languageCode) {
      await LocaleController.instance.toggle();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: IosColors.groupedBg(context),
        extendBody: true,
        drawer: _buildDrawer(s),
        drawerScrimColor: Colors.black.withValues(alpha: 0.25),
        body: IndexedStack(
          index: _tab,
          children: [
            CashierTab(onMenu: () => _scaffoldKey.currentState?.openDrawer()),
            _buildHome(s),
            InvoicesTab(navBar: _navBar(s.tr('الفواتير', 'Invoices'), 'nav_invoices')),
            _buildSettings(s),
          ],
        ),
        // القائمة السفلية: 5 عناصر، الزر المركزي هو المساعد الذكي
        bottomNavigationBar: IosFiveTabBar(
          index: _tab,
          onTap: (i) => setState(() => _tab = i),
          center: const AiOrb(size: 56),
          centerLabel: s.tr('الذكاء', 'AI'),
          onCenterTap: () => showAiAssistant(context),
          items: [
            TabItem(CupertinoIcons.cart, CupertinoIcons.cart_fill, s.tr('الكاشير', 'Cashier')),
            TabItem(CupertinoIcons.square_grid_2x2, CupertinoIcons.square_grid_2x2_fill, s.t('dashboard')),
            TabItem(CupertinoIcons.doc_text, CupertinoIcons.doc_text_fill, s.tr('الفواتير', 'Invoices')),
            TabItem(CupertinoIcons.gear, CupertinoIcons.gear_solid, s.t('tab_settings')),
          ],
        ),
      ),
    );
  }

  /// شريط التنقل بعنوان كبير مع ضبابية (iOS Large Title)
  Widget _navBar(String title, String heroTag, {Widget? trailing}) {
    return CupertinoSliverNavigationBar(
      largeTitle: Text(title),
      // زر القائمة الجانبية
      leading: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          _scaffoldKey.currentState?.openDrawer();
        },
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(CupertinoIcons.line_horizontal_3, size: 26, color: Theme.of(context).colorScheme.primary),
        ),
      ),
      heroTag: heroTag,
      transitionBetweenRoutes: false,
      automaticallyImplyLeading: false,
      trailing: trailing,
      backgroundColor: IosColors.groupedBg(context).withValues(alpha: 0.85),
      border: Border(bottom: BorderSide(color: IosColors.separator(context).withValues(alpha: 0.4), width: 0)),
    );
  }

  ScrollPhysics get _physics =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  /// فتح وحدة من الوحدات
  void _openModule(ErpModule m) {
    final s = AppStrings.of(context);
    final Widget? page = switch (m.key) {
      'sales' => null,
      'purchases' => const PurchaseScreen(),
      'inventory' => const InventoryScreen(),
      'customers' => const PartiesScreen(type: 'C'),
      'suppliers' => const PartiesScreen(type: 'S'),
      'accounts' => const AccountingScreen(initialTab: 2),
      'reports' => const AccountingScreen(),
      'currencies' => const CurrenciesScreen(),
      _ => null,
    };
    if (m.key == 'sales') {
      setState(() => _tab = 2);
      return;
    }
    if (page == null || !m.available) {
      showSnack(context, s.t('coming_soon'), title: s.t(m.key));
      return;
    }
    pushPage(context, page);
  }

  // ───────────────────────── الرئيسية ─────────────────────────
  Widget _buildHome(AppStrings s) {
    final q = _query.trim().toLowerCase();
    final modules = DashboardService.modules
        .where((m) => q.isEmpty || s.t(m.key).toLowerCase().contains(q) || s.t(m.descKey).toLowerCase().contains(q))
        .toList();
    final bottom = MediaQuery.paddingOf(context).bottom + 24;

    return CustomScrollView(
      physics: _physics,
      slivers: [
        _navBar(
          s.t('dashboard'),
          'nav_home',
          trailing: GestureDetector(
            onTap: () => setState(() => _tab = 3),
            child: _Avatar(initials: _user?.initials ?? '?', size: 32),
          ),
        ),
        CupertinoSliverRefreshControl(onRefresh: _refresh),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: CupertinoSearchTextField(
              placeholder: s.t('search'),
              onChanged: (v) => setState(() => _query = v),
              style: TextStyle(color: IosColors.label(context)),
              backgroundColor: Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF1C1C1E)
                  : const Color(0x1F767680),
            ),
          ),
        ),
        SliverToBoxAdapter(child: _TodayOverview(onOpen: () => pushPage(context, const AccountingScreen()))),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 10),
            child: Row(
              children: [
                Text(
                  s.t('modules'),
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: IosColors.label(context)),
                ),
                const Spacer(),
                Text(
                  s.t('modules_count').replaceAll('{n}', '${modules.length}'),
                  style: TextStyle(fontSize: 15, color: IosColors.secondary(context)),
                ),
              ],
            ),
          ),
        ),
        if (modules.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 60),
              child: Column(
                children: [
                  Icon(CupertinoIcons.search, size: 44, color: IosColors.tertiary(context)),
                  const SizedBox(height: 10),
                  Text(s.t('no_results'), style: TextStyle(color: IosColors.secondary(context), fontSize: 17)),
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, bottom),
            sliver: SliverLayoutBuilder(
              builder: (context, c) {
                final w = c.crossAxisExtent;
                final cols = w > 900 ? 4 : (w > 560 ? 3 : 2);
                return SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.02,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, i) => _ModuleCard(
                      module: modules[i],
                      title: s.t(modules[i].key),
                      subtitle: s.t(modules[i].descKey),
                      soon: s.t('soon'),
                      onTap: () => _openModule(modules[i]),
                    ),
                    childCount: modules.length,
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  // ───────────────────────── الإعدادات ─────────────────────────
  Widget _buildSettings(AppStrings s) {
    final u = _user;
    final sub = _sub;
    final bottom = MediaQuery.paddingOf(context).bottom + 24;

    return CustomScrollView(
      physics: _physics,
      slivers: [
        _navBar(s.t('settings'), 'nav_settings'),
        CupertinoSliverRefreshControl(onRefresh: _refresh),
        SliverPadding(
          padding: EdgeInsets.only(bottom: bottom),
          sliver: SliverList.list(
            children: [
              // المربع الترحيبي
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: _WelcomeCard(user: u, sub: sub, s: s),
              ),
              if (_offline)
                _Notice(icon: CupertinoIcons.wifi_slash, color: AppColors.warning, title: s.t('offline_mode')),
              if (sub?.isPending ?? false)
                _Notice(
                  icon: CupertinoIcons.hourglass,
                  color: AppColors.warning,
                  title: s.t('pending_title'),
                  body: s.t('pending_body'),
                ),

              // بيانات المستخدم
              IosGroup(
                header: s.t('account_section'),
                children: [
                  IosRow(
                    icon: CupertinoIcons.mail_solid,
                    iconColors: const [Color(0xFF3D9BFF), Color(0xFF0057E7)],
                    title: s.t('email'),
                    value: u?.email ?? '—',
                  ),
                  IosRow(
                    icon: CupertinoIcons.building_2_fill,
                    iconColors: const [Color(0xFFFFB340), Color(0xFFFF7A00)],
                    title: s.t('company_name'),
                    value: u?.companyName ?? '—',
                  ),
                  IosRow(
                    icon: CupertinoIcons.person_crop_circle_fill_badge_checkmark,
                    iconColors: const [Color(0xFF4CD964), Color(0xFF1E9E4A)],
                    title: s.t('role'),
                    value: s.t('role_${u?.role ?? 'user'}'),
                  ),
                  IosRow(
                    icon: CupertinoIcons.star_fill,
                    iconColors: const [Color(0xFFFFD60A), Color(0xFFFF9F0A)],
                    title: s.t('plan'),
                    value: s.t('plan_${sub?.planType ?? 'starter'}'),
                  ),
                  IosRow(
                    icon: CupertinoIcons.checkmark_seal_fill,
                    iconColors: const [Color(0xFF5AC8FA), Color(0xFF0A84C6)],
                    title: s.t('status'),
                    value: s.t('status_${sub?.status ?? 'pending'}'),
                  ),
                  if (sub?.expiresAt != null)
                    IosRow(
                      icon: CupertinoIcons.timer,
                      iconColors: const [Color(0xFFFF6482), Color(0xFFD70040)],
                      title: s.t('expires_at'),
                      value: _date(sub!.expiresAt),
                    ),
                  IosRow(
                    icon: CupertinoIcons.calendar,
                    iconColors: const [Color(0xFFFF6961), Color(0xFFE5302A)],
                    title: s.t('member_since'),
                    value: _date(u?.createdAt),
                  ),
                ],
              ),

              // التفضيلات
              IosGroup(
                header: s.t('preferences'),
                footer: s.t('appearance_footer'),
                children: [
                  IosRow(
                    icon: CupertinoIcons.globe,
                    iconColors: const [Color(0xFF3D9BFF), Color(0xFF0057E7)],
                    title: s.t('language_row'),
                    value: s.t('current_language'),
                    chevron: true,
                    onTap: _chooseLanguage,
                  ),
                  IosRow(
                    icon: CupertinoIcons.moon_fill,
                    iconColors: const [Color(0xFF7D7AFF), Color(0xFF3634A3)],
                    title: s.t('appearance'),
                    value: s.t('appearance_system'),
                  ),
                ],
              ),

              // إعدادات النظام المحاسبي
              IosGroup(
                header: s.tr('النظام', 'System'),
                children: [
                  IosRow(
                    icon: Icons.currency_exchange_rounded,
                    iconColors: const [Color(0xFF4CD964), Color(0xFF0A84C6)],
                    title: s.tr('العملات وأسعار الصرف', 'Currencies & rates'),
                    value: 'YER',
                    chevron: true,
                    onTap: () => pushPage(context, const CurrenciesScreen()),
                  ),
                  IosRow(
                    icon: CupertinoIcons.cube_box_fill,
                    iconColors: const [Color(0xFF5AC8FA), Color(0xFF0A84C6)],
                    title: s.tr('المخزون والأصناف', 'Inventory & products'),
                    chevron: true,
                    onTap: () => pushPage(context, const InventoryScreen()),
                  ),
                  IosRow(
                    icon: CupertinoIcons.book_fill,
                    iconColors: const [Color(0xFFD17BFF), Color(0xFF8E2DE2)],
                    title: s.tr('دليل الحسابات والقيود', 'Accounts & journal'),
                    chevron: true,
                    onTap: () => pushPage(context, const AccountingScreen(initialTab: 2)),
                  ),
                ],
              ),

              // حول
              IosGroup(
                header: s.t('about'),
                children: [
                  IosRow(
                    icon: CupertinoIcons.info_circle_fill,
                    iconColors: const [Color(0xFF8E8E93), Color(0xFF3A3A3C)],
                    title: s.t('version'),
                    value: '1.0.0',
                  ),
                  IosRow(
                    icon: CupertinoIcons.cloud_fill,
                    iconColors: const [Color(0xFF5AC8FA), Color(0xFF0A84C6)],
                    title: s.t('server'),
                    value: Uri.parse(AppConfig.baseUrl).host,
                  ),
                ],
              ),

              // تسجيل الخروج
              IosGroup(
                children: [
                  IosRow(title: s.t('logout'), destructive: true, centered: true, onTap: _logout),
                ],
              ),

              Padding(
                padding: const EdgeInsets.only(top: 22),
                child: Text(
                  s.t('rights'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: IosColors.tertiary(context)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ───────────────────────── القائمة الجانبية ─────────────────────────
  Widget _buildDrawer(AppStrings s) {
    final u = _user;
    final dark = Theme.of(context).brightness == Brightness.dark;
    void go(VoidCallback action) {
      Navigator.pop(context); // إغلاق القائمة
      action();
    }

    return Drawer(
      width: 300,
      backgroundColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadiusDirectional.horizontal(end: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          color: IosColors.groupedBg(context).withValues(alpha: dark ? 0.86 : 0.9),
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              physics: const BouncingScrollPhysics(),
              children: [
                // الشعار
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 6),
                  child: Row(
                    children: const [
                      LogoMark(size: 38),
                      SizedBox(width: 8),
                      BrandWordmark(fontSize: 22),
                    ],
                  ),
                ),

                // بطاقة المستخدم
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: GestureDetector(
                    onTap: () => go(() => setState(() => _tab = 3)),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: IosColors.card(context),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          _Avatar(initials: u?.initials ?? '?', size: 48),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u?.fullName ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: IosColors.label(context),
                                  ),
                                ),
                                Text(
                                  u?.companyName ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 13, color: IosColors.secondary(context)),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Directionality.of(context) == TextDirection.rtl
                                ? CupertinoIcons.chevron_left
                                : CupertinoIcons.chevron_right,
                            size: 16,
                            color: IosColors.tertiary(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                IosGroup(
                  children: [
                    for (final (i, icon, colors, title) in [
                      (0, CupertinoIcons.cart_fill, const [Color(0xFF4CD964), Color(0xFF1E9E4A)], s.tr('الكاشير', 'Cashier')),
                      (1, CupertinoIcons.square_grid_2x2_fill, const [Color(0xFF3D9BFF), Color(0xFF0057E7)], s.t('dashboard')),
                      (2, CupertinoIcons.doc_text_fill, const [Color(0xFFFFB340), Color(0xFFFF7A00)], s.tr('الفواتير', 'Invoices')),
                    ])
                      IosRow(
                        icon: icon,
                        iconColors: colors,
                        title: title,
                        trailing: _tab == i
                            ? Icon(CupertinoIcons.checkmark_alt, size: 18, color: Theme.of(context).colorScheme.primary)
                            : null,
                        onTap: () => go(() => setState(() => _tab = i)),
                      ),
                    IosRow(
                      icon: Icons.auto_awesome_rounded,
                      iconColors: const [Color(0xFF7D7AFF), Color(0xFF0057E7)],
                      title: s.tr('المساعد الذكي', 'AI Assistant'),
                      chevron: true,
                      onTap: () => go(() => showAiAssistant(context)),
                    ),
                  ],
                ),

                // وحدات النظام
                IosGroup(
                  header: s.t('modules'),
                  children: [
                    for (final m in DashboardService.modules)
                      IosRow(
                        icon: m.icon,
                        iconColors: m.colors,
                        title: s.t(m.key),
                        trailing: m.available ? null : _SoonBadge(text: s.t('soon')),
                        onTap: () => go(() => _openModule(m)),
                      ),
                  ],
                ),

                IosGroup(
                  children: [
                    IosRow(
                      icon: CupertinoIcons.gear_solid,
                      iconColors: const [Color(0xFF8E8E93), Color(0xFF3A3A3C)],
                      title: s.t('settings'),
                      chevron: true,
                      onTap: () => go(() => setState(() => _tab = 3)),
                    ),
                    IosRow(
                      icon: CupertinoIcons.globe,
                      iconColors: const [Color(0xFF3D9BFF), Color(0xFF0057E7)],
                      title: s.t('language_row'),
                      value: s.t('current_language'),
                      chevron: true,
                      onTap: () => go(_chooseLanguage),
                    ),
                  ],
                ),

                IosGroup(
                  children: [
                    IosRow(
                      title: s.t('logout'),
                      destructive: true,
                      centered: true,
                      onTap: () => go(_logout),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _date(DateTime? d) {
    if (d == null) return '—';
    final l = d.toLocal();
    return '${l.year}/${l.month.toString().padLeft(2, '0')}/${l.day.toString().padLeft(2, '0')}';
  }
}

// ───────────────────────── عناصر مساعدة ─────────────────────────

class _Avatar extends StatelessWidget {
  final String initials;
  final double size;
  const _Avatar({required this.initials, this.size = 60});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFA8B1BF), Color(0xFF7D8694)],
          ),
        ),
        child: Text(
          initials,
          style: TextStyle(color: Colors.white, fontSize: size * 0.4, fontWeight: FontWeight.w600),
        ),
      );
}

/// بطاقة وحدة: أيقونة تطبيق iOS + اسم + وصف، مع حركة ضغط
class _ModuleCard extends StatefulWidget {
  final ErpModule module;
  final String title;
  final String subtitle;
  final String soon;
  final VoidCallback onTap;

  const _ModuleCard({
    required this.module,
    required this.title,
    required this.subtitle,
    required this.soon,
    required this.onTap,
  });

  @override
  State<_ModuleCard> createState() => _ModuleCardState();
}

class _ModuleCardState extends State<_ModuleCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.module;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: ShapeDecoration(
            color: IosColors.card(context),
            shape: ContinuousRectangleBorder(borderRadius: BorderRadius.circular(36)),
            shadows: [
              if (Theme.of(context).brightness == Brightness.light)
                BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 12, offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IosAppIcon(icon: m.icon, colors: m.colors, size: 54),
                  const Spacer(),
                  if (!m.available)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: IosColors.separator(context).withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        widget.soon,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: IosColors.secondary(context),
                        ),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                widget.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: IosColors.label(context)),
              ),
              const SizedBox(height: 2),
              Text(
                widget.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, height: 1.3, color: IosColors.secondary(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// المربع الترحيبي في الإعدادات (بتدرج ألوان اللوجو)
class _WelcomeCard extends StatelessWidget {
  final User? user;
  final Subscription? sub;
  final AppStrings s;
  const _WelcomeCard({required this.user, required this.sub, required this.s});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: ShapeDecoration(
        gradient: AppColors.brandGradient,
        shape: ContinuousRectangleBorder(borderRadius: BorderRadius.circular(44)),
        shadows: [
          BoxShadow(color: AppColors.royal.withValues(alpha: 0.3), blurRadius: 24, offset: const Offset(0, 10)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 62,
            height: 62,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 3),
            ),
            child: Text(
              user?.initials ?? '?',
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.royal),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${s.t('hello')}${s.isArabic ? '،' : ','} ${user?.fullName ?? ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  user?.email ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13.5),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _chip(user?.companyName ?? ''),
                    _chip('${s.t('plan')}: ${s.t('plan_${sub?.planType ?? 'starter'}')}'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

class _Notice extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? body;
  const _Notice({required this.icon, required this.color, required this.title, this.body});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: IosColors.card(context),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IosAppIcon(icon: icon, colors: [color, color.withValues(alpha: 0.8)], size: 30, shadow: false),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: IosColors.label(context))),
                  if (body != null) ...[
                    const SizedBox(height: 3),
                    Text(body!, style: TextStyle(color: IosColors.secondary(context), fontSize: 13, height: 1.4)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SoonBadge extends StatelessWidget {
  final String text;
  const _SoonBadge({required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: IosColors.separator(context).withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          text,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: IosColors.secondary(context)),
        ),
      );
}

/// ملخص اليوم الحقيقي في الرئيسية
class _TodayOverview extends StatelessWidget {
  final VoidCallback onOpen;
  const _TodayOverview({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return DbBuilder<(SalesSummary, double)>(
      load: () async {
        final r = DateRange.today();
        return (await ReportService.instance.salesSummary(r), await ReportService.instance.expensesTotal(r));
      },
      loading: const SizedBox(height: 110),
      builder: (context, d) {
        final (sum, exp) = d;
        Widget cell(String label, double v) => Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(formatMoney(v),
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            );
        return GestureDetector(
          onTap: onOpen,
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(s.tr('ملخص اليوم', "Today's overview"),
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                    const Spacer(),
                    Text('${sum.count} ${s.tr('فاتورة', 'invoices')}',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
                    const SizedBox(width: 4),
                    Icon(CupertinoIcons.chevron_forward, color: Colors.white.withValues(alpha: 0.85), size: 15),
                  ],
                ),
                const SizedBox(height: 12),
                Row(children: [
                  cell(s.tr('المبيعات', 'Sales'), sum.total),
                  cell(s.tr('الربح', 'Profit'), sum.profit),
                  cell(s.tr('المصروفات', 'Expenses'), exp),
                ]),
              ],
            ),
          ),
        );
      },
    );
  }
}
