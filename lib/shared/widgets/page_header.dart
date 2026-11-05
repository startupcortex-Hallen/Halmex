import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import 'responsive.dart';

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.breadcrumb,
  });

  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? breadcrumb;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (Responsive.isMobile(context)) {
      final hasActions = actions != null && actions!.isNotEmpty;
      if (!hasActions && breadcrumb == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (breadcrumb != null) ...[
            breadcrumb!,
            const SizedBox(height: AppTokens.space2),
          ],
          if (hasActions)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: actions!
                  .map(
                    (action) => Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.space2),
                      child: action,
                    ),
                  )
                  .toList(),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (breadcrumb != null) ...[
          breadcrumb!,
          const SizedBox(height: AppTokens.space2),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: textTheme.displaySmall),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle!,
                      style: textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (actions != null) ...[
              const SizedBox(width: AppTokens.space4),
              Wrap(
                spacing: AppTokens.space2,
                runSpacing: AppTokens.space2,
                alignment: WrapAlignment.end,
                children: actions!,
              ),
            ],
          ],
        ),
      ],
    );
  }
}
