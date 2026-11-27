import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';

/// Trasa z przejściem platformy. [settings] (nazwa) pozwala wrócić do niej
/// przez `popUntil` — np. na listę szablonów po przejściu przepływu planu.
Route<T> appRoute<T>(WidgetBuilder builder, {RouteSettings? settings}) =>
    defaultTargetPlatform == TargetPlatform.iOS
        ? CupertinoPageRoute<T>(builder: builder, settings: settings)
        : MaterialPageRoute<T>(builder: builder, settings: settings);
