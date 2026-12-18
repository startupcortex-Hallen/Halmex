import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/confirm_dialog.dart';

Future<void> showUserMenu(BuildContext context, WidgetRef ref) async {
  final user = ref.read(authStateProvider).user;
  final store = ref.read(storeProvider).valueOrNull;

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: sheetContext.palette.primarySoft,
                      child: Text(
                        Formatters.initials(user?.name ?? 'Loja'),
                        style: TextStyle(
                          fontFamily: 'Sora',
                          fontWeight: FontWeight.w800,
                          color: sheetContext.palette.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? 'Minha loja',
                            style: Theme.of(sheetContext).textTheme.titleMedium,
                          ),
                          Text(
                            user?.email ?? '',
                            style: Theme.of(sheetContext).textTheme.bodySmall,
                          ),
                          if (store != null)
                            Text(
                              '${store.planName} · ${store.name}',
                              style: TextStyle(
                                fontFamily: 'Sora',
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: sheetContext.palette.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                _MenuTile(
                  icon: LucideIcons.settings,
                  label: 'Configurações',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.go('/configuracoes');
                  },
                ),
                _MenuTile(
                  icon: LucideIcons.creditCard,
                  label: 'Minha assinatura',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.go('/assinatura');
                  },
                ),
                _MenuTile(
                  icon: LucideIcons.helpCircle,
                  label: 'Como usar',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.go('/como-usar');
                  },
                ),
                _MenuTile(
                  icon: LucideIcons.fileText,
                  label: 'Termos de uso',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.go('/termos');
                  },
                ),
                _MenuTile(
                  icon: LucideIcons.shield,
                  label: 'Privacidade',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    context.go('/politica-de-privacidade');
                  },
                ),
                const Divider(),
                _MenuTile(
                  icon: LucideIcons.logOut,
                  label: 'Sair da conta',
                  danger: true,
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    final confirmed = await ConfirmDialog.show(
                      context,
                      title: 'Sair da conta?',
                      message:
                          'Você precisará entrar novamente para acessar sua loja.',
                      confirmLabel: 'Sair',
                      destructive: true,
                    );
                    if (!confirmed || !context.mounted) return;
                    await ref.read(authControllerProvider.notifier).signOut();
                    if (context.mounted) context.go('/sign-in');
                  },
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger
        ? context.palette.danger
        : Theme.of(context).colorScheme.onSurface;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minLeadingWidth: 22,
      leading: Icon(icon, size: 19, color: color),
      title: Text(
        label,
        style: TextStyle(
          fontFamily: 'Sora',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
      trailing: danger
          ? null
          : Icon(
              LucideIcons.chevronRight,
              size: 16,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      ),
    );
  }
}
