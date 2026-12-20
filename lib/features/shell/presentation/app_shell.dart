import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../subscription/presentation/subscription_lock.dart';
import 'app_header.dart';
import 'app_sidebar.dart';
import 'assistant_sheet.dart';

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPending());
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      results,
    ) {
      if (!results.contains(ConnectivityResult.none)) {
        _syncPending();
      }
    });
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  Future<void> _syncPending() async {
    final service = ref.read(offlineSyncServiceProvider);
    final userId = ref.read(authStateProvider).user?.id;
    if (service == null || userId == null) return;
    final pending = await service.pendingCount(userId);
    if (pending == 0) return;
    try {
      await service.sync(ref.read(repositoryProvider), userId);
      ref.invalidate(pendingOutboxProvider);
      ref.invalidate(productsProvider);
      ref.invalidate(salesProvider);
      ref.invalidate(fiadosProvider);
      ref.invalidate(dashboardProvider);
    } catch (_) {
      // The outbox keeps the entries for the next connectivity event.
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= AppTokens.tabletBreakpoint;
    final isMobile = width < AppTokens.mobileBreakpoint;
    final location = GoRouterState.of(context).matchedLocation;
    final store = ref.watch(storeProvider).valueOrNull;
    final (title, subtitle) = _routeMeta(location, store?.name);

    return SubscriptionGate(
      child: PopScope(
        canPop: location == '/' || location == '/dashboard',
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          final parent = _parentLocation(location);
          if (parent != location) context.go(parent);
        },
        child: Scaffold(
          key: _scaffoldKey,
          drawer: isDesktop
              ? null
              : Drawer(
                  width: AppTokens.sidebarWidth,
                  child: SafeArea(
                    child: AppSidebar(
                      onNavigate: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
          body: Stack(
            children: [
              Positioned.fill(child: _ShellBackground(isDesktop: isDesktop)),
              SafeArea(
                child: isDesktop
                    ? Row(
                        children: [
                          const AppSidebar(),
                          Expanded(
                            child: Column(
                              children: [
                                const AppHeader(),
                                Expanded(child: widget.child),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        children: [
                          AppHeader(
                            showMenu: true,
                            onMenu: () =>
                                _scaffoldKey.currentState?.openDrawer(),
                            title: title,
                            subtitle: subtitle,
                          ),
                          Expanded(child: widget.child),
                        ],
                      ),
              ),
              if (isMobile)
                Positioned(
                  right: 16,
                  bottom: 16,
                  child: SafeArea(
                    child: _AssistantFab(
                      compact: true,
                      onTap: () => showAssistantSheet(context),
                    ),
                  ),
                )
              else
                Positioned(
                  right: 24,
                  bottom: 20,
                  child: _AssistantFab(
                    onTap: () => showAssistantSheet(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _parentLocation(String location) {
    if (location.startsWith('/produtos/')) return '/produtos';
    if (location.startsWith('/repasses/')) return '/repasses';
    if (location.startsWith('/propostas/')) return '/propostas';
    if (location.startsWith('/vendas/')) return '/vendas';
    if (location.startsWith('/fiado/')) return '/fiado';
    if (location.startsWith('/ordem-de-servico/')) {
      return '/ordem-de-servico';
    }
    if (location.startsWith('/garantias/')) return '/garantias';
    if (location.startsWith('/documentos/')) return '/documentos';
    if (location.startsWith('/relatorio/')) return '/relatorio';
    if (location.startsWith('/ferramentas/validador-imei/historico')) {
      return '/ferramentas/validador-imei';
    }
    if (location.startsWith('/anuncios/otimizar/')) {
      return '/anuncios/otimizar';
    }
    if (location.startsWith('/buscas-programadas/')) {
      return '/buscas-programadas';
    }
    if (location.startsWith('/monitoramento/')) return '/monitoramento';
    if (location.startsWith('/cursos/')) return '/cursos';
    if (location.startsWith('/admin/')) return '/admin';
    return '/';
  }

  static (String, String?) _routeMeta(String location, String? storeName) {
    if (location == '/' || location == '/dashboard') {
      return (
        'Visão Geral',
        storeName == null ? 'Boa tarde' : 'Boa tarde, $storeName',
      );
    }
    if (location.startsWith('/produtos')) return ('Produtos', null);
    if (location.startsWith('/propostas')) {
      return (
        'Propostas',
        location == '/propostas' ? 'Trocas e negociações' : null,
      );
    }
    if (location.startsWith('/vendas')) return ('Vendas', null);
    if (location.startsWith('/fiado')) return ('Fiado', null);
    if (location.startsWith('/ordem-de-servico')) {
      return ('Ordem de Serviço', null);
    }
    if (location.startsWith('/garantias')) return ('Garantias', null);
    if (location.startsWith('/documentos')) return ('Documentos', null);
    if (location.startsWith('/relatorio')) return ('Relatório', null);
    if (location.startsWith('/monitoramento/melhores')) {
      return ('Melhores Oportunidades', 'Monitoramento');
    }
    if (location.startsWith('/monitoramento/ultimas')) {
      return ('Últimas Oportunidades', 'Monitoramento');
    }
    if (location.startsWith('/monitoramento')) {
      return ('Visão Geral', 'Monitoramento');
    }
    if (location.startsWith('/buscas-programadas') &&
        location.endsWith('/oportunidades')) {
      return ('Oportunidades', 'Busca programada');
    }
    if (location == '/buscas-programadas/nova') {
      return ('Buscas Programadas', 'Nova busca');
    }
    if (location.startsWith('/buscas-programadas/editar')) {
      return ('Buscas Programadas', 'Editar busca');
    }
    if (location.startsWith('/buscas-programadas')) {
      return ('Buscas Programadas', null);
    }
    if (location.startsWith('/marketplace')) {
      return ('Marketplace', 'Cursos, comunidade e fornecedores');
    }
    if (location == '/repasses') {
      return ('Marketplace de revendedores', 'Oportunidades');
    }
    if (location.startsWith('/repasses/')) {
      return ('Detalhes do produto', 'Marketplace de revendedores');
    }
    if (location.startsWith('/fornecedores')) {
      return ('Fornecedores VIP', 'Curadoria de contatos');
    }
    if (location.startsWith('/ferramentas/validador-imei/historico')) {
      return ('Histórico de consultas', 'Validador de IMEI');
    }
    if (location.startsWith('/ferramentas/validador-imei')) {
      return ('Validador de IMEI', null);
    }
    if (location.startsWith('/calculadora')) return ('Calculadora', null);
    if (location.startsWith('/minha-loja')) return ('Minha loja', null);
    if (location.startsWith('/anuncios/otimizar')) {
      return ('Otimizar anúncio', null);
    }
    if (location.startsWith('/assinatura')) return ('Minha Assinatura', null);
    if (location.startsWith('/configuracoes')) return ('Configurações', null);
    if (location.startsWith('/aparencia')) {
      return ('Personalizar aparência', 'Temas do aplicativo');
    }
    if (location.startsWith('/como-usar')) return ('Como usar', null);
    if (location.startsWith('/termos')) return ('Termos de Serviço', null);
    if (location.startsWith('/politica-de-privacidade')) {
      return ('Privacidade', null);
    }
    if (location.startsWith('/cursos/catalogo')) {
      return ('Catálogo de cursos', 'Academy');
    }
    if (location.startsWith('/cursos/meus')) return ('Meus cursos', 'Academy');
    if (location.startsWith('/cursos/certificados')) {
      return ('Certificados', 'Academy');
    }
    if (location.contains('/player')) return ('Player da aula', 'Academy');
    if (location.endsWith('/checkout')) return ('Checkout', 'Academy');
    if (location.startsWith('/cursos/curso/')) {
      return ('Detalhes do curso', 'Academy');
    }
    if (location == '/cursos') return ('Academy', 'Cursos e certificados');
    if (location.startsWith('/admin/fornecedores')) {
      return ('Fornecedores VIP', 'Administração');
    }
    if (location.startsWith('/admin/cupons')) {
      return ('Gerenciador de Cupons', 'Cupons e acesso temporário');
    }
    if (location.startsWith('/admin/cursos')) {
      return ('Administração de Cursos', 'Academy');
    }
    if (location.startsWith('/admin')) return ('Administração', null);
    return ('HALMEX', null);
  }
}

class _ShellBackground extends StatelessWidget {
  const _ShellBackground({required this.isDesktop});

  final bool isDesktop;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: palette.backgroundGradient),
      child: Stack(
        children: [
          Positioned(
            top: -160,
            right: -80,
            child: Container(
              width: 420,
              height: 420,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.primary.withValues(
                      alpha: palette.isDark ? 0.10 : 0.08,
                    ),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -220,
            left: -120,
            child: Container(
              width: 520,
              height: 520,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.primary.withValues(
                      alpha: palette.isDark ? 0.05 : 0.04,
                    ),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AssistantFab extends StatelessWidget {
  const _AssistantFab({required this.onTap, this.compact = false});

  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Abrir assistente de negociação',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 14 : 18,
              vertical: compact ? 10 : 12,
            ),
            decoration: BoxDecoration(
              color: context.palette.surfaceElevated.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              boxShadow: [
                BoxShadow(
                  color: context.palette.shadow.withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      LucideIcons.bot,
                      size: 18,
                      color: context.palette.primary,
                    ),
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: context.palette.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!compact) ...[
                  const SizedBox(width: 10),
                  const Text(
                    'Assistente de negociação',
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
