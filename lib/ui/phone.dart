import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

bool get usesCupertino => defaultTargetPlatform == TargetPlatform.iOS;

Route<void> phoneRoute(WidgetBuilder builder, {bool editor = false}) {
  if (usesCupertino) {
    return cupertino.CupertinoPageRoute<void>(
      builder: builder,
      fullscreenDialog: editor,
    );
  }
  return MaterialPageRoute<void>(builder: builder);
}
