import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/admin_models.dart';
import '../../../core/models/plan.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/csv_export.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/filter_pill.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/responsive.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/stat_card.dart';
import '../../../shared/widgets/status_badge.dart';

class AdminPage extends ConsumerStatefulWidget {
  const AdminPage({super.key});

  @override
  ConsumerState<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends ConsumerState<AdminPage> {
  int _tab = 0;

  static const _tabs = [
    'Visão geral',
    'Usuários',
    'Lojas',
    'Planos',
    'Assinaturas',
    'Pagamentos',
    'Uso e cotas',
    'Webhooks',
    'Auditoria',
    'Integrações',
    'Configurações',
  ];

  bool _isAdmin() => ref.read(authStateProvider).user?.isPlatformAdmin == true;

  void _refresh() {
    ref.invalidate(adminOverviewProvider);
    ref.invalidate(adminUsersProvider);
    ref.invalidate(adminStoresProvider);
    ref.invalidate(adminPlansProvider);
    ref.invalidate(adminSubscriptionsProvider);
    ref.invalidate(adminPaymentsProvider);
    ref.invalidate(adminUsageProvider);
    ref.invalidate(adminAuditProvider);
    ref.invalidate(adminSettingsProvider);
    ref.invalidate(adminWebhooksProvider);
    ref.invalidate(adminIntegrationsProvider);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAdmin()) {
      return PageScaffold(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PageHeader(title: 'Administração'),
            const SizedBox(height: AppTokens.space5),
            AppCard(
              child: EmptyState(
                icon: LucideIcons.lock,
                title: 'Acesso restrito',
                message:
                    'Esta área é exclusiva para administradores da plataforma.',
                actionLabel: 'Voltar ao início',
                onAction: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      );
    }
    if (ref.watch(adminRepositoryProvider) == null) {
      return PageScaffold(
        child: AppCard(
          child: Text(
            'O modo admin exige conexão real com o Supabase. Configure SUPABASE_ANON_KEY e APP_ENV=prod.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Administração',
            subtitle: 'Gestão da plataforma',
            actions: [
              OutlinedButton.icon(
                onPressed: _refresh,
                icon: const Icon(LucideIcons.refreshCw, size: 16),
                label: const Text('Atualizar'),
              ),
              FilledButton.icon(
                onPressed: () => context.go('/admin/fornecedores'),
                icon: const Icon(LucideIcons.users, size: 16),
                label: const Text('Fornecedores VIP'),
              ),
              FilledButton.icon(
                onPressed: () => context.go('/admin/cursos'),
                icon: const Icon(LucideIcons.graduationCap, size: 16),
                label: const Text('Academia'),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _tabs.asMap().entries.map((entry) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterPill(
                    label: entry.value,
                    selected: _tab == entry.key,
                    onTap: () => setState(() => _tab = entry.key),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: AppTokens.space4),
          switch (_tab) {
            0 => _AdminOverviewTab(onTab: (tab) => setState(() => _tab = tab)),
            1 => const _AdminUsersTab(),
            2 => const _AdminStoresTab(),
            3 => const _AdminPlansTab(),
            4 => const _AdminSubscriptionsTab(),
            5 => const _AdminPaymentsTab(),
            6 => const _AdminUsageTab(),
            7 => const _AdminRadarTab(),
            8 => const _AdminMarketplaceTab(),
            9 => const _AdminReferralsTab(),
            10 => const _AdminNotificationsTab(),
            11 => const _AdminWebhooksTab(),
            12 => const _AdminAuditTab(),
            13 => const _AdminIntegrationsTab(),
            _ => const _AdminSettingsTab(),
          },
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Overview
// ---------------------------------------------------------------------------

class _AdminOverviewTab extends ConsumerWidget {
  const _AdminOverviewTab({required this.onTab});

  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isMobile = Responsive.isMobile(context);
    return ref
        .watch(adminOverviewProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) =>
              _AdminError('Erro ao carregar visão geral: $error'),
          data: (data) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ResponsiveGrid(
                mobile: 2,
                tablet: 2,
                desktop: 4,
                children: [
                  StatCard(
                    label: 'Usuários',
                    value: '${data.users}',
                    footer: '${data.stores} lojas',
                    icon: LucideIcons.users,
                    compact: isMobile,
                  ),
                  StatCard(
                    label: 'Assinaturas ativas',
                    value: '${data.activeSubscriptions}',
                    footer: '${data.trialingSubscriptions} em trial',
                    icon: LucideIcons.creditCard,
                    valueColor: context.palette.primary,
                    compact: isMobile,
                  ),
                  StatCard(
                    label: 'MRR',
                    value: Formatters.currency(data.mrrCents),
                    footer:
                        'Receita 30d: ${Formatters.currency(data.revenue30dCents)}',
                    icon: LucideIcons.trendingUp,
                    compact: isMobile,
                  ),
                  StatCard(
                    label: 'Inadimplentes',
                    value: '${data.pastDueSubscriptions}',
                    footer: '${data.canceledSubscriptions} canceladas',
                    icon: LucideIcons.alertTriangle,
                    valueColor: data.pastDueSubscriptions > 0
                        ? context.palette.danger
                        : null,
                    compact: isMobile,
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space4),
              ResponsiveGrid(
                mobile: 2,
                tablet: 2,
                desktop: 4,
                children: [
                  StatCard(
                    label: 'Novas lojas (30d)',
                    value: '${data.newStores30d}',
                    footer: 'Crescimento recente',
                    icon: LucideIcons.store,
                    compact: isMobile,
                  ),
                  StatCard(
                    label: 'Fiado em aberto',
                    value: Formatters.currency(data.openFiadoCents),
                    footer: 'Todas as lojas',
                    icon: LucideIcons.coins,
                    compact: isMobile,
                  ),
                  StatCard(
                    label: 'Oportunidades',
                    value: '${data.opportunities}',
                    footer: '${data.searches} buscas',
                    icon: LucideIcons.radar,
                    compact: isMobile,
                  ),
                  StatCard(
                    label: 'Webhooks com erro',
                    value: '${data.failedWebhooks}',
                    footer: 'IA usada: ${data.aiUsed}',
                    icon: LucideIcons.webhook,
                    valueColor: data.failedWebhooks > 0
                        ? context.palette.danger
                        : null,
                    compact: isMobile,
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(label: 'Ações rápidas', icon: LucideIcons.zap),
              const SizedBox(height: AppTokens.space2),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => onTab(1),
                    icon: const Icon(LucideIcons.users, size: 16),
                    label: const Text('Usuários'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => onTab(2),
                    icon: const Icon(LucideIcons.store, size: 16),
                    label: const Text('Lojas'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => onTab(4),
                    icon: const Icon(LucideIcons.creditCard, size: 16),
                    label: const Text('Assinaturas'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => onTab(5),
                    icon: const Icon(LucideIcons.wallet, size: 16),
                    label: const Text('Pagamentos'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => onTab(12),
                    icon: const Icon(LucideIcons.scrollText, size: 16),
                    label: const Text('Auditoria'),
                  ),
                ],
              ),
            ],
          ),
        );
  }
}

// ---------------------------------------------------------------------------
// Users
// ---------------------------------------------------------------------------

class _AdminUsersTab extends ConsumerStatefulWidget {
  const _AdminUsersTab();

  @override
  ConsumerState<_AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends ConsumerState<_AdminUsersTab> {
  String _search = '';
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(adminUsersProvider);
    return usersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _AdminError('Erro ao carregar usuários: $error'),
      data: (users) {
        final normalized = _search.trim().toLowerCase();
        final filtered = users.where((user) {
          final matchesSearch =
              normalized.isEmpty ||
              user.name.toLowerCase().contains(normalized) ||
              user.email.toLowerCase().contains(normalized) ||
              (user.phone ?? '').toLowerCase().contains(normalized);
          final matchesFilter = switch (_filter) {
            'admin' => user.isPlatformAdmin,
            'user' => !user.isPlatformAdmin,
            'banned' => user.isBanned,
            _ => true,
          };
          return matchesSearch && matchesFilter;
        }).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AdminToolbar(
              searchHint: 'Buscar nome, e-mail ou telefone...',
              onSearch: (value) => setState(() => _search = value),
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _AdminCsvButton(
                    filename: 'usuarios.csv',
                    rows: [
                      [
                        'id',
                        'nome',
                        'email',
                        'telefone',
                        'papel',
                        'admin',
                        'banido',
                        'lojas',
                      ],
                      ...filtered.map(
                        (user) => [
                          user.id,
                          user.name,
                          user.email,
                          user.phone ?? '',
                          user.role,
                          user.isPlatformAdmin,
                          user.isBanned,
                          user.stores.map((store) => store.name).join(' | '),
                        ],
                      ),
                    ],
                  ),
                  GradientButton(
                    label: 'Novo usuário',
                    icon: LucideIcons.userPlus,
                    onPressed: () => showAdminUserDialog(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space3),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterPill(
                  label: 'Todos',
                  selected: _filter == 'all',
                  onTap: () => setState(() => _filter = 'all'),
                ),
                FilterPill(
                  label: 'Admins',
                  selected: _filter == 'admin',
                  onTap: () => setState(() => _filter = 'admin'),
                ),
                FilterPill(
                  label: 'Lojistas',
                  selected: _filter == 'user',
                  onTap: () => setState(() => _filter = 'user'),
                ),
                FilterPill(
                  label: 'Banidos',
                  selected: _filter == 'banned',
                  onTap: () => setState(() => _filter = 'banned'),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space3),
            if (filtered.isEmpty)
              AppCard(
                child: EmptyState(
                  icon: LucideIcons.users,
                  title: 'Nenhum usuário encontrado',
                  message: 'Ajuste a busca ou crie um novo usuário.',
                  actionLabel: 'Novo usuário',
                  onAction: () => showAdminUserDialog(context, ref),
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: filtered
                      .map(
                        (user) => ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: user.isPlatformAdmin
                                ? context.palette.primarySoft
                                : null,
                            child: Text(
                              Formatters.initials(
                                user.name.isEmpty ? user.email : user.name,
                              ),
                            ),
                          ),
                          title: Text(
                            user.name.isEmpty ? user.email : user.name,
                          ),
                          subtitle: Text(
                            '${user.email} · ${user.role} · ${user.stores.length} loja(s)'
                            '${user.lastSignInAt == null ? '' : ' · último acesso ${Formatters.dateTime(user.lastSignInAt!)}'}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (user.isPlatformAdmin)
                                const StatusBadge(
                                  label: 'Admin',
                                  tone: BadgeTone.success,
                                  compact: true,
                                ),
                              if (user.isBanned)
                                const Padding(
                                  padding: EdgeInsets.only(left: 4),
                                  child: StatusBadge(
                                    label: 'Banido',
                                    tone: BadgeTone.danger,
                                    compact: true,
                                  ),
                                ),
                              PopupMenuButton<String>(
                                tooltip: 'Ações do usuário',
                                onSelected: (value) => handleAdminUserAction(
                                  context,
                                  ref,
                                  user,
                                  value,
                                ),
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Editar'),
                                  ),
                                  PopupMenuItem(
                                    value: 'toggle_admin',
                                    child: Text(
                                      user.isPlatformAdmin
                                          ? 'Remover admin'
                                          : 'Promover a admin',
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'reset',
                                    child: Text('Gerar link de senha'),
                                  ),
                                  PopupMenuItem(
                                    value: 'ban',
                                    child: Text(
                                      user.isBanned ? 'Desbanir' : 'Banir',
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Excluir'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          onTap: () =>
                              showAdminUserDialog(context, ref, user: user),
                        ),
                      )
                      .toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}

Future<void> showAdminUserDialog(
  BuildContext context,
  WidgetRef ref, {
  AdminUser? user,
}) async {
  final nameController = TextEditingController(text: user?.name ?? '');
  final emailController = TextEditingController(text: user?.email ?? '');
  final phoneController = TextEditingController(text: user?.phone ?? '');
  final passwordController = TextEditingController();
  final storeController = TextEditingController();
  var role = user?.role ?? 'owner';
  var isAdmin = user?.isPlatformAdmin ?? false;
  var banned = user?.isBanned ?? false;

  final result = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(user == null ? 'Novo usuário' : 'Editar usuário'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Nome *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'E-mail *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Telefone'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: user == null
                        ? 'Senha *'
                        : 'Nova senha (opcional)',
                    helperText: 'Mínimo de 6 caracteres',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Papel'),
                  items: const [
                    DropdownMenuItem(value: 'owner', child: Text('Owner')),
                    DropdownMenuItem(value: 'manager', child: Text('Manager')),
                    DropdownMenuItem(value: 'seller', child: Text('Seller')),
                    DropdownMenuItem(value: 'finance', child: Text('Finance')),
                  ],
                  onChanged: (value) =>
                      setDialogState(() => role = value ?? role),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Administrador da plataforma'),
                  value: isAdmin,
                  onChanged: (value) => setDialogState(() => isAdmin = value),
                ),
                if (user == null) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: storeController,
                    decoration: const InputDecoration(
                      labelText: 'Criar loja (opcional)',
                      hintText: 'Nome da primeira loja',
                    ),
                  ),
                ] else
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Usuário banido'),
                    value: banned,
                    onChanged: (value) => setDialogState(() => banned = value),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(user == null ? 'Criar' : 'Salvar'),
          ),
        ],
      ),
    ),
  );

  if (result == true) {
    final repo = ref.read(adminRepositoryProvider);
    if (repo == null) return;
    try {
      if (user == null) {
        if (nameController.text.trim().isEmpty ||
            !emailController.text.contains('@') ||
            passwordController.text.length < 6) {
          if (context.mounted) {
            AppSnackbar.error(
              context,
              'Preencha nome, e-mail válido e senha com 6+ caracteres.',
            );
          }
        } else {
          await repo.createUser(
            name: nameController.text.trim(),
            email: emailController.text.trim(),
            password: passwordController.text,
            role: role,
            phone: phoneController.text.trim().isEmpty
                ? null
                : phoneController.text.trim(),
            isPlatformAdmin: isAdmin,
            storeName: storeController.text.trim().isEmpty
                ? null
                : storeController.text.trim(),
          );
          ref.invalidate(adminUsersProvider);
          ref.invalidate(adminStoresProvider);
          ref.invalidate(adminOverviewProvider);
          if (context.mounted) AppSnackbar.success(context, 'Usuário criado.');
        }
      } else {
        await repo.updateUser(
          userId: user.id,
          name: nameController.text.trim(),
          email: emailController.text.trim(),
          phone: phoneController.text.trim(),
          password: passwordController.text,
          role: role,
          isPlatformAdmin: isAdmin,
          banned: banned,
        );
        ref.invalidate(adminUsersProvider);
        ref.invalidate(adminOverviewProvider);
        if (context.mounted) {
          AppSnackbar.success(context, 'Usuário atualizado.');
        }
      }
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
    }
  }
  nameController.dispose();
  emailController.dispose();
  phoneController.dispose();
  passwordController.dispose();
  storeController.dispose();
}

Future<void> handleAdminUserAction(
  BuildContext context,
  WidgetRef ref,
  AdminUser user,
  String action,
) async {
  final repo = ref.read(adminRepositoryProvider);
  if (repo == null) return;
  try {
    switch (action) {
      case 'edit':
        await showAdminUserDialog(context, ref, user: user);
      case 'toggle_admin':
        await repo.updateUser(
          userId: user.id,
          isPlatformAdmin: !user.isPlatformAdmin,
        );
        ref.invalidate(adminUsersProvider);
        ref.invalidate(adminOverviewProvider);
      case 'reset':
        final link = await repo.generatePasswordLink(user.email);
        if (context.mounted && link != null) {
          await showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Link de redefinição'),
              content: SelectableText(link),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Fechar'),
                ),
              ],
            ),
          );
        }
      case 'ban':
        await repo.updateUser(userId: user.id, banned: !user.isBanned);
        ref.invalidate(adminUsersProvider);
      case 'delete':
        final confirmed = await ConfirmDialog.show(
          context,
          title: 'Excluir usuário?',
          message:
              'A conta de ${user.email} e os dados vinculados serão removidos. Esta ação não pode ser desfeita.',
          confirmLabel: 'Excluir',
          destructive: true,
        );
        if (!confirmed) return;
        await repo.deleteUser(user.id);
        ref.invalidate(adminUsersProvider);
        ref.invalidate(adminStoresProvider);
        ref.invalidate(adminOverviewProvider);
        if (context.mounted) AppSnackbar.success(context, 'Usuário excluído.');
    }
  } catch (error) {
    if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
  }
}

// ---------------------------------------------------------------------------
// Stores
// ---------------------------------------------------------------------------

class _AdminStoresTab extends ConsumerStatefulWidget {
  const _AdminStoresTab();

  @override
  ConsumerState<_AdminStoresTab> createState() => _AdminStoresTabState();
}

class _AdminStoresTabState extends ConsumerState<_AdminStoresTab> {
  String _search = '';
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final storesAsync = ref.watch(adminStoresProvider);
    final users = ref.watch(adminUsersProvider).valueOrNull ?? [];
    return storesAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _AdminError('Erro ao carregar lojas: $error'),
      data: (stores) {
        final normalized = _search.trim().toLowerCase();
        final filtered = stores.where((store) {
          final matchesSearch =
              normalized.isEmpty ||
              store.name.toLowerCase().contains(normalized) ||
              store.slug.toLowerCase().contains(normalized) ||
              store.ownerName.toLowerCase().contains(normalized) ||
              (store.owner?.email ?? '').toLowerCase().contains(normalized);
          final matchesFilter = switch (_filter) {
            'active' => !store.isDeleted,
            'deleted' => store.isDeleted,
            'public' => store.isPublic,
            _ => true,
          };
          return matchesSearch && matchesFilter;
        }).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AdminToolbar(
              searchHint: 'Buscar loja, slug ou proprietário...',
              onSearch: (value) => setState(() => _search = value),
              action: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _AdminCsvButton(
                    filename: 'lojas.csv',
                    rows: [
                      [
                        'id',
                        'nome',
                        'slug',
                        'proprietario',
                        'email',
                        'plano',
                        'publica',
                        'excluida',
                      ],
                      ...filtered.map(
                        (store) => [
                          store.id,
                          store.name,
                          store.slug,
                          store.owner?.name ?? store.ownerName,
                          store.owner?.email ?? '',
                          store.planName,
                          store.isPublic,
                          store.isDeleted,
                        ],
                      ),
                    ],
                  ),
                  GradientButton(
                    label: 'Nova loja',
                    icon: LucideIcons.store,
                    onPressed: () =>
                        showAdminStoreDialog(context, ref, users: users),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space3),
            Wrap(
              spacing: 8,
              children: [
                FilterPill(
                  label: 'Todas',
                  selected: _filter == 'all',
                  onTap: () => setState(() => _filter = 'all'),
                ),
                FilterPill(
                  label: 'Ativas',
                  selected: _filter == 'active',
                  onTap: () => setState(() => _filter = 'active'),
                ),
                FilterPill(
                  label: 'Públicas',
                  selected: _filter == 'public',
                  onTap: () => setState(() => _filter = 'public'),
                ),
                FilterPill(
                  label: 'Excluídas',
                  selected: _filter == 'deleted',
                  onTap: () => setState(() => _filter = 'deleted'),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space3),
            if (filtered.isEmpty)
              AppCard(
                child: EmptyState(
                  icon: LucideIcons.store,
                  title: 'Nenhuma loja encontrada',
                  message: 'Ajuste a busca ou crie uma loja para um usuário.',
                  actionLabel: 'Nova loja',
                  onAction: () =>
                      showAdminStoreDialog(context, ref, users: users),
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: filtered
                      .map(
                        (store) => ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          leading: const CircleAvatar(
                            child: Icon(LucideIcons.store, size: 18),
                          ),
                          title: Text(store.name),
                          subtitle: Text(
                            '${store.slug} · ${store.owner?.email ?? store.ownerName} · ${store.planName}'
                            '${store.isPublic ? ' · pública' : ''}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (store.isDeleted)
                                const StatusBadge(
                                  label: 'Excluída',
                                  tone: BadgeTone.danger,
                                  compact: true,
                                )
                              else
                                StatusBadge(
                                  label: store.isPublic ? 'Pública' : 'Privada',
                                  tone: store.isPublic
                                      ? BadgeTone.success
                                      : BadgeTone.neutral,
                                  compact: true,
                                ),
                              PopupMenuButton<String>(
                                tooltip: 'Ações da loja',
                                onSelected: (value) => handleAdminStoreAction(
                                  context,
                                  ref,
                                  store,
                                  value,
                                ),
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Editar'),
                                  ),
                                  if (store.isDeleted)
                                    const PopupMenuItem(
                                      value: 'restore',
                                      child: Text('Restaurar'),
                                    )
                                  else
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Suspender/excluir'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          onTap: () =>
                              showAdminStoreDetail(context, ref, store: store),
                        ),
                      )
                      .toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}

Future<void> showAdminStoreDialog(
  BuildContext context,
  WidgetRef ref, {
  AdminStore? store,
  required List<AdminUser> users,
}) async {
  final nameController = TextEditingController(text: store?.name ?? '');
  final slugController = TextEditingController(text: store?.slug ?? '');
  final whatsappController = TextEditingController(text: store?.whatsapp ?? '');
  final cityController = TextEditingController(text: store?.city ?? '');
  final stateController = TextEditingController(text: store?.state ?? '');
  var ownerId = store?.ownerId ?? (users.isNotEmpty ? users.first.id : '');
  var isPublic = store?.isPublic ?? false;

  final result = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(store == null ? 'Nova loja' : 'Editar loja'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (store == null)
                  DropdownButtonFormField<String>(
                    initialValue: ownerId.isEmpty ? null : ownerId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Proprietário *',
                    ),
                    items: users
                        .map(
                          (user) => DropdownMenuItem(
                            value: user.id,
                            child: Text(
                              '${user.name} · ${user.email}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setDialogState(() => ownerId = value ?? ownerId),
                  ),
                if (store == null) const SizedBox(height: 10),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Nome *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: slugController,
                  decoration: const InputDecoration(
                    labelText: 'Slug',
                    hintText: 'minha-loja',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: whatsappController,
                  decoration: const InputDecoration(labelText: 'WhatsApp'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cityController,
                        decoration: const InputDecoration(labelText: 'Cidade'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: stateController,
                        decoration: const InputDecoration(
                          labelText: 'UF',
                          hintText: 'RJ',
                        ),
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Loja pública'),
                  value: isPublic,
                  onChanged: (value) => setDialogState(() => isPublic = value),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(store == null ? 'Criar' : 'Salvar'),
          ),
        ],
      ),
    ),
  );

  if (result == true) {
    final repo = ref.read(adminRepositoryProvider);
    if (repo == null) return;
    try {
      if (store == null) {
        if (ownerId.isEmpty || nameController.text.trim().isEmpty) {
          if (context.mounted) {
            AppSnackbar.error(
              context,
              'Selecione o proprietário e informe o nome.',
            );
          }
        } else {
          await repo.createStore(
            ownerId: ownerId,
            name: nameController.text.trim(),
            slug: slugController.text.trim().isEmpty
                ? null
                : slugController.text.trim(),
            whatsapp: whatsappController.text.trim().isEmpty
                ? null
                : whatsappController.text.trim(),
            city: cityController.text.trim().isEmpty
                ? null
                : cityController.text.trim(),
            state: stateController.text.trim().isEmpty
                ? null
                : stateController.text.trim(),
            isPublic: isPublic,
          );
          ref.invalidate(adminStoresProvider);
          ref.invalidate(adminUsersProvider);
          ref.invalidate(adminOverviewProvider);
          if (context.mounted) AppSnackbar.success(context, 'Loja criada.');
        }
      } else {
        await repo.updateStore(store.id, {
          'name': nameController.text.trim(),
          'slug': slugController.text.trim(),
          'whatsapp': whatsappController.text.trim(),
          'city': cityController.text.trim(),
          'state': stateController.text.trim(),
          'is_public': isPublic,
        });
        ref.invalidate(adminStoresProvider);
        if (context.mounted) AppSnackbar.success(context, 'Loja atualizada.');
      }
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
    }
  }
  nameController.dispose();
  slugController.dispose();
  whatsappController.dispose();
  cityController.dispose();
  stateController.dispose();
}

Future<void> handleAdminStoreAction(
  BuildContext context,
  WidgetRef ref,
  AdminStore store,
  String action,
) async {
  final repo = ref.read(adminRepositoryProvider);
  if (repo == null) return;
  try {
    if (action == 'edit') {
      final users = ref.read(adminUsersProvider).valueOrNull ?? [];
      await showAdminStoreDialog(context, ref, store: store, users: users);
      return;
    }
    if (action == 'restore') {
      await repo.restoreStore(store.id);
      ref.invalidate(adminStoresProvider);
      if (context.mounted) AppSnackbar.success(context, 'Loja restaurada.');
      return;
    }
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Suspender loja?',
      message:
          'A loja ${store.name} será ocultada e marcada como excluída logicamente.',
      confirmLabel: 'Suspender',
      destructive: true,
    );
    if (!confirmed) return;
    await repo.deleteStore(store.id);
    ref.invalidate(adminStoresProvider);
    ref.invalidate(adminOverviewProvider);
    if (context.mounted) AppSnackbar.success(context, 'Loja suspensa.');
  } catch (error) {
    if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
  }
}

// ---------------------------------------------------------------------------
// Store detail
// ---------------------------------------------------------------------------

Future<void> showAdminStoreDetail(
  BuildContext context,
  WidgetRef ref, {
  required AdminStore store,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.9,
      child: _AdminStoreDetail(store: store),
    ),
  );
}

class _AdminStoreDetail extends ConsumerStatefulWidget {
  const _AdminStoreDetail({required this.store});

  final AdminStore store;

  @override
  ConsumerState<_AdminStoreDetail> createState() => _AdminStoreDetailState();
}

class _AdminStoreDetailState extends ConsumerState<_AdminStoreDetail> {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.store.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x, size: 18),
                ),
              ],
            ),
          ),
          const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Resumo'),
              Tab(text: 'Membros'),
              Tab(text: 'Assinatura'),
              Tab(text: 'Pagamentos'),
              Tab(text: 'Uso'),
            ],
          ),
          Expanded(
            child: ref
                .watch(adminStoreDetailProvider(widget.store.id))
                .when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => Center(child: Text('Erro: $error')),
                  data: (data) {
                    final store = data['store'] is Map
                        ? data['store'] as Map
                        : <String, dynamic>{};
                    final members = data['members'] as List<dynamic>? ?? [];
                    final subscription = data['subscription'] as Map?;
                    final payments = data['payments'] as List<dynamic>? ?? [];
                    final usage = data['usage'] as List<dynamic>? ?? [];
                    return TabBarView(
                      children: [
                        ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            ListTile(
                              title: const Text('Slug'),
                              subtitle: Text('${store['slug'] ?? ''}'),
                            ),
                            ListTile(
                              title: const Text('Proprietário'),
                              subtitle: Text('${store['owner_name'] ?? ''}'),
                            ),
                            ListTile(
                              title: const Text('Plano'),
                              subtitle: Text('${store['plan_name'] ?? ''}'),
                            ),
                            ListTile(
                              title: const Text('Pública'),
                              subtitle: Text(
                                store['is_public'] == true ? 'Sim' : 'Não',
                              ),
                            ),
                            ListTile(
                              title: const Text('Criada em'),
                              subtitle: Text(
                                _date(
                                  DateTime.tryParse(
                                    store['created_at'] as String? ?? '',
                                  ),
                                ),
                              ),
                            ),
                            ListTile(
                              title: const Text('Suspensa'),
                              subtitle: Text(
                                store['deleted_at'] == null ? 'Não' : 'Sim',
                              ),
                              trailing: TextButton(
                                onPressed: () async {
                                  final repo = ref.read(
                                    adminRepositoryProvider,
                                  );
                                  if (repo == null) return;
                                  if (store['deleted_at'] == null) {
                                    await repo.deleteStore(widget.store.id);
                                  } else {
                                    await repo.restoreStore(widget.store.id);
                                  }
                                  ref.invalidate(
                                    adminStoreDetailProvider(widget.store.id),
                                  );
                                  ref.invalidate(adminStoresProvider);
                                },
                                child: Text(
                                  store['deleted_at'] == null
                                      ? 'Suspender'
                                      : 'Restaurar',
                                ),
                              ),
                            ),
                          ],
                        ),
                        Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: () => _addMember(context, ref),
                                  icon: const Icon(
                                    LucideIcons.userPlus,
                                    size: 16,
                                  ),
                                  label: const Text('Adicionar membro'),
                                ),
                              ),
                            ),
                            Expanded(
                              child: members.isEmpty
                                  ? const Center(child: Text('Nenhum membro.'))
                                  : ListView(
                                      children: members.map((member) {
                                        final map = Map<String, dynamic>.from(
                                          member as Map,
                                        );
                                        final profile = map['profile'] is Map
                                            ? map['profile'] as Map
                                            : null;
                                        return ListTile(
                                          title: Text(
                                            '${profile?['name'] ?? map['user_id']}',
                                          ),
                                          subtitle: Text(
                                            '${profile?['email'] ?? ''} · ${map['role']}',
                                          ),
                                          trailing: IconButton(
                                            tooltip: 'Remover membro',
                                            onPressed: () async {
                                              final repo = ref.read(
                                                adminRepositoryProvider,
                                              );
                                              if (repo == null) return;
                                              await repo.removeMember(
                                                widget.store.id,
                                                map['user_id'] as String,
                                              );
                                              ref.invalidate(
                                                adminStoreDetailProvider(
                                                  widget.store.id,
                                                ),
                                              );
                                            },
                                            icon: const Icon(
                                              LucideIcons.userMinus,
                                              size: 17,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                            ),
                          ],
                        ),
                        subscription == null
                            ? const Center(child: Text('Sem assinatura.'))
                            : ListView(
                                padding: const EdgeInsets.all(16),
                                children: [
                                  ListTile(
                                    title: const Text('Status'),
                                    subtitle: Text('${subscription['status']}'),
                                  ),
                                  ListTile(
                                    title: const Text('Plano'),
                                    subtitle: Text(
                                      '${subscription['plan_id'] ?? ''}',
                                    ),
                                  ),
                                  ListTile(
                                    title: const Text('Vencimento'),
                                    subtitle: Text(
                                      _date(
                                        DateTime.tryParse(
                                          subscription['current_period_end']
                                                  as String? ??
                                              '',
                                        ),
                                      ),
                                    ),
                                  ),
                                  ListTile(
                                    title: const Text('Trial até'),
                                    subtitle: Text(
                                      _date(
                                        DateTime.tryParse(
                                          subscription['trial_ends_at']
                                                  as String? ??
                                              '',
                                        ),
                                      ),
                                    ),
                                  ),
                                  ListTile(
                                    title: const Text('Provedor'),
                                    subtitle: Text(
                                      '${subscription['provider'] ?? ''}',
                                    ),
                                  ),
                                ],
                              ),
                        payments.isEmpty
                            ? const Center(child: Text('Nenhum pagamento.'))
                            : ListView(
                                children: payments.map((payment) {
                                  final map = Map<String, dynamic>.from(
                                    payment as Map,
                                  );
                                  return ListTile(
                                    title: Text(
                                      Formatters.currency(
                                        (map['amount_cents'] as num?)
                                                ?.toInt() ??
                                            0,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${map['provider']} · ${map['status']} · ${_date(DateTime.tryParse(map['created_at'] as String? ?? ''))}',
                                    ),
                                  );
                                }).toList(),
                              ),
                        usage.isEmpty
                            ? const Center(
                                child: Text('Nenhum uso registrado.'),
                              )
                            : ListView(
                                children: usage.map((item) {
                                  final map = Map<String, dynamic>.from(
                                    item as Map,
                                  );
                                  return ListTile(
                                    title: Text('${map['feature']}'),
                                    subtitle: Text(
                                      '${map['used']}/${map['limit_value']} · ${map['period_start']}',
                                    ),
                                  );
                                }).toList(),
                              ),
                      ],
                    );
                  },
                ),
          ),
        ],
      ),
    );
  }

  Future<void> _addMember(BuildContext context, WidgetRef ref) async {
    final users = ref.read(adminUsersProvider).valueOrNull ?? [];
    if (users.isEmpty) {
      AppSnackbar.error(context, 'Nenhum usuário disponível.');
      return;
    }
    var userId = users.first.id;
    var role = 'seller';
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Adicionar membro'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: userId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Usuário'),
                items: users
                    .map(
                      (user) => DropdownMenuItem(
                        value: user.id,
                        child: Text(
                          '${user.name} · ${user.email}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setDialogState(() => userId = value ?? userId),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: role,
                decoration: const InputDecoration(labelText: 'Papel'),
                items: const [
                  DropdownMenuItem(value: 'owner', child: Text('Owner')),
                  DropdownMenuItem(value: 'manager', child: Text('Manager')),
                  DropdownMenuItem(value: 'seller', child: Text('Seller')),
                  DropdownMenuItem(value: 'finance', child: Text('Finance')),
                ],
                onChanged: (value) =>
                    setDialogState(() => role = value ?? role),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      final repo = ref.read(adminRepositoryProvider);
      if (repo == null) return;
      await repo.addMember(widget.store.id, userId, role);
      ref.invalidate(adminStoreDetailProvider(widget.store.id));
      ref.invalidate(adminStoresProvider);
      if (context.mounted) AppSnackbar.success(context, 'Membro adicionado.');
    }
  }
}

// ---------------------------------------------------------------------------
// Plans
// ---------------------------------------------------------------------------
// ---------------------------------------------------------------------------

class _AdminPlansTab extends ConsumerWidget {
  const _AdminPlansTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(adminPlansProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _AdminError('Erro ao carregar planos: $error'),
          data: (plans) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Planos e limites da plataforma')),
                  _AdminCsvButton(
                    filename: 'planos.csv',
                    rows: [
                      [
                        'id',
                        'nome',
                        'slug',
                        'preco_cents',
                        'ciclo_meses',
                        'buscas',
                        'frequencia',
                        'imei',
                        'ia_chat',
                        'ia_ads',
                        'anuncios',
                        'ativo',
                      ],
                      ...plans.map(
                        (plan) => [
                          plan.id,
                          plan.name,
                          plan.slug,
                          plan.priceCents,
                          plan.cycleMonths,
                          plan.limits.searches,
                          plan.limits.frequencyMinutes,
                          plan.limits.imeiPerMonth,
                          plan.limits.aiChatPerMonth ?? plan.limits.aiPerMonth,
                          plan.limits.aiAdsPerMonth ?? plan.limits.aiPerMonth,
                          plan.limits.listings,
                          plan.active,
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  GradientButton(
                    label: 'Novo plano',
                    icon: LucideIcons.plus,
                    onPressed: () => showAdminPlanDialog(context, ref),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space3),
              if (plans.isEmpty)
                AppCard(
                  child: EmptyState(
                    icon: LucideIcons.layers,
                    title: 'Nenhum plano',
                    message: 'Crie o primeiro plano.',
                    actionLabel: 'Novo plano',
                    onAction: () => showAdminPlanDialog(context, ref),
                  ),
                )
              else
                ...plans.map(
                  (plan) => Padding(
                    padding: const EdgeInsets.only(bottom: AppTokens.space2),
                    child: AppCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      plan.name,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    if (plan.popular)
                                      const Padding(
                                        padding: EdgeInsets.only(left: 8),
                                        child: StatusBadge(
                                          label: 'Popular',
                                          tone: BadgeTone.success,
                                          compact: true,
                                        ),
                                      ),
                                    if (!plan.active)
                                      const Padding(
                                        padding: EdgeInsets.only(left: 8),
                                        child: StatusBadge(
                                          label: 'Inativo',
                                          tone: BadgeTone.neutral,
                                          compact: true,
                                        ),
                                      ),
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: StatusBadge(
                                        label: plan.usesMercadoPago
                                            ? 'Mercado Pago'
                                            : plan.checkoutProvider,
                                        tone: plan.usesMercadoPago
                                            ? BadgeTone.info
                                            : BadgeTone.neutral,
                                        compact: true,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '${plan.slug} · ${Formatters.currency(plan.priceCents)} · ${plan.cycleMonths} mês(es)',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                Text(
                                  '${plan.limits.searches} buscas · ${plan.limits.frequencyMinutes} min · IMEI ${plan.limits.imeiPerMonth} · IA ${plan.limits.aiChatPerMonth ?? plan.limits.aiPerMonth}/${plan.limits.aiAdsPerMonth ?? plan.limits.aiPerMonth} · anúncios ${plan.limits.listings}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Ações do plano',
                            onSelected: (value) => handleAdminPlanAction(
                              context,
                              ref,
                              plan,
                              value,
                            ),
                            itemBuilder: (context) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Editar'),
                              ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text('Excluir/desativar'),
                              ),
                            ],
                          ),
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

Future<void> showAdminPlanDialog(
  BuildContext context,
  WidgetRef ref, {
  Plan? plan,
}) async {
  final nameController = TextEditingController(text: plan?.name ?? '');
  final slugController = TextEditingController(text: plan?.slug ?? '');
  final priceController = TextEditingController(
    text: plan == null ? '' : Formatters.centsToInput(plan.priceCents),
  );
  final compareAtController = TextEditingController(
    text: plan?.compareAtPriceCents == null
        ? ''
        : Formatters.centsToInput(plan!.compareAtPriceCents!),
  );
  final cycleController = TextEditingController(
    text: '${plan?.cycleMonths ?? 1}',
  );
  final descriptionController = TextEditingController(
    text: plan?.description ?? '',
  );
  final checkoutController = TextEditingController(
    text: plan?.checkoutUrl ?? '',
  );
  final offerController = TextEditingController();
  final searchesController = TextEditingController(
    text: '${plan?.limits.searches ?? 1}',
  );
  final frequencyController = TextEditingController(
    text: '${plan?.limits.frequencyMinutes ?? 60}',
  );
  final imeiController = TextEditingController(
    text: '${plan?.limits.imeiPerMonth ?? 0}',
  );
  final aiChatController = TextEditingController(
    text: '${plan?.limits.aiChatPerMonth ?? plan?.limits.aiPerMonth ?? 0}',
  );
  final aiAdsController = TextEditingController(
    text: '${plan?.limits.aiAdsPerMonth ?? plan?.limits.aiPerMonth ?? 0}',
  );
  final listingsController = TextEditingController(
    text: '${plan?.limits.listings ?? 0}',
  );
  var popular = plan?.popular ?? false;
  var active = plan?.active ?? true;
  var checkoutProvider = 'infinitepay';

  final result = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(plan == null ? 'Novo plano' : 'Editar plano'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Nome *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: slugController,
                  decoration: const InputDecoration(
                    labelText: 'Slug *',
                    hintText: 'mensal',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: priceController,
                        decoration: const InputDecoration(
                          labelText: 'Preço (R\$)',
                          prefixText: 'R\$ ',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 100,
                      child: TextField(
                        controller: cycleController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Meses'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: compareAtController,
                  decoration: const InputDecoration(
                    labelText: 'Preço original (riscado) (R\$)',
                    hintText: 'Opcional — usado para exibir desconto',
                    prefixText: 'R\$ ',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descriptionController,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: checkoutProvider,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Provedor de pagamento',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'infinitepay',
                      child: Text('InfinitePay (Pix e cartão)'),
                    ),
                  ],
                  onChanged: (value) => setDialogState(
                    () => checkoutProvider = 'infinitepay',
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pagamento exclusivo via InfinitePay (Pix e cartão). '
                  'Checkout legado abaixo é ignorado.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: checkoutController,
                  decoration: const InputDecoration(
                    labelText: 'Checkout URL (Kiwify)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: offerController,
                  decoration: const InputDecoration(
                    labelText: 'Kiwify offer ID',
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _LimitField(
                      label: 'Buscas',
                      controller: searchesController,
                    ),
                    _LimitField(
                      label: 'Frequência (min)',
                      controller: frequencyController,
                    ),
                    _LimitField(label: 'IMEI/mês', controller: imeiController),
                    _LimitField(
                      label: 'IA chat/mês',
                      controller: aiChatController,
                    ),
                    _LimitField(
                      label: 'IA anúncio/mês',
                      controller: aiAdsController,
                    ),
                    _LimitField(
                      label: 'Anúncios',
                      controller: listingsController,
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Plano popular'),
                  value: popular,
                  onChanged: (value) => setDialogState(() => popular = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ativo'),
                  value: active,
                  onChanged: (value) => setDialogState(() => active = value),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );

  if (result == true) {
    final repo = ref.read(adminRepositoryProvider);
    if (repo == null) return;
    try {
      final limits = {
        'searches': int.tryParse(searchesController.text.trim()) ?? 0,
        'frequency_minutes':
            int.tryParse(frequencyController.text.trim()) ?? 60,
        'imei_per_month': int.tryParse(imeiController.text.trim()) ?? 0,
        'ai_per_month': int.tryParse(aiChatController.text.trim()) ?? 0,
        'ai_chat_per_month': int.tryParse(aiChatController.text.trim()) ?? 0,
        'ai_ads_per_month': int.tryParse(aiAdsController.text.trim()) ?? 0,
        'listings': int.tryParse(listingsController.text.trim()) ?? 0,
      };
      await repo.savePlan(
        planId: plan?.id,
        name: nameController.text.trim(),
        slug: slugController.text.trim(),
        priceCents: Formatters.parseCurrencyToCents(priceController.text),
        compareAtPriceCents: compareAtController.text.trim().isEmpty
            ? null
            : Formatters.parseCurrencyToCents(compareAtController.text),
        cycleMonths: int.tryParse(cycleController.text.trim()) ?? 1,
        limits: limits,
        description: descriptionController.text.trim(),
        checkoutProvider: checkoutProvider,
        checkoutUrl: checkoutController.text.trim().isEmpty
            ? null
            : checkoutController.text.trim(),
        kiwifyOfferId: offerController.text.trim().isEmpty
            ? null
            : offerController.text.trim(),
        popular: popular,
        active: active,
      );
      ref.invalidate(adminPlansProvider);
      ref.invalidate(plansProvider);
      if (context.mounted) AppSnackbar.success(context, 'Plano salvo.');
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
    }
  }
  for (final controller in [
    nameController,
    slugController,
    priceController,
    compareAtController,
    cycleController,
    descriptionController,
    checkoutController,
    offerController,
    searchesController,
    frequencyController,
    imeiController,
    aiChatController,
    aiAdsController,
    listingsController,
  ]) {
    controller.dispose();
  }
}

class _LimitField extends StatelessWidget {
  const _LimitField({required this.label, required this.controller});

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}

Future<void> handleAdminPlanAction(
  BuildContext context,
  WidgetRef ref,
  Plan plan,
  String action,
) async {
  final repo = ref.read(adminRepositoryProvider);
  if (repo == null) return;
  if (action == 'edit') {
    await showAdminPlanDialog(context, ref, plan: plan);
    return;
  }
  final confirmed = await ConfirmDialog.show(
    context,
    title: 'Excluir/desativar plano?',
    message: 'Se houver assinaturas ativas, o plano será apenas desativado.',
    confirmLabel: 'Continuar',
    destructive: true,
  );
  if (!confirmed) return;
  try {
    final deactivated = await repo.deletePlan(plan.id);
    ref.invalidate(adminPlansProvider);
    ref.invalidate(plansProvider);
    if (context.mounted) {
      AppSnackbar.success(
        context,
        deactivated
            ? 'Plano desativado (possui assinaturas).'
            : 'Plano excluído.',
      );
    }
  } catch (error) {
    if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
  }
}

// ---------------------------------------------------------------------------
// Subscriptions
// ---------------------------------------------------------------------------

class _AdminSubscriptionsTab extends ConsumerStatefulWidget {
  const _AdminSubscriptionsTab();

  @override
  ConsumerState<_AdminSubscriptionsTab> createState() =>
      _AdminSubscriptionsTabState();
}

class _AdminSubscriptionsTabState
    extends ConsumerState<_AdminSubscriptionsTab> {
  String _status = 'all';

  @override
  Widget build(BuildContext context) {
    final subsAsync = ref.watch(adminSubscriptionsProvider);
    return subsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _AdminError('Erro ao carregar assinaturas: $error'),
      data: (subs) {
        final filtered = subs
            .where((sub) => _status == 'all' || sub.status == _status)
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Assinaturas e trials')),
                _AdminCsvButton(
                  filename: 'assinaturas.csv',
                  rows: [
                    [
                      'id',
                      'loja',
                      'plano',
                      'status',
                      'vencimento',
                      'trial_ate',
                      'provedor',
                    ],
                    ...filtered.map(
                      (sub) => [
                        sub.id,
                        sub.storeName ?? sub.storeId,
                        sub.planName ?? '',
                        sub.status,
                        _date(sub.currentPeriodEnd),
                        _date(sub.trialEndsAt),
                        sub.provider,
                      ],
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                GradientButton(
                  label: 'Nova assinatura',
                  icon: LucideIcons.plus,
                  onPressed: () => showAdminSubscriptionDialog(context, ref),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space3),
            Wrap(
              spacing: 8,
              children: ['all', 'active', 'trialing', 'past_due', 'canceled']
                  .map((status) {
                    return FilterPill(
                      label: status == 'all' ? 'Todas' : status,
                      selected: _status == status,
                      onTap: () => setState(() => _status = status),
                    );
                  })
                  .toList(),
            ),
            const SizedBox(height: AppTokens.space3),
            if (filtered.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: LucideIcons.creditCard,
                  title: 'Nenhuma assinatura',
                  message: 'Crie uma assinatura manual ou aguarde um checkout.',
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: filtered.map((sub) {
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      title: Text(sub.storeName ?? sub.storeId),
                      subtitle: Text(
                        '${sub.planName ?? 'Sem plano'} · ${sub.provider} · vence ${_date(sub.currentPeriodEnd)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusBadge(
                            label: sub.status,
                            tone: sub.status == 'active'
                                ? BadgeTone.success
                                : sub.status == 'trialing'
                                ? BadgeTone.info
                                : sub.status == 'past_due'
                                ? BadgeTone.warning
                                : BadgeTone.neutral,
                            compact: true,
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Ações da assinatura',
                            onSelected: (value) =>
                                handleAdminSubscriptionAction(
                                  context,
                                  ref,
                                  sub,
                                  value,
                                ),
                            itemBuilder: (context) => [
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Editar'),
                              ),
                              if (sub.status == 'active')
                                const PopupMenuItem(
                                  value: 'cancel',
                                  child: Text('Cancelar'),
                                ),
                              if (sub.status != 'active')
                                const PopupMenuItem(
                                  value: 'activate',
                                  child: Text('Ativar'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}

Future<void> showAdminSubscriptionDialog(
  BuildContext context,
  WidgetRef ref, {
  AdminSubscription? subscription,
}) async {
  final stores = ref.read(adminStoresProvider).valueOrNull ?? [];
  final plans = ref.read(adminPlansProvider).valueOrNull ?? [];
  var storeId =
      subscription?.storeId ?? (stores.isNotEmpty ? stores.first.id : '');
  var planId = subscription?.planId ?? (plans.isNotEmpty ? plans.first.id : '');
  var status = subscription?.status ?? 'active';
  final dateController = TextEditingController(
    text:
        subscription?.currentPeriodEnd?.toIso8601String().substring(0, 10) ??
        '',
  );

  final result = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(
          subscription == null ? 'Nova assinatura' : 'Editar assinatura',
        ),
        content: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (subscription == null)
                DropdownButtonFormField<String>(
                  initialValue: storeId.isEmpty ? null : storeId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Loja *'),
                  items: stores
                      .map(
                        (store) => DropdownMenuItem(
                          value: store.id,
                          child: Text(
                            store.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setDialogState(() => storeId = value ?? storeId),
                ),
              if (subscription == null) const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: planId.isEmpty ? null : planId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Plano *'),
                items: plans
                    .map(
                      (plan) => DropdownMenuItem(
                        value: plan.id,
                        child: Text(
                          '${plan.name} · ${Formatters.currency(plan.priceCents)}',
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setDialogState(() => planId = value ?? planId),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: 'active', child: Text('active')),
                  DropdownMenuItem(value: 'trialing', child: Text('trialing')),
                  DropdownMenuItem(value: 'past_due', child: Text('past_due')),
                  DropdownMenuItem(value: 'canceled', child: Text('canceled')),
                ],
                onChanged: (value) =>
                    setDialogState(() => status = value ?? status),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: dateController,
                decoration: const InputDecoration(
                  labelText: 'Vencimento',
                  hintText: '2026-12-31',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Salvar'),
          ),
        ],
      ),
    ),
  );

  if (result == true) {
    final repo = ref.read(adminRepositoryProvider);
    if (repo == null) return;
    try {
      final parsedDate = DateTime.tryParse(dateController.text.trim());
      if (subscription == null) {
        await repo.createSubscription(
          storeId: storeId,
          planId: planId,
          status: status,
          currentPeriodEnd: parsedDate,
        );
      } else {
        await repo.updateSubscription(
          subscriptionId: subscription.id,
          status: status,
          planId: planId,
          currentPeriodEnd: parsedDate,
        );
      }
      ref.invalidate(adminSubscriptionsProvider);
      ref.invalidate(adminStoresProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) AppSnackbar.success(context, 'Assinatura salva.');
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
    }
  }
  dateController.dispose();
}

Future<void> handleAdminSubscriptionAction(
  BuildContext context,
  WidgetRef ref,
  AdminSubscription sub,
  String action,
) async {
  final repo = ref.read(adminRepositoryProvider);
  if (repo == null) return;
  if (action == 'edit') {
    await showAdminSubscriptionDialog(context, ref, subscription: sub);
    return;
  }
  try {
    await repo.updateSubscription(
      subscriptionId: sub.id,
      status: action == 'cancel' ? 'canceled' : 'active',
    );
    ref.invalidate(adminSubscriptionsProvider);
    ref.invalidate(adminStoresProvider);
    if (context.mounted) AppSnackbar.success(context, 'Assinatura atualizada.');
  } catch (error) {
    if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
  }
}

// ---------------------------------------------------------------------------
// Payments
// ---------------------------------------------------------------------------

class _AdminPaymentsTab extends ConsumerStatefulWidget {
  const _AdminPaymentsTab();

  @override
  ConsumerState<_AdminPaymentsTab> createState() => _AdminPaymentsTabState();
}

class _AdminPaymentsTabState extends ConsumerState<_AdminPaymentsTab> {
  String _status = 'all';
  String _provider = 'all';

  @override
  Widget build(BuildContext context) {
    final paymentsAsync = ref.watch(adminPaymentsProvider);
    return paymentsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _AdminError('Erro ao carregar pagamentos: $error'),
      data: (payments) {
        final filtered = payments
            .where((p) => _status == 'all' || p.status == _status)
            .where((p) => _provider == 'all' || p.provider == _provider)
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(child: Text('Pagamentos e recebimentos')),
                _AdminCsvButton(
                  filename: 'pagamentos.csv',
                  rows: [
                    [
                      'id',
                      'loja',
                      'provedor',
                      'pedido',
                      'status',
                      'ambiente',
                      'metodo',
                      'valor_cents',
                      'pago_em',
                      'criado_em',
                    ],
                    ...filtered.map(
                      (payment) => [
                        payment.id,
                        payment.storeName ?? payment.storeId ?? '',
                        payment.provider,
                        payment.providerOrderId,
                        payment.status,
                        payment.environment,
                        payment.paymentMethod ?? '',
                        payment.amountCents,
                        _date(payment.paidAt),
                        _date(payment.createdAt),
                      ],
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () => showAdminPaymentDialog(context, ref),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text('Pagamento manual'),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space3),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children:
                  [
                    'all',
                    'paid',
                    'approved',
                    'pending',
                    'rejected',
                    'refunded',
                    'chargeback',
                    'charged_back',
                  ].map((status) {
                    return FilterPill(
                      label: status == 'all' ? 'Todos' : status,
                      selected: _status == status,
                      onTap: () => setState(() => _status = status),
                    );
                  }).toList(),
            ),
            const SizedBox(height: AppTokens.space2),
            Wrap(
              spacing: 8,
              children: [
                'all',
                'infinitepay',
                'mercadopago',
                'kiwify',
                'manual',
              ].map((
                provider,
              ) {
                return FilterPill(
                  label: provider == 'all' ? 'Todos os provedores' : provider,
                  selected: _provider == provider,
                  onTap: () => setState(() => _provider = provider),
                );
              }).toList(),
            ),
            const SizedBox(height: AppTokens.space3),
            if (filtered.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: LucideIcons.wallet,
                  title: 'Nenhum pagamento',
                  message: 'Nenhum registro encontrado.',
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: filtered.map((payment) {
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: const CircleAvatar(
                        child: Icon(LucideIcons.wallet, size: 18),
                      ),
                      title: Text(
                        payment.storeName ?? payment.storeId ?? 'Sem loja',
                      ),
                      subtitle: Text(
                        '${payment.provider} · ${payment.providerOrderId} · ${_date(payment.createdAt)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            Formatters.currency(payment.amountCents),
                            style: const TextStyle(
                              fontFamily: 'Outfit',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (payment.isSandbox)
                            const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: StatusBadge(
                                label: 'TESTE',
                                tone: BadgeTone.warning,
                                compact: true,
                              ),
                            ),
                          StatusBadge(
                            label: payment.status,
                            tone: _paymentTone(payment.status),
                            compact: true,
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Ações do pagamento',
                            onSelected: (value) => handleAdminPaymentAction(
                              context,
                              ref,
                              payment,
                              value,
                            ),
                            itemBuilder: (context) => [
                              if (payment.status == 'paid' ||
                                  payment.status == 'approved')
                                PopupMenuItem(
                                  value: 'refund',
                                  child: Text(
                                    payment.isMercadoPago
                                        ? 'Reembolsar via Mercado Pago'
                                        : 'Marcar reembolso',
                                  ),
                                ),
                              const PopupMenuItem(
                                value: 'payload',
                                child: Text('Ver payload'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}

BadgeTone _paymentTone(String status) {
  switch (status) {
    case 'paid':
    case 'approved':
      return BadgeTone.success;
    case 'refunded':
    case 'charged_back':
    case 'chargeback':
      return BadgeTone.warning;
    case 'rejected':
      return BadgeTone.danger;
    case 'pending':
    case 'in_process':
    case 'authorized':
      return BadgeTone.info;
    default:
      return BadgeTone.neutral;
  }
}

Future<void> showAdminPaymentDialog(BuildContext context, WidgetRef ref) async {
  final stores = ref.read(adminStoresProvider).valueOrNull ?? [];
  var storeId = stores.isNotEmpty ? stores.first.id : '';
  final amountController = TextEditingController();
  final noteController = TextEditingController();
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Pagamento manual'),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: storeId.isEmpty ? null : storeId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Loja *'),
                items: stores
                    .map(
                      (store) => DropdownMenuItem(
                        value: store.id,
                        child: Text(
                          store.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setDialogState(() => storeId = value ?? storeId),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Valor (R\$)',
                  prefixText: 'R\$ ',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteController,
                decoration: const InputDecoration(labelText: 'Observação'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Registrar'),
          ),
        ],
      ),
    ),
  );
  if (result == true) {
    final repo = ref.read(adminRepositoryProvider);
    if (repo == null) return;
    try {
      await repo.createManualPayment(
        storeId: storeId,
        amountCents: Formatters.parseCurrencyToCents(amountController.text),
        note: noteController.text.trim(),
      );
      ref.invalidate(adminPaymentsProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) {
        AppSnackbar.success(context, 'Pagamento registrado.');
      }
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
    }
  }
  amountController.dispose();
  noteController.dispose();
}

Future<void> handleAdminPaymentAction(
  BuildContext context,
  WidgetRef ref,
  AdminPayment payment,
  String action,
) async {
  final repo = ref.read(adminRepositoryProvider);
  if (repo == null) return;
  if (action == 'payload') {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Payload do pagamento'),
        content: SelectableText(
          const JsonEncoder.withIndent('  ').convert(payment.rawPayload),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
    return;
  }
  if (action == 'refund' && payment.isMercadoPago) {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Reembolsar via Mercado Pago?',
      message:
          'O pagamento ${payment.providerOrderId} será reembolsado na API do Mercado Pago e a assinatura vinculada será cancelada.',
      confirmLabel: 'Reembolsar agora',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await repo.refundPayment(payment.id);
      ref.invalidate(adminPaymentsProvider);
      ref.invalidate(adminOverviewProvider);
      if (context.mounted) {
        AppSnackbar.success(context, 'Reembolso enviado ao Mercado Pago.');
      }
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
    }
    return;
  }

  if (action == 'refund') {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Marcar como reembolsado?',
      message:
          'O pagamento ${payment.providerOrderId} será marcado como reembolsado. A assinatura não será alterada automaticamente.',
      confirmLabel: 'Reembolsar',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await repo.refundPayment(payment.id);
      ref.invalidate(adminPaymentsProvider);
      if (context.mounted) {
        AppSnackbar.success(context, 'Pagamento marcado como reembolsado.');
      }
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
    }
  }
}

// ---------------------------------------------------------------------------
// Usage
// ---------------------------------------------------------------------------

class _AdminUsageTab extends ConsumerStatefulWidget {
  const _AdminUsageTab();

  @override
  ConsumerState<_AdminUsageTab> createState() => _AdminUsageTabState();
}

class _AdminUsageTabState extends ConsumerState<_AdminUsageTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final usageAsync = ref.watch(adminUsageProvider);
    return usageAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _AdminError('Erro ao carregar uso: $error'),
      data: (items) {
        final normalized = _search.trim().toLowerCase();
        final filtered = items
            .where(
              (item) =>
                  normalized.isEmpty ||
                  (item.storeName ?? '').toLowerCase().contains(normalized) ||
                  item.feature.toLowerCase().contains(normalized),
            )
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AdminToolbar(
              searchHint: 'Buscar loja ou feature...',
              onSearch: (value) => setState(() => _search = value),
              action: _AdminCsvButton(
                filename: 'uso.csv',
                rows: [
                  ['loja', 'feature', 'periodo', 'usado', 'limite'],
                  ...filtered.map(
                    (item) => [
                      item.storeName ?? item.storeId,
                      item.feature,
                      _date(item.periodStart),
                      item.used,
                      item.limitValue,
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space3),
            if (filtered.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: LucideIcons.barChart3,
                  title: 'Nenhum uso registrado',
                  message: 'Ainda não há cotas consumidas.',
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: filtered.map((item) {
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      title: Text(item.storeName ?? item.storeId),
                      subtitle: Text(
                        '${item.feature} · período ${_date(item.periodStart)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${item.used}/${item.limitValue}',
                            style: const TextStyle(
                              fontFamily: 'Outfit',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Ajustar cota',
                            onSelected: (value) => handleAdminUsageAction(
                              context,
                              ref,
                              item,
                              value,
                            ),
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Ajustar'),
                              ),
                              PopupMenuItem(
                                value: 'reset',
                                child: Text('Zerar consumo'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}

Future<void> handleAdminUsageAction(
  BuildContext context,
  WidgetRef ref,
  AdminUsage item,
  String action,
) async {
  final repo = ref.read(adminRepositoryProvider);
  if (repo == null) return;
  if (action == 'reset') {
    try {
      await repo.resetUsage(storeId: item.storeId, feature: item.feature);
      ref.invalidate(adminUsageProvider);
      if (context.mounted) AppSnackbar.success(context, 'Consumo zerado.');
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
    }
    return;
  }
  final usedController = TextEditingController(text: '${item.used}');
  final limitController = TextEditingController(text: '${item.limitValue}');
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Ajustar ${item.feature}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: usedController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Usado'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: limitController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Limite'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
  if (result == true) {
    try {
      await repo.adjustUsage(
        storeId: item.storeId,
        feature: item.feature,
        used: int.tryParse(usedController.text.trim()) ?? 0,
        limitValue: int.tryParse(limitController.text.trim()) ?? 0,
        periodStart: item.periodStart.toIso8601String().substring(0, 10),
      );
      ref.invalidate(adminUsageProvider);
      if (context.mounted) AppSnackbar.success(context, 'Cota ajustada.');
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
    }
  }
  usedController.dispose();
  limitController.dispose();
}

// ---------------------------------------------------------------------------
// Radar
// ---------------------------------------------------------------------------

class _AdminRadarTab extends ConsumerStatefulWidget {
  const _AdminRadarTab();

  @override
  ConsumerState<_AdminRadarTab> createState() => _AdminRadarTabState();
}

class _AdminRadarTabState extends ConsumerState<_AdminRadarTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final radarAsync = ref.watch(adminRadarProvider);
    return radarAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _AdminError('Erro ao carregar radar: $error'),
      data: (items) {
        final normalized = _search.trim().toLowerCase();
        final filtered = items.where((item) {
          final storeName =
              (item['store'] is Map ? (item['store'] as Map)['name'] : '')
                  as String? ??
              '';
          return normalized.isEmpty ||
              (item['name'] ?? '').toString().toLowerCase().contains(
                normalized,
              ) ||
              (item['term'] ?? '').toString().toLowerCase().contains(
                normalized,
              ) ||
              storeName.toLowerCase().contains(normalized);
        }).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AdminToolbar(
              searchHint: 'Buscar busca, termo ou loja...',
              onSearch: (value) => setState(() => _search = value),
              action: _AdminCsvButton(
                filename: 'radar.csv',
                rows: [
                  [
                    'id',
                    'nome',
                    'termo',
                    'fonte',
                    'loja',
                    'ativa',
                    'ultima_execucao',
                  ],
                  ...filtered.map(
                    (item) => [
                      item['id'],
                      item['name'] ?? item['term'] ?? '',
                      item['term'] ?? '',
                      item['source'] ?? '',
                      (item['store'] is Map
                              ? (item['store'] as Map)['name']
                              : '') ??
                          '',
                      item['active'] ?? false,
                      item['last_run_at'] ?? '',
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space3),
            if (filtered.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: LucideIcons.radar,
                  title: 'Nenhuma busca',
                  message: 'As buscas programadas das lojas aparecerão aqui.',
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: filtered.map((item) {
                    final store = item['store'] is Map
                        ? item['store'] as Map
                        : null;
                    final active = item['active'] as bool? ?? false;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      title: Text('${item['name'] ?? item['term'] ?? 'Busca'}'),
                      subtitle: Text(
                        '${store?['name'] ?? item['store_id']} · ${item['source'] ?? ''} · ${_date(DateTime.tryParse(item['last_run_at'] as String? ?? ''))}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: active,
                            onChanged: (value) => handleAdminRadarAction(
                              context,
                              ref,
                              item,
                              value ? 'activate' : 'pause',
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Ações da busca',
                            onSelected: (value) => handleAdminRadarAction(
                              context,
                              ref,
                              item,
                              value,
                            ),
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'activate',
                                child: Text('Ativar'),
                              ),
                              PopupMenuItem(
                                value: 'pause',
                                child: Text('Pausar'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Excluir'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}

Future<void> handleAdminRadarAction(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> item,
  String action,
) async {
  final repo = ref.read(adminRepositoryProvider);
  if (repo == null) return;
  try {
    if (action == 'delete') {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'Excluir busca?',
        message: 'A busca ${item['name']} será removida logicamente.',
        confirmLabel: 'Excluir',
        destructive: true,
      );
      if (!confirmed) return;
      await repo.deleteRadar(item['id'] as String);
    } else {
      await repo.toggleRadar(item['id'] as String, action == 'activate');
    }
    ref.invalidate(adminRadarProvider);
    if (context.mounted) AppSnackbar.success(context, 'Busca atualizada.');
  } catch (error) {
    if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
  }
}

// ---------------------------------------------------------------------------
// Marketplace
// ---------------------------------------------------------------------------

class _AdminMarketplaceTab extends ConsumerStatefulWidget {
  const _AdminMarketplaceTab();

  @override
  ConsumerState<_AdminMarketplaceTab> createState() =>
      _AdminMarketplaceTabState();
}

class _AdminMarketplaceTabState extends ConsumerState<_AdminMarketplaceTab> {
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    final listingsAsync = ref.watch(adminMarketplaceProvider);
    return listingsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _AdminError('Erro ao carregar marketplace: $error'),
      data: (listings) {
        final filtered = listings
            .where((item) => _filter == 'all' || item['status'] == _filter)
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: ['all', 'PUBLISHED', 'PAUSED', 'REJECTED'].map((
                status,
              ) {
                return FilterPill(
                  label: status == 'all' ? 'Todos' : status,
                  selected: _filter == status,
                  onTap: () => setState(() => _filter = status),
                );
              }).toList(),
            ),
            const SizedBox(height: AppTokens.space3),
            if (filtered.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: LucideIcons.store,
                  title: 'Nenhum anúncio',
                  message: 'Os anúncios do marketplace aparecerão aqui.',
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: filtered.map((item) {
                    final store = item['store'] is Map
                        ? item['store'] as Map
                        : null;
                    final status = item['status'] as String? ?? 'DRAFT';
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      title: Text('${item['title'] ?? 'Anúncio'}'),
                      subtitle: Text(
                        '${store?['name'] ?? item['store_id']} · ${Formatters.currency((item['price_cents'] as num?)?.toInt() ?? 0)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusBadge(
                            label: status,
                            tone: status == 'PUBLISHED'
                                ? BadgeTone.success
                                : status == 'REJECTED'
                                ? BadgeTone.danger
                                : BadgeTone.warning,
                            compact: true,
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Moderar anúncio',
                            onSelected: (value) => handleAdminMarketplaceAction(
                              context,
                              ref,
                              item,
                              value,
                            ),
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'PUBLISHED',
                                child: Text('Aprovar/publicar'),
                              ),
                              PopupMenuItem(
                                value: 'PAUSED',
                                child: Text('Pausar'),
                              ),
                              PopupMenuItem(
                                value: 'REJECTED',
                                child: Text('Rejeitar'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Excluir'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}

Future<void> handleAdminMarketplaceAction(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> item,
  String action,
) async {
  final repo = ref.read(adminRepositoryProvider);
  if (repo == null) return;
  try {
    if (action == 'delete') {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'Excluir anúncio?',
        message: 'O anúncio ${item['title']} será removido.',
        confirmLabel: 'Excluir',
        destructive: true,
      );
      if (!confirmed) return;
      await repo.deleteMarketplaceListing(item['id'] as String);
    } else {
      await repo.setMarketplaceStatus(item['id'] as String, action);
    }
    ref.invalidate(adminMarketplaceProvider);
    if (context.mounted) AppSnackbar.success(context, 'Anúncio atualizado.');
  } catch (error) {
    if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
  }
}

// ---------------------------------------------------------------------------
// Referrals
// ---------------------------------------------------------------------------

class _AdminReferralsTab extends ConsumerWidget {
  const _AdminReferralsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(adminReferralsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) =>
              _AdminError('Erro ao carregar indicações: $error'),
          data: (items) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Códigos de indicação / "Seja sócio"'),
                  ),
                  _AdminCsvButton(
                    filename: 'indicacoes.csv',
                    rows: [
                      [
                        'id',
                        'codigo',
                        'loja',
                        'status',
                        'recompensa_cents',
                        'criado_em',
                      ],
                      ...items.map(
                        (item) => [
                          item['id'],
                          item['code'] ?? '',
                          (item['store'] is Map
                                  ? (item['store'] as Map)['name']
                                  : '') ??
                              '',
                          item['status'] ?? '',
                          item['reward_cents'] ?? 0,
                          item['created_at'] ?? '',
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  GradientButton(
                    label: 'Novo código',
                    icon: LucideIcons.plus,
                    onPressed: () => showAdminReferralDialog(context, ref),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space3),
              if (items.isEmpty)
                const AppCard(
                  child: EmptyState(
                    icon: LucideIcons.users,
                    title: 'Nenhuma indicação',
                    message: 'Crie um código para acompanhar indicados.',
                  ),
                )
              else
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: items.map((item) {
                      final store = item['store'] is Map
                          ? item['store'] as Map
                          : null;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        title: Text('${item['code']}'),
                        subtitle: Text(
                          '${store?['name'] ?? item['store_id']} · ${Formatters.currency((item['reward_cents'] as num?)?.toInt() ?? 0)}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            StatusBadge(
                              label: '${item['status']}',
                              tone: BadgeTone.info,
                              compact: true,
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Ações da indicação',
                              onSelected: (value) => handleAdminReferralAction(
                                context,
                                ref,
                                item,
                                value,
                              ),
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'APPROVED',
                                  child: Text('Aprovar'),
                                ),
                                PopupMenuItem(
                                  value: 'PAID',
                                  child: Text('Marcar paga'),
                                ),
                                PopupMenuItem(
                                  value: 'CANCELED',
                                  child: Text('Cancelar'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Excluir'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        );
  }
}

Future<void> showAdminReferralDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final stores = ref.read(adminStoresProvider).valueOrNull ?? [];
  var storeId = stores.isNotEmpty ? stores.first.id : '';
  final codeController = TextEditingController();
  final rewardController = TextEditingController(text: '0,00');
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Novo código de indicação'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: storeId.isEmpty ? null : storeId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Loja *'),
                items: stores
                    .map(
                      (store) => DropdownMenuItem(
                        value: store.id,
                        child: Text(
                          store.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setDialogState(() => storeId = value ?? storeId),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: codeController,
                decoration: const InputDecoration(
                  labelText: 'Código *',
                  hintText: 'EXEMPLO10',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: rewardController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Recompensa (R\$)',
                  prefixText: 'R\$ ',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Criar'),
          ),
        ],
      ),
    ),
  );
  if (result == true) {
    final repo = ref.read(adminRepositoryProvider);
    if (repo == null) return;
    try {
      await repo.createReferral(
        storeId: storeId,
        code: codeController.text.trim(),
        rewardCents: Formatters.parseCurrencyToCents(rewardController.text),
      );
      ref.invalidate(adminReferralsProvider);
      if (context.mounted) AppSnackbar.success(context, 'Código criado.');
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
    }
  }
  codeController.dispose();
  rewardController.dispose();
}

Future<void> handleAdminReferralAction(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> item,
  String action,
) async {
  final repo = ref.read(adminRepositoryProvider);
  if (repo == null) return;
  try {
    if (action == 'delete') {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'Excluir indicação?',
        message: 'O código ${item['code']} será removido.',
        confirmLabel: 'Excluir',
        destructive: true,
      );
      if (!confirmed) return;
      await repo.deleteReferral(item['id'] as String);
    } else {
      await repo.updateReferral(item['id'] as String, status: action);
    }
    ref.invalidate(adminReferralsProvider);
    if (context.mounted) AppSnackbar.success(context, 'Indicação atualizada.');
  } catch (error) {
    if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
  }
}

// ---------------------------------------------------------------------------
// Notifications / broadcast
// ---------------------------------------------------------------------------

class _AdminNotificationsTab extends ConsumerStatefulWidget {
  const _AdminNotificationsTab();

  @override
  ConsumerState<_AdminNotificationsTab> createState() =>
      _AdminNotificationsTabState();
}

class _AdminNotificationsTabState
    extends ConsumerState<_AdminNotificationsTab> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  String? _storeId;
  bool _sending = false;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stores = ref.watch(adminStoresProvider).valueOrNull ?? [];
    final history = ref.watch(adminBroadcastsProvider).valueOrNull ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel(
                label: 'Novo broadcast',
                icon: LucideIcons.send,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Título *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _bodyController,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'Mensagem *'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: _storeId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Destino'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('Todas as lojas'),
                  ),
                  ...stores.map(
                    (store) => DropdownMenuItem(
                      value: store.id,
                      child: Text(store.name, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: (value) => setState(() => _storeId = value),
              ),
              const SizedBox(height: 12),
              GradientButton(
                label: 'Enviar broadcast',
                icon: LucideIcons.send,
                expand: true,
                loading: _sending,
                onPressed: _send,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space5),
        const SectionLabel(
          label: 'Histórico de broadcasts',
          icon: LucideIcons.history,
        ),
        const SizedBox(height: AppTokens.space2),
        if (history.isEmpty)
          const AppCard(
            child: EmptyState(
              icon: LucideIcons.bell,
              title: 'Nenhum broadcast',
              message: 'As notificações enviadas aparecerão aqui.',
            ),
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: history.map((item) {
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  title: Text('${item['title'] ?? ''}'),
                  subtitle: Text(
                    '${item['body'] ?? ''} · ${_date(DateTime.tryParse(item['created_at'] as String? ?? ''))}',
                  ),
                );
              }).toList(),
            ),
          ),
      ],
    );
  }

  Future<void> _send() async {
    final repo = ref.read(adminRepositoryProvider);
    if (repo == null) return;
    if (_titleController.text.trim().isEmpty ||
        _bodyController.text.trim().isEmpty) {
      AppSnackbar.error(context, 'Informe título e mensagem.');
      return;
    }
    setState(() => _sending = true);
    try {
      final sent = await repo.sendBroadcast(
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
        storeId: _storeId,
      );
      ref.invalidate(adminBroadcastsProvider);
      if (mounted) {
        AppSnackbar.success(context, 'Broadcast enviado para $sent loja(s).');
        _titleController.clear();
        _bodyController.clear();
      }
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro: $error');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}

// ---------------------------------------------------------------------------
// Webhooks
// ---------------------------------------------------------------------------
// ---------------------------------------------------------------------------

class _AdminWebhooksTab extends ConsumerWidget {
  const _AdminWebhooksTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(adminWebhooksProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _AdminError('Erro ao carregar webhooks: $error'),
          data: (events) => events.isEmpty
              ? const AppCard(
                  child: EmptyState(
                    icon: LucideIcons.webhook,
                    title: 'Nenhum webhook',
                    message: 'Os eventos de pagamento aparecem aqui.',
                  ),
                )
              : AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: events.map((event) {
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        leading: const Icon(LucideIcons.webhook, size: 18),
                        title: Text(
                          '${event.provider} · ${event.eventType ?? event.eventId}',
                        ),
                        subtitle: Text(
                          '${_date(event.createdAt)}${event.error == null ? '' : ' · ${event.error}'}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            StatusBadge(
                              label: event.processedAt != null
                                  ? 'Processado'
                                  : event.error != null
                                  ? 'Erro'
                                  : 'Pendente',
                              tone: event.processedAt != null
                                  ? BadgeTone.success
                                  : event.error != null
                                  ? BadgeTone.danger
                                  : BadgeTone.warning,
                              compact: true,
                            ),
                            IconButton(
                              tooltip: 'Excluir evento',
                              onPressed: () async {
                                final repo = ref.read(adminRepositoryProvider);
                                if (repo == null) return;
                                final confirmed = await ConfirmDialog.show(
                                  context,
                                  title: 'Excluir evento?',
                                  message:
                                      'O evento ${event.eventId} será removido permanentemente.',
                                  confirmLabel: 'Excluir',
                                  destructive: true,
                                );
                                if (!confirmed) return;
                                await repo.deleteWebhook(event.id);
                                ref.invalidate(adminWebhooksProvider);
                                if (context.mounted) {
                                  AppSnackbar.success(
                                    context,
                                    'Evento excluído.',
                                  );
                                }
                              },
                              icon: const Icon(LucideIcons.trash2, size: 17),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
        );
  }
}

// ---------------------------------------------------------------------------
// Audit
// ---------------------------------------------------------------------------

class _AdminAuditTab extends ConsumerStatefulWidget {
  const _AdminAuditTab();

  @override
  ConsumerState<_AdminAuditTab> createState() => _AdminAuditTabState();
}

class _AdminAuditTabState extends ConsumerState<_AdminAuditTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final auditAsync = ref.watch(adminAuditProvider);
    return auditAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => _AdminError('Erro ao carregar auditoria: $error'),
      data: (entries) {
        final normalized = _search.trim().toLowerCase();
        final filtered = entries
            .where(
              (entry) =>
                  normalized.isEmpty ||
                  entry.action.toLowerCase().contains(normalized) ||
                  entry.entity.toLowerCase().contains(normalized) ||
                  (entry.entityId ?? '-').toLowerCase().contains(normalized),
            )
            .toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AdminToolbar(
              searchHint: 'Buscar ação, entidade ou ID...',
              onSearch: (value) => setState(() => _search = value),
            ),
            const SizedBox(height: AppTokens.space3),
            if (filtered.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: LucideIcons.scrollText,
                  title: 'Nenhum registro',
                  message: 'As ações administrativas aparecerão aqui.',
                ),
              )
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: filtered.map((entry) {
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: const Icon(LucideIcons.scrollText, size: 18),
                      title: Text('${entry.action} · ${entry.entity}'),
                      subtitle: Text(
                        '${entry.entityId ?? '-'} · ${_date(entry.createdAt)}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Excluir registro',
                            onPressed: () async {
                              final repo = ref.read(adminRepositoryProvider);
                              if (repo == null) return;
                              final confirmed = await ConfirmDialog.show(
                                context,
                                title: 'Excluir registro de auditoria?',
                                message:
                                    'O registro será removido permanentemente. A exclusão será auditada.',
                                confirmLabel: 'Excluir',
                                destructive: true,
                              );
                              if (!confirmed) return;
                              await repo.deleteAuditEntry(entry.id);
                              ref.invalidate(adminAuditProvider);
                              if (context.mounted) {
                                AppSnackbar.success(
                                  context,
                                  'Registro excluído.',
                                );
                              }
                            },
                            icon: const Icon(LucideIcons.trash2, size: 16),
                          ),
                          const Icon(LucideIcons.chevronRight, size: 16),
                        ],
                      ),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: Text('${entry.action} ${entry.entity}'),
                          content: SizedBox(
                            width: 600,
                            child: SingleChildScrollView(
                              child: SelectableText(
                                'Antes:\n${const JsonEncoder.withIndent('  ').convert(entry.before)}\n\nDepois:\n${const JsonEncoder.withIndent('  ').convert(entry.after)}',
                              ),
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Fechar'),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Integrations
// ---------------------------------------------------------------------------

class _AdminIntegrationsTab extends ConsumerWidget {
  const _AdminIntegrationsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(adminIntegrationsProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) =>
              _AdminError('Erro ao carregar integrações: $error'),
          data: (status) => AppCard(
            child: Column(
              children: [
                _IntegrationRow(
                  name: 'Kiwify checkout',
                  description: 'Links de checkout e ofertas',
                  configured: status.kiwifyConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Kiwify webhook',
                  description: 'Assinatura HMAC do webhook',
                  configured: status.kiwifyWebhookConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Mercado Pago checkout',
                  description: 'Checkout Pro via Edge Function',
                  configured: status.mercadoPagoConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Mercado Pago webhook',
                  description: 'Assinatura x-signature e liberacao automatica',
                  configured: status.mercadoPagoWebhookConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Mercado Pago sandbox',
                  description: status.mercadoPagoTestStoreConfigured
                      ? 'Ambiente ${status.mercadoPagoEnvironment} com loja de teste'
                      : 'Loja de teste nao configurada',
                  configured: status.mercadoPagoTestStoreConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Gemini / IA',
                  description: 'Assistente e anúncios',
                  configured: status.geminiConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Infosimples / IMEI',
                  description: 'Consulta oficial de IMEI',
                  configured: status.infosimplesConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Telegram',
                  description: 'Bot de alertas',
                  configured: status.telegramConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Radar OLX (RapidAPI grátis)',
                  description:
                      'RAPIDAPI_KEY + actor OLX (1.000 chamadas/mês grátis)',
                  configured: status.olxConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Radar Facebook (RapidAPI grA�tis)',
                  description:
                      'RAPIDAPI_KEY + actor Facebook (200 chamadas/mA�s grA�tis)',
                  configured: status.facebookConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Radar Mercado Livre (API oficial)',
                  description:
                      'MERCADOLIVRE_CLIENT_ID/SECRET ou ACCESS_TOKEN (grA�tis)',
                  configured: status.mercadoLivreConfigured,
                ),
                const Divider(height: 20),
                _IntegrationRow(
                  name: 'Supabase Storage',
                  description: 'Imagens e documentos',
                  configured: status.supabaseStorage,
                ),
                const SizedBox(height: 12),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Secrets são write-only: você pode cadastrar pela UI, mas nunca são exibidos de volta.',
                  ),
                ),
                const SizedBox(height: 12),
                GradientButton(
                  label: 'Configurar secrets',
                  icon: LucideIcons.keyRound,
                  onPressed: () => showAdminSecretsDialog(context, ref),
                ),
              ],
            ),
          ),
        );
  }
}

Future<void> showAdminSecretsDialog(BuildContext context, WidgetRef ref) async {
  final fields = <String, TextEditingController>{
    'GEMINI_API_KEY': TextEditingController(),
    'INFOSIMPLES_TOKEN': TextEditingController(),
    'TELEGRAM_BOT_TOKEN': TextEditingController(),
    'TELEGRAM_INTERNAL_SECRET': TextEditingController(),
    'RAPIDAPI_KEY': TextEditingController(),
    'APIFY_TOKEN': TextEditingController(),
    'OLX_ACTOR_ID': TextEditingController(),
    'FACEBOOK_ACTOR_ID': TextEditingController(),
    'MERCADOLIVRE_CLIENT_ID': TextEditingController(),
    'MERCADOLIVRE_CLIENT_SECRET': TextEditingController(),
    'MERCADOLIVRE_ACCESS_TOKEN': TextEditingController(),
    'KIWIFY_WEBHOOK_TOKEN': TextEditingController(),
    'KIWIFY_CLIENT_SECRET': TextEditingController(),
    'KIWIFY_ACCOUNT_ID': TextEditingController(),
    'MERCADOPAGO_ACCESS_TOKEN': TextEditingController(),
    'MERCADOPAGO_WEBHOOK_SECRET': TextEditingController(),
    'MERCADOPAGO_WEBHOOK_URL_TOKEN': TextEditingController(),
    'MERCADOPAGO_PUBLIC_KEY': TextEditingController(),
    'MERCADOPAGO_TEST_STORE_ID': TextEditingController(),
    'MERCADOPAGO_ENV': TextEditingController(),
    'MIXPANEL_TOKEN': TextEditingController(),
  };
  final labels = <String, String>{
    'GEMINI_API_KEY': 'Gemini / IA',
    'INFOSIMPLES_TOKEN': 'Infosimples / IMEI',
    'TELEGRAM_BOT_TOKEN': 'Telegram bot token',
    'TELEGRAM_INTERNAL_SECRET': 'Telegram internal secret',
    'RAPIDAPI_KEY': 'RapidAPI key (Radar grátis)',
    'APIFY_TOKEN': 'Apify token (legado)',
    'OLX_ACTOR_ID': 'Actor ID da OLX (legado Apify)',
    'FACEBOOK_ACTOR_ID': 'Actor ID do Facebook (legado Apify)',
    'MERCADOLIVRE_CLIENT_ID': 'Mercado Livre client ID (Radar grA�tis)',
    'MERCADOLIVRE_CLIENT_SECRET': 'Mercado Livre client secret (Radar grA�tis)',
    'MERCADOLIVRE_ACCESS_TOKEN': 'Mercado Livre access token (opcional)',
    'KIWIFY_WEBHOOK_TOKEN': 'Kiwify webhook token',
    'KIWIFY_CLIENT_SECRET': 'Kiwify client secret',
    'KIWIFY_ACCOUNT_ID': 'Kiwify account ID',
    'MERCADOPAGO_ACCESS_TOKEN': 'Mercado Pago access token',
    'MERCADOPAGO_WEBHOOK_SECRET': 'Mercado Pago webhook secret',
    'MERCADOPAGO_WEBHOOK_URL_TOKEN': 'Mercado Pago webhook URL token',
    'MERCADOPAGO_PUBLIC_KEY': 'Mercado Pago public key',
    'MERCADOPAGO_TEST_STORE_ID': 'Mercado Pago test store ID',
    'MERCADOPAGO_ENV': 'Mercado Pago ambiente (test/production)',
    'MIXPANEL_TOKEN': 'Mixpanel token',
  };
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Configurar secrets'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Preencha apenas os que deseja alterar. Os valores não são exibidos depois.',
                ),
              ),
              const SizedBox(height: 12),
              ...fields.entries.map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: entry.value,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: labels[entry.key],
                      hintText: 'Deixe vazio para manter o valor atual',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
  if (result == true) {
    final repo = ref.read(adminRepositoryProvider);
    if (repo == null) return;
    var updated = 0;
    try {
      for (final entry in fields.entries) {
        final value = entry.value.text.trim();
        if (value.isEmpty) continue;
        await repo.setIntegrationSecret(entry.key, value);
        updated++;
      }
      ref.invalidate(adminIntegrationsProvider);
      if (context.mounted) {
        AppSnackbar.success(context, '$updated secret(s) atualizado(s).');
      }
    } catch (error) {
      if (context.mounted) {
        AppSnackbar.error(context, 'Erro ao salvar secrets: $error');
      }
    }
  }
  for (final controller in fields.values) {
    controller.dispose();
  }
}

class _IntegrationRow extends StatelessWidget {
  const _IntegrationRow({
    required this.name,
    required this.description,
    required this.configured,
  });

  final String name;
  final String description;
  final bool configured;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          configured ? LucideIcons.checkCircle2 : LucideIcons.alertTriangle,
          size: 18,
          color: configured ? context.palette.primary : context.palette.warning,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: Theme.of(context).textTheme.titleSmall),
              Text(description, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        StatusBadge(
          label: configured ? 'Configurado' : 'Pendente',
          tone: configured ? BadgeTone.success : BadgeTone.warning,
          compact: true,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Settings
// ---------------------------------------------------------------------------

class _AdminSettingsTab extends ConsumerStatefulWidget {
  const _AdminSettingsTab();

  @override
  ConsumerState<_AdminSettingsTab> createState() => _AdminSettingsTabState();
}

class _AdminSettingsTabState extends ConsumerState<_AdminSettingsTab> {
  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(adminSettingsProvider);
    return settingsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) =>
          _AdminError('Erro ao carregar configurações: $error'),
      data: (settings) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Configurações da plataforma (app_settings)'),
              ),
              GradientButton(
                label: 'Nova chave',
                icon: LucideIcons.plus,
                onPressed: () => showAdminSettingDialog(context, ref),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space3),
          if (settings.isEmpty)
            const AppCard(
              child: EmptyState(
                icon: LucideIcons.settings,
                title: 'Nenhuma configuração',
                message: 'Adicione a primeira chave.',
              ),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: settings.map((setting) {
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    title: Text(setting.key),
                    subtitle: Text(
                      const JsonEncoder.withIndent('  ').convert(setting.value),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Ações da configuração',
                      onSelected: (value) => handleAdminSettingAction(
                        context,
                        ref,
                        setting,
                        value,
                      ),
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'edit', child: Text('Editar')),
                        PopupMenuItem(value: 'delete', child: Text('Excluir')),
                      ],
                    ),
                    onTap: () =>
                        showAdminSettingDialog(context, ref, setting: setting),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> showAdminSettingDialog(
  BuildContext context,
  WidgetRef ref, {
  AdminAppSetting? setting,
}) async {
  final keyController = TextEditingController(text: setting?.key ?? '');
  final valueController = TextEditingController(
    text: setting == null
        ? '{}'
        : const JsonEncoder.withIndent('  ').convert(setting.value),
  );
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(
        setting == null ? 'Nova configuração' : 'Editar configuração',
      ),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: keyController,
              enabled: setting == null,
              decoration: const InputDecoration(labelText: 'Chave *'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: valueController,
              minLines: 6,
              maxLines: 12,
              decoration: const InputDecoration(labelText: 'Valor JSON *'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Salvar'),
        ),
      ],
    ),
  );
  if (result == true) {
    final repo = ref.read(adminRepositoryProvider);
    if (repo == null) return;
    try {
      final parsed = jsonDecode(valueController.text.trim());
      if (parsed is! Map) {
        throw const FormatException('O valor deve ser um objeto JSON.');
      }
      await repo.upsertSetting(
        keyController.text.trim(),
        Map<String, dynamic>.from(parsed),
      );
      ref.invalidate(adminSettingsProvider);
      if (context.mounted) AppSnackbar.success(context, 'Configuração salva.');
    } catch (error) {
      if (context.mounted) AppSnackbar.error(context, 'JSON inválido: $error');
    }
  }
  keyController.dispose();
  valueController.dispose();
}

Future<void> handleAdminSettingAction(
  BuildContext context,
  WidgetRef ref,
  AdminAppSetting setting,
  String action,
) async {
  final repo = ref.read(adminRepositoryProvider);
  if (repo == null) return;
  if (action == 'edit') {
    await showAdminSettingDialog(context, ref, setting: setting);
    return;
  }
  final confirmed = await ConfirmDialog.show(
    context,
    title: 'Excluir configuração?',
    message: 'A chave ${setting.key} será removida.',
    confirmLabel: 'Excluir',
    destructive: true,
  );
  if (!confirmed) return;
  try {
    await repo.deleteSetting(setting.key);
    ref.invalidate(adminSettingsProvider);
    if (context.mounted) AppSnackbar.success(context, 'Configuração excluída.');
  } catch (error) {
    if (context.mounted) AppSnackbar.error(context, 'Erro: $error');
  }
}

// ---------------------------------------------------------------------------
// Shared widgets
// ---------------------------------------------------------------------------

class _AdminCsvButton extends StatelessWidget {
  const _AdminCsvButton({required this.filename, required this.rows});

  final String filename;
  final List<List<Object?>> rows;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () => exportCsv(context, filename, rows),
      icon: const Icon(LucideIcons.download, size: 16),
      label: const Text('CSV'),
    );
  }
}

class _AdminToolbar extends StatelessWidget {
  const _AdminToolbar({
    required this.searchHint,
    required this.onSearch,
    this.action,
  });

  final String searchHint;
  final ValueChanged<String> onSearch;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final field = TextField(
          onChanged: onSearch,
          decoration: InputDecoration(
            hintText: searchHint,
            prefixIcon: const Icon(LucideIcons.search, size: 18),
          ),
        );
        if (constraints.maxWidth < 700) {
          return Column(
            children: [
              field,
              if (action != null) ...[
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: action),
              ],
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: field),
            if (action != null) ...[const SizedBox(width: 12), action!],
          ],
        );
      },
    );
  }
}

class _AdminError extends StatelessWidget {
  const _AdminError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          Icon(LucideIcons.alertTriangle, color: context.palette.danger),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

String _date(DateTime? value) =>
    value == null ? '-' : Formatters.dateTime(value);
