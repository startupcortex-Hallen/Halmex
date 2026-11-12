import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import 'notifications_panel.dart';
import 'user_menu.dart';

class AppHeader extends ConsumerWidget {
  const AppHeader({
    super.key,
    this.showMenu = false,
    this.onMenu,
    this.title,
    this.subtitle,
  });

  final bool showMenu;
  final VoidCallback? onMenu;
  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider).valueOrNull ?? [];
    final unread = notifications.where((e) => !e.read).length;
    final user = ref.watch(authStateProvider).user;
    final pending = ref.watch(pendingOutboxProvider).valueOrNull ?? 0;

    return Container(
      height: showMenu ? 64 : 52,
      padding: EdgeInsets.symmetric(
        horizontal: showMenu ? AppTokens.pagePaddingMobile : AppTokens.pagePaddingDesktop,
      ),
      child: Row(
        children: [
          if (showMenu) ...[
            IconButton(
              tooltip: 'Abrir menu',
              onPressed: onMenu,
              icon: const Icon(LucideIcons.menu, size: 22),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title ?? 'Visão Geral',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 10,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ] else
            const Spacer(),
          if (!showMenu)
            TextButton.icon(
              onPressed: () => showUserMenu(context, ref),
              icon: CircleAvatar(
                radius: 14,
                backgroundColor: context.palette.primarySoft,
                child: Text(
                  (user?.name ?? 'L').characters.first.toUpperCase(),
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: context.palette.primary,
                  ),
                ),
              ),
              label: Text(
                user?.name ?? 'Minha loja',
                style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          if (pending > 0) ...[
            IconButton(
              tooltip: '$pending alteração(ões) pendente(s)',
              onPressed: () async {
                final service = ref.read(offlineSyncServiceProvider);
                final userId = user?.id;
                if (service == null || userId == null) return;
                await service.sync(ref.read(repositoryProvider), userId);
                ref.invalidate(pendingOutboxProvider);
                ref.invalidate(productsProvider);
                ref.invalidate(salesProvider);
                ref.invalidate(fiadosProvider);
                ref.invalidate(dashboardProvider);
              },
              icon: Badge(
                label: Text('$pending'),
                child: const Icon(LucideIcons.refreshCw, size: 18),
              ),
            ),
          ],
          const SizedBox(width: 4),
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                tooltip: 'Notificações',
                onPressed: () => showNotificationsPanel(context, ref),
                icon: const Icon(LucideIcons.bell, size: 20),
              ),
              if (unread > 0)
                Positioned(
                  right: 9,
                  top: 8,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: context.palette.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
