import 'package:flutter/cupertino.dart';

import '../data/db.dart';

/// يحمّل بيانات من قاعدة البيانات ويعيد تحميلها تلقائياً عند أي تغيير
/// (يحتفظ بآخر بيانات أثناء إعادة التحميل لتجنب الوميض)
class DbBuilder<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;
  final Widget? loading;

  const DbBuilder({super.key, required this.load, required this.builder, this.loading});

  @override
  State<DbBuilder<T>> createState() => _DbBuilderState<T>();
}

class _DbBuilderState<T> extends State<DbBuilder<T>> {
  late T _data;
  bool _loaded = false;
  Object? _error;
  int _token = 0;

  @override
  void initState() {
    super.initState();
    DataBus.instance.addListener(_reload);
    _reload();
  }

  @override
  void didUpdateWidget(covariant DbBuilder<T> old) {
    super.didUpdateWidget(old);
    _reload();
  }

  @override
  void dispose() {
    DataBus.instance.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final my = ++_token;
    try {
      final d = await widget.load();
      if (!mounted || my != _token) return;
      setState(() {
        _data = d;
        _loaded = true;
        _error = null;
      });
    } catch (e) {
      if (!mounted || my != _token) return;
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      if (_error != null) {
        return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('$_error')));
      }
      return widget.loading ?? const Center(child: CupertinoActivityIndicator());
    }
    return widget.builder(context, _data);
  }
}
