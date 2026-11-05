import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

class PageScaffold extends StatelessWidget {
  const PageScaffold({
    super.key,
    required this.child,
    this.scrollable = true,
    this.padding,
    this.maxWidth = AppTokens.contentMaxWidth,
  });

  final Widget child;
  final bool scrollable;
  final EdgeInsetsGeometry? padding;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final effectivePadding = padding ?? AppTokens.pagePadding(context);
    final content = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Padding(
        padding: effectivePadding,
        child: child,
      ),
    );

    if (!scrollable) {
      return Center(child: content);
    }

    return SingleChildScrollView(
      padding: EdgeInsets.zero,
      child: Center(child: content),
    );
  }
}
