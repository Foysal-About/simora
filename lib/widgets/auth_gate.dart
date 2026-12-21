import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/auth/login_screen.dart';
import '../state/auth_controller.dart';
import 'common.dart';

/// Ensures a signed-in user, showing the login screen if needed.
/// Returns true when the user is signed in afterwards.
Future<bool> ensureSignedIn(BuildContext context) async {
  if (context.read<AuthController>().isSignedIn) return true;
  await push(context, const LoginScreen());
  return context.mounted && context.read<AuthController>().isSignedIn;
}
