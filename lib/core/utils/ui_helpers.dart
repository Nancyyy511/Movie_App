import 'package:flutter/material.dart';

/// Shows a short floating message at the bottom of the screen.
///
/// Used for actions that need a backend we haven't built yet
/// (Google sign-in, password reset, streaming...), so the button still
/// gives the user clear feedback instead of doing nothing.
void showAppMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
