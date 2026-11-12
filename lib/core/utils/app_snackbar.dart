import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

class AppSnackbar {
  const AppSnackbar._();

  static void success(BuildContext context, String message) =>
      _show(context, message, context.palette.success);

  static void error(BuildContext context, String message) =>
      _show(context, message, context.palette.danger);

  static void info(BuildContext context, String message) =>
      _show(context, message, context.palette.info);

  static void _show(BuildContext context, String message, Color accent) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
        ),
      );
  }
}
