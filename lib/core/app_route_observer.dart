import 'package:flutter/widgets.dart';

/// The app navigator's route observer (`MaterialApp.navigatorObservers`).
/// A home screen subscribes as [RouteAware] so `didPopNext` tells it when the
/// person comes back to it from any screen above (owner 2026-11-26: a list
/// kept since yesterday was shown as today's after backing out to home).
final RouteObserver<ModalRoute<void>> appRouteObserver =
    RouteObserver<ModalRoute<void>>();
