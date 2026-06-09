import 'package:flutter/material.dart';

/// Lets SnackBars show after routes swap (e.g. signup → auth gate before Firestore finishes).
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
