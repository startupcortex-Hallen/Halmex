import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/providers/coupon_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/status_badge.dart';
import 'pix_dialog.dart';
import 'user_menu.dart';

class AppSidebar extends ConsumerWidget {
  const AppSidebar({super.key, this.onNavigate});

  final VoidCallback? onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).matchedLocation;
    final user = ref.watch(authStateProvider).user;
    final store = ref.watch(storeProvider).valueOrNull;
    final couponAdmin =
        ref.watch(couponAdminStatusProvider).valueOrNull ?? false;

    return Container(
      width: AppTokens.sidebarWidth,
      decoration: BoxDecoration(
        color: context.palette.surfaceAlt,
        border: Border(right: BorderSide(color: context.palette.border)),
      ),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AppLogo(height: 34),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
              children: [
                const _Section(title: 'Meu negócio'),
                _NavItem(
                  icon: LucideIcons.layoutDashboard,
                  label: 'Visão Geral',
                  path: '/',
                  active: location == '/' || location == '/dashboard',
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.package,
                  label: 'Produtos',
                  path: '/produtos',
                  active: _active(location, '/produtos'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.repeat2,
                  label: 'Propostas',
                  path: '/propostas',
                  active: _active(location, '/propostas'),
                  badge: 'NOVO',
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.shoppingCart,
                  label: 'Vendas',
                  path: '/vendas',
                  active: _active(location, '/vendas'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.wrench,
                  label: 'Ordem de Serviço',
                  path: '/ordem-de-servico',
                  active: _active(location, '/ordem-de-servico'),
                  badge: 'NOVO',
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.shield,
                  label: 'Garantias',
                  path: '/garantias',
                  active: _active(location, '/garantias'),
                  badge: 'NOVO',
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.coins,
                  label: 'Fiado',
                  path: '/fiado',
                  active: _active(location, '/fiado'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.fileText,
                  label: 'Documentos',
                  path: '/documentos',
                  active: _active(location, '/documentos'),
                  badge: 'NOVO',
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.barChart3,
                  label: 'Relatório',
                  path: '/relatorio',
                  active: _active(location, '/relatorio'),
                  onNavigate: onNavigate,
                ),
                const _Section(title: 'Cursos'),
                _NavItem(
                  icon: LucideIcons.graduationCap,
                  label: 'Academy',
                  path: '/cursos',
                  active: location == '/cursos',
                  badge: 'NOVO',
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.bookOpen,
                  label: 'Catálogo',
                  path: '/cursos/catalogo',
                  active: _active(location, '/cursos/catalogo'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.playCircle,
                  label: 'Meus cursos',
                  path: '/cursos/meus',
                  active: _active(location, '/cursos/meus'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.award,
                  label: 'Certificados',
                  path: '/cursos/certificados',
                  active: _active(location, '/cursos/certificados'),
                  onNavigate: onNavigate,
                ),
                const _Section(title: 'Marketplace'),
                _NavItem(
                  icon: LucideIcons.store,
                  label: 'Marketplace',
                  path: '/marketplace',
                  active: _active(location, '/marketplace'),
                  badge: 'NOVO',
                  onNavigate: onNavigate,
                ),
                const _Section(title: 'Ferramentas'),
                _NavAction(
                  icon: LucideIcons.qrCode,
                  label: 'Gerar QR Code PIX',
                  onTap: () {
                    onNavigate?.call();
                    showPixDialog(context, ref);
                  },
                ),
                _NavItem(
                  icon: LucideIcons.smartphone,
                  label: 'Validador de IMEI',
                  path: '/ferramentas/validador-imei',
                  active: _active(location, '/ferramentas/validador-imei'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.store,
                  label: 'Minha loja',
                  path: '/minha-loja',
                  active: _active(location, '/minha-loja'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.calculator,
                  label: 'Calculadora',
                  path: '/calculadora',
                  active: _active(location, '/calculadora'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.wand2,
                  label: 'Otimizador de anúncios',
                  path: '/anuncios/otimizar',
                  active: _active(location, '/anuncios/otimizar'),
                  onNavigate: onNavigate,
                ),
                const _Section(title: 'Oportunidades'),
                _NavItem(
                  icon: LucideIcons.radar,
                  label: 'Visão Geral',
                  path: '/monitoramento',
                  active: location == '/monitoramento',
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.sparkles,
                  label: 'Melhores oportunidades',
                  path: '/monitoramento/melhores-oportunidades',
                  active: _active(
                    location,
                    '/monitoramento/melhores-oportunidades',
                  ),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.search,
                  label: 'Buscas Programadas',
                  path: '/buscas-programadas',
                  active: _active(location, '/buscas-programadas'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.arrowLeftRight,
                  label: 'Revendedores',
                  path: '/repasses',
                  active: _active(location, '/repasses'),
                  badge: 'NOVO',
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.users,
                  label: 'Fornecedores VIP',
                  path: '/fornecedores',
                  active: _active(location, '/fornecedores'),
                  badge: 'NOVO',
                  onNavigate: onNavigate,
                ),
                if (couponAdmin) ...[
                  const _Section(title: 'Cupons'),
                  _NavItem(
                    icon: LucideIcons.gift,
                    label: 'Gerenciador de Cupons',
                    path: '/admin/cupons',
                    active: _active(location, '/admin/cupons'),
                    onNavigate: onNavigate,
                  ),
                ],
                const _Section(title: 'Configurações'),
                _NavItem(
                  icon: LucideIcons.palette,
                  label: 'Personalizar aparência',
                  path: '/aparencia',
                  active: _active(location, '/aparencia'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.settings,
                  label: 'Configurações',
                  path: '/configuracoes',
                  active: _active(location, '/configuracoes'),
                  onNavigate: onNavigate,
                ),
                _NavItem(
                  icon: LucideIcons.creditCard,
                  label: 'Assinatura',
                  path: '/assinatura',
                  active: _active(location, '/assinatura'),
                  onNavigate: onNavigate,
                ),
                if (user?.isPlatformAdmin == true) ...[
                  const _Section(title: 'Administração'),
                  _NavItem(
                    icon: LucideIcons.shieldCheck,
                    label: 'Painel admin',
                    path: '/admin',
                    active: location == '/admin',
                    onNavigate: onNavigate,
                  ),
                  _NavItem(
                    icon: LucideIcons.listVideo,
                    label: 'Administrar cursos',
                    path: '/admin/cursos',
                    active: _active(location, '/admin/cursos'),
                    onNavigate: onNavigate,
                  ),
                  _NavItem(
                    icon: LucideIcons.users,
                    label: 'Administrar fornecedores',
                    path: '/admin/fornecedores',
                    active: _active(location, '/admin/fornecedores'),
                    onNavigate: onNavigate,
                  ),
                ],
                const _Section(title: 'Ajuda'),
                _NavItem(
                  icon: LucideIcons.helpCircle,
                  label: 'Como usar',
                  path: '/como-usar',
                  active: _active(location, '/como-usar'),
                  onNavigate: onNavigate,
                ),
                if (AppConfig.groupWhatsApp.isNotEmpty)
                  _NavExternal(
                    icon: LucideIcons.messageCircle,
                    label: 'Grupo WhatsApp',
                    url: AppConfig.groupWhatsApp,
                  ),
                if (AppConfig.referralWhatsApp.isNotEmpty)
                  _NavExternal(
                    icon: LucideIcons.users,
                    label: 'Seja sócio',
                    url: AppConfig.referralWhatsApp,
                  ),
              ],
            ),
          ),
          _ProfileFooter(
            name: user?.name ?? 'Minha loja',
            plan: store?.planName ?? 'Plano Avançado',
            onTap: () {
              onNavigate?.call();
              showUserMenu(context, ref);
            },
          ),
        ],
      ),
    );
  }

  static bool _active(String location, String path) {
    return location == path || location.startsWith('$path/');
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 20, 10, 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontFamily: 'Sora',
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.5,
          color: Theme.of(
            context,
          ).colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.path,
    required this.active,
    this.badge,
    this.onNavigate,
  });

  final IconData icon;
  final String label;
  final String path;
  final bool active;
  final String? badge;
  final VoidCallback? onNavigate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(
        selected: active,
        button: true,
        label: label,
        child: Material(
          color: active ? context.palette.primarySoft : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            onTap: () {
              onNavigate?.call();
              context.go(path);
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: AppTokens.touchMin),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 19,
                    color: active
                        ? context.palette.primary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active
                            ? context.palette.primary
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (badge != null) NewBadge(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavAction extends StatelessWidget {
  const _NavAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTokens.touchMin),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavExternal extends StatelessWidget {
  const _NavExternal({
    required this.icon,
    required this.label,
    required this.url,
  });

  final IconData icon;
  final String label;
  final String url;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          onTap: () async {
            final uri = Uri.tryParse(url);
            if (uri != null) {
              await launchUrl(uri, mode: LaunchMode.externalApplication);
            }
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTokens.touchMin),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileFooter extends StatelessWidget {
  const _ProfileFooter({
    required this.name,
    required this.plan,
    required this.onTap,
  });

  final String name;
  final String plan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.palette.border)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: context.palette.primarySoft,
                  child: Text(
                    Formatters.initials(name),
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: context.palette.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        plan,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Sora',
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: context.palette.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  LucideIcons.chevronUp,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
