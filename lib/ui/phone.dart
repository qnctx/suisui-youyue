import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

bool get usesCupertino => defaultTargetPlatform == TargetPlatform.iOS;

Route<T> phoneRoute<T>(WidgetBuilder builder, {bool editor = false}) {
  if (usesCupertino) {
    return cupertino.CupertinoPageRoute<T>(
      builder: builder,
      fullscreenDialog: editor,
    );
  }
  return MaterialPageRoute<T>(builder: builder, fullscreenDialog: editor);
}

class PhoneFormPage extends StatelessWidget {
  const PhoneFormPage({
    super.key,
    required this.title,
    required this.child,
    this.onClose,
  });

  final String title;
  final Widget child;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    if (usesCupertino) {
      return cupertino.CupertinoPageScaffold(
        navigationBar: cupertino.CupertinoNavigationBar(
          middle: Text(title),
          leading: onClose == null
              ? null
              : cupertino.CupertinoButton(
                  padding: EdgeInsets.zero,
                  onPressed: onClose,
                  child: const Text('取消'),
                ),
        ),
        child: SafeArea(
          child: Material(type: MaterialType.transparency, child: child),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: onClose == null ? null : BackButton(onPressed: onClose),
      ),
      body: SafeArea(top: false, child: child),
    );
  }
}

Future<bool> confirmPhone(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final answer = usesCupertino
      ? await cupertino.showCupertinoDialog<bool>(
          context: context,
          builder: (context) => cupertino.CupertinoAlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              cupertino.CupertinoDialogAction(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('保留'),
              ),
              cupertino.CupertinoDialogAction(
                isDestructiveAction: true,
                onPressed: () => Navigator.pop(context, true),
                child: Text(action),
              ),
            ],
          ),
        )
      : await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(message),
            scrollable: true,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('保留'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(action),
              ),
            ],
          ),
        );
  return answer ?? false;
}
