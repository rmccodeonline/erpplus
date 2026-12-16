import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../core/localization/app_strings.dart';
import 'ios_widgets.dart';

/// صفحة فرعية بتصميم iOS: عنوان كبير + زر رجوع + محتوى
class IosPage extends StatelessWidget {
  final String title;
  final List<Widget> slivers;
  final Widget? trailing;
  final Widget? bottomBar;
  final Future<void> Function()? onRefresh;

  const IosPage({
    super.key,
    required this.title,
    required this.slivers,
    this.trailing,
    this.bottomBar,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: IosColors.groupedBg(context),
      bottomNavigationBar: bottomBar,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          CupertinoSliverNavigationBar(
            largeTitle: Text(title),
            trailing: trailing,
            transitionBetweenRoutes: false,
            heroTag: 'page_$title',
            previousPageTitle: AppStrings.of(context).tr('رجوع', 'Back'),
            backgroundColor: IosColors.groupedBg(context).withValues(alpha: 0.85),
            border: Border(bottom: BorderSide(color: IosColors.separator(context).withValues(alpha: 0.4), width: 0)),
          ),
          if (onRefresh != null) CupertinoSliverRefreshControl(onRefresh: onRefresh),
          ...slivers,
          SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 30)),
        ],
      ),
    );
  }
}

/// فتح صفحة بحركة iOS
Future<T?> pushPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(CupertinoPageRoute(builder: (_) => page));

/// حقل إدخال داخل مجموعة iOS (عنوان على اليمين وحقل على اليسار)
class IosFieldRow extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String? placeholder;
  final TextInputType? keyboardType;
  final bool autofocus;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;

  const IosFieldRow({
    super.key,
    required this.label,
    required this.controller,
    this.placeholder,
    this.keyboardType,
    this.autofocus = false,
    this.suffix,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 12, 2),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: TextStyle(fontSize: 16, color: IosColors.label(context))),
          ),
          Expanded(
            child: CupertinoTextField(
              controller: controller,
              placeholder: placeholder,
              keyboardType: keyboardType,
              autofocus: autofocus,
              onChanged: onChanged,
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              style: TextStyle(fontSize: 16, color: IosColors.label(context)),
              placeholderStyle: TextStyle(fontSize: 16, color: IosColors.tertiary(context)),
              decoration: const BoxDecoration(),
            ),
          ),
          if (suffix != null) suffix!,
        ],
      ),
    );
  }
}

const numKeyboard = TextInputType.numberWithOptions(decimal: true);

/// نافذة تأكيد iOS
Future<bool> iosConfirm(BuildContext context,
    {required String title, String? message, required String confirm, bool destructive = false}) async {
  final s = AppStrings.of(context);
  final r = await showCupertinoDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => CupertinoTheme(
      data: CupertinoThemeData(brightness: Theme.of(context).brightness),
      child: CupertinoAlertDialog(
        title: Text(title),
        content: message == null ? null : Padding(padding: const EdgeInsets.only(top: 4), child: Text(message)),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('cancel'))),
          CupertinoDialogAction(
            isDefaultAction: !destructive,
            isDestructiveAction: destructive,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirm),
          ),
        ],
      ),
    ),
  );
  return r ?? false;
}

/// نافذة إدخال نص/رقم iOS
Future<String?> iosPrompt(BuildContext context,
    {required String title, String? message, String initial = '', String? placeholder, bool number = false}) async {
  final s = AppStrings.of(context);
  final ctrl = TextEditingController(text: initial);
  final r = await showCupertinoDialog<String>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => CupertinoTheme(
      data: CupertinoThemeData(brightness: Theme.of(context).brightness),
      child: CupertinoAlertDialog(
        title: Text(title),
        content: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            children: [
              if (message != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(message)),
              CupertinoTextField(
                controller: ctrl,
                autofocus: true,
                placeholder: placeholder,
                keyboardType: number ? numKeyboard : TextInputType.text,
                textAlign: number ? TextAlign.center : TextAlign.start,
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx), child: Text(s.t('cancel'))),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(s.t('confirm')),
          ),
        ],
      ),
    ),
  );
  return r;
}

/// اختيار من قائمة (Action Sheet)
Future<T?> iosPick<T>(BuildContext context,
    {required String title, required List<(T, String)> options, T? selected}) {
  final s = AppStrings.of(context);
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (ctx) => CupertinoTheme(
      data: CupertinoThemeData(brightness: Theme.of(context).brightness),
      child: CupertinoActionSheet(
        title: Text(title),
        actions: [
          for (final o in options)
            CupertinoActionSheetAction(
              isDefaultAction: o.$1 == selected,
              onPressed: () => Navigator.pop(ctx, o.$1),
              child: Text(o.$2),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(ctx),
          child: Text(s.t('cancel')),
        ),
      ),
    ),
  );
}

/// حالة فارغة
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  const EmptyState({super.key, required this.icon, required this.title, this.subtitle, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 50, 32, 30),
      child: Column(
        children: [
          Icon(icon, size: 56, color: IosColors.tertiary(context)),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: IosColors.label(context))),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!,
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: IosColors.secondary(context))),
          ],
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(shape: const StadiumBorder()),
              onPressed: onAction,
              icon: const Icon(CupertinoIcons.add),
              label: Text(action!),
            ),
          ],
        ],
      ),
    );
  }
}
