import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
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

class AcademyAdminPage extends ConsumerStatefulWidget {
  const AcademyAdminPage({super.key});

  @override
  ConsumerState<AcademyAdminPage> createState() => _AcademyAdminPageState();
}

class _AcademyAdminPageState extends ConsumerState<AcademyAdminPage> {
  int _tab = 0;
  String? _contentCourseId;

  static const _tabs = [
    'Visão geral',
    'Cursos',
    'Categorias',
    'Instrutores',
    'Conteúdo',
    'Matrículas',
    'Questionários',
    'Certificados',
    'Avaliações',
    'Vídeos',
  ];

  bool _isAdmin() => ref.read(authStateProvider).user?.isPlatformAdmin == true;

  void _invalidate() {
    ref.invalidate(academyAdminDashboardProvider);
    ref.invalidate(academyAdminRefsProvider);
    for (final entity in const [
      'academy_courses',
      'academy_categories',
      'academy_instructors',
      'academy_modules',
      'academy_lessons',
      'academy_lesson_materials',
      'academy_video_assets',
      'academy_enrollments',
      'academy_orders',
      'academy_reviews',
      'academy_quizzes',
      'academy_quiz_questions',
      'academy_quiz_options',
      'academy_certificates',
      'academy_audit_logs',
    ]) {
      ref.invalidate(academyAdminListProvider(entity));
    }
    if (_contentCourseId != null) {
      ref.invalidate(academyAdminCourseContentProvider(_contentCourseId!));
    }
    ref.invalidate(academyCatalogProvider);
    ref.invalidate(academyCategoriesProvider);
    ref.invalidate(academyFeaturedCoursesProvider);
    ref.invalidate(academyFreeCoursesProvider);
    ref.invalidate(academyPaidCoursesProvider);
    ref.invalidate(academyCourseDetailProvider);
  }

  Future<bool> _save(
    String entity,
    Map<String, dynamic> values, {
    String? id,
    String message = 'Registro salvo.',
  }) async {
    try {
      await ref
          .read(academyRepositoryProvider)
          .adminSave(entity, values, id: id);
      _invalidate();
      if (mounted) AppSnackbar.success(context, message);
      return true;
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
      return false;
    }
  }

  Future<void> _delete(String entity, String id, String label) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Excluir registro',
      message: 'Deseja excluir "$label"? Esta ação não pode ser desfeita.',
      confirmLabel: 'Excluir',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await ref.read(academyRepositoryProvider).adminDelete(entity, id);
      _invalidate();
      if (mounted) AppSnackbar.success(context, 'Registro excluído.');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }

  Future<void> _publish(String courseId, String status) async {
    try {
      await ref.read(academyRepositoryProvider).adminPublish(courseId, status);
      _invalidate();
      if (mounted) AppSnackbar.success(context, 'Status do curso atualizado.');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }

  Future<void> _reorder(String entity, String id, String direction) async {
    try {
      await ref
          .read(academyRepositoryProvider)
          .adminReorder(entity, id, direction);
      _invalidate();
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }

  Future<void> _reviewStatus(String reviewId, String status) async {
    try {
      await ref
          .read(academyRepositoryProvider)
          .adminReviewStatus(reviewId, status);
      _invalidate();
      if (mounted) AppSnackbar.success(context, 'Avaliação atualizada.');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }

  Future<void> _revokeCertificate(String certificateId, bool revoke) async {
    try {
      await ref
          .read(academyRepositoryProvider)
          .adminRevokeCertificate(certificateId, revoke: revoke);
      _invalidate();
      if (mounted) {
        AppSnackbar.success(
          context,
          revoke ? 'Certificado revogado.' : 'Certificado restaurado.',
        );
      }
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }

  Future<void> _enrollmentStatus(String enrollmentId, String status) async {
    try {
      await ref
          .read(academyRepositoryProvider)
          .adminEnrollmentStatus(enrollmentId, status);
      _invalidate();
      if (mounted) AppSnackbar.success(context, 'Matrícula atualizada.');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }

  Future<void> _videoAction(
    Future<void> Function() action, {
    String? success,
  }) async {
    try {
      await action();
      _invalidate();
      if (mounted && success != null) AppSnackbar.success(context, success);
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAdmin()) {
      return PageScaffold(
        child: AppCard(
          child: EmptyState(
            icon: LucideIcons.lock,
            title: 'Acesso restrito',
            message:
                'A administração da Academy é exclusiva para administradores da plataforma.',
            actionLabel: 'Voltar',
            onAction: () => context.go('/'),
          ),
        ),
      );
    }

    final refs =
        ref.watch(academyAdminRefsProvider).valueOrNull ??
        const <String, dynamic>{};

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Administração de Cursos',
            subtitle:
                'Cursos, conteúdo, alunos, vídeos e certificados da Academy.',
            breadcrumb: TextButton.icon(
              onPressed: () => context.go('/admin'),
              icon: const Icon(LucideIcons.arrowLeft, size: 16),
              label: const Text('Painel administrativo'),
            ),
            actions: [
              OutlinedButton.icon(
                onPressed: _invalidate,
                icon: const Icon(LucideIcons.refreshCw, size: 16),
                label: const Text('Atualizar'),
              ),
              FilledButton.icon(
                onPressed: () => context.go('/cursos'),
                icon: const Icon(LucideIcons.graduationCap, size: 16),
                label: const Text('Ver Academy'),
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
            0 => _overviewTab(),
            1 => _coursesTab(refs),
            2 => _categoriesTab(),
            3 => _instructorsTab(),
            4 => _contentTab(refs),
            5 => _enrollmentsTab(refs),
            6 => _quizzesTab(refs),
            7 => _certificatesTab(refs),
            8 => _reviewsTab(refs),
            _ => _videosTab(refs),
          },
          const SizedBox(height: AppTokens.space4),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Visão geral
  // -------------------------------------------------------------------------

  Widget _overviewTab() {
    final dashboard = ref.watch(academyAdminDashboardProvider);
    return dashboard.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppTokens.space10),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => _error('Erro ao carregar o dashboard: $error'),
      data: (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ResponsiveGrid(
            mobile: 2,
            tablet: 2,
            desktop: 4,
            children: [
              StatCard(
                label: 'Cursos publicados',
                value: '${data.publishedCourses}',
                footer: '${data.courses} no total',
                icon: LucideIcons.bookOpen,
              ),
              StatCard(
                label: 'Alunos',
                value: '${data.students}',
                footer: '${data.activeEnrollments} matrículas ativas',
                icon: LucideIcons.users,
              ),
              StatCard(
                label: 'Receita simulada',
                value: Formatters.currency(data.revenueCents),
                footer: '30d: ${Formatters.currency(data.revenue30dCents)}',
                icon: LucideIcons.wallet,
              ),
              StatCard(
                label: 'Conclusão',
                value: '${data.completionRate.toStringAsFixed(1)}%',
                footer: '${data.completedEnrollments} concluídas',
                icon: LucideIcons.trendingUp,
                valueColor: context.palette.primary,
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
                label: 'Certificados',
                value: '${data.certificates}',
                footer: 'emitidos e válidos',
                icon: LucideIcons.award,
              ),
              StatCard(
                label: 'Avaliações',
                value: '${data.reviews}',
                footer: '${data.pendingReviews} pendentes',
                icon: LucideIcons.star,
                valueColor: data.pendingReviews > 0
                    ? context.palette.warning
                    : null,
              ),
              StatCard(
                label: 'Vídeos processando',
                value: '${data.videosProcessing}',
                footer: '${data.videosFailed} com falha',
                icon: LucideIcons.video,
                valueColor: data.videosFailed > 0
                    ? context.palette.danger
                    : null,
              ),
              StatCard(
                label: 'Instrutores',
                value: '${data.instructors}',
                footer: '${data.categories} categorias',
                icon: LucideIcons.userCheck,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space5),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 980;
              final recent = AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionLabel(
                      label: 'Matrículas recentes',
                      icon: LucideIcons.users,
                    ),
                    const SizedBox(height: AppTokens.space3),
                    if (data.recentEnrollments.isEmpty)
                      Text(
                        'Nenhuma matrícula registrada.',
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    else
                      ...data.recentEnrollments.map(
                        (row) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.playCircle,
                                size: 15,
                                color: context.palette.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${row['student_name'] ?? 'Aluno'} · ${row['course_title'] ?? 'Curso'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              Text(
                                '${(num.tryParse('${row['progress_percent'] ?? 0}') ?? 0).round()}%',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
              final top = AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionLabel(
                      label: 'Cursos mais procurados',
                      icon: LucideIcons.trendingUp,
                    ),
                    const SizedBox(height: AppTokens.space3),
                    if (data.topCourses.isEmpty)
                      Text(
                        'Sem dados suficientes.',
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    else
                      ...data.topCourses.map(
                        (row) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${row['title'] ?? 'Curso'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                              StatusBadge(
                                label: '${row['enrollments'] ?? 0} alunos',
                                tone: BadgeTone.info,
                                compact: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
              final audit = AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionLabel(
                      label: 'Auditoria recente',
                      icon: LucideIcons.history,
                    ),
                    const SizedBox(height: AppTokens.space3),
                    if (data.recentAudit.isEmpty)
                      Text(
                        'Nenhuma ação registrada.',
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    else
                      ...data.recentAudit
                          .take(6)
                          .map(
                            (row) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                '${row['action']} · ${row['entity']}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ),
                  ],
                ),
              );
              if (!wide) {
                return Column(
                  children: [
                    recent,
                    const SizedBox(height: AppTokens.space3),
                    top,
                    const SizedBox(height: AppTokens.space3),
                    audit,
                  ],
                );
              }
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: recent),
                      const SizedBox(width: AppTokens.space3),
                      Expanded(child: top),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space3),
                  audit,
                ],
              );
            },
          ),
          const SizedBox(height: AppTokens.space4),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              GradientButton(
                label: 'Gerenciar cursos',
                icon: LucideIcons.bookOpen,
                onPressed: () => setState(() => _tab = 1),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _tab = 5),
                icon: const Icon(LucideIcons.users, size: 16),
                label: const Text('Ver matrículas'),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _tab = 9),
                icon: const Icon(LucideIcons.video, size: 16),
                label: const Text('Vídeos'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Cursos
  // -------------------------------------------------------------------------

  Widget _coursesTab(Map<String, dynamic> refs) {
    final async = ref.watch(academyAdminListProvider('academy_courses'));
    final categories = _mapList(refs['categories']);
    final instructors = _mapList(refs['instructors']);
    return _AdminListShell(
      title: 'Cursos',
      subtitle: 'Publique, despublice, arquive e organize o catálogo.',
      addLabel: 'Novo curso',
      onAdd: () => _openForm(
        title: 'Novo curso',
        fields: _courseFields(refs),
        initial: const {
          'status': 'draft',
          'level': 'beginner',
          'language': 'pt-BR',
          'is_free': false,
          'featured': false,
          'certificate_enabled': true,
          'price_cents': 0,
          'workload_minutes': 0,
        },
        onSubmit: (values) => _save('academy_courses', values),
      ),
      async: async,
      emptyMessage: 'Nenhum curso cadastrado ainda.',
      itemBuilder: (row) {
        final id = _str(row['id']);
        final status = _str(row['status'], fallback: 'draft');
        final categoryName = _lookup(
          categories,
          _str(row['category_id']),
          'name',
        );
        final instructorName = _lookup(
          instructors,
          _str(row['instructor_id']),
          'name',
        );
        return _AdminRowCard(
          icon: LucideIcons.bookOpen,
          title: _str(row['title'], fallback: 'Curso'),
          subtitle: [
            if (categoryName != null) categoryName,
            if (instructorName != null) instructorName,
            _bool(row['is_free'])
                ? 'Gratuito'
                : Formatters.currency(_int(row['price_cents'])),
            '${_int(row['workload_minutes'])} min',
          ].join(' · '),
          badges: [
            _statusBadge(status),
            if (_bool(row['featured']))
              const StatusBadge(
                label: 'DESTAQUE',
                tone: BadgeTone.warning,
                compact: true,
              ),
          ],
          actions: [
            _action(
              'Editar',
              LucideIcons.pencil,
              () => _openForm(
                title: 'Editar curso',
                fields: _courseFields(refs),
                initial: row,
                onSubmit: (values) => _save('academy_courses', values, id: id),
              ),
            ),
            _action('Conteúdo', LucideIcons.listVideo, () {
              setState(() {
                _contentCourseId = id;
                _tab = 4;
              });
            }),
            if (status != 'published')
              _action(
                'Publicar',
                LucideIcons.eye,
                () => _publish(id, 'published'),
              ),
            if (status == 'published')
              _action(
                'Despublicar',
                LucideIcons.eyeOff,
                () => _publish(id, 'draft'),
              ),
            if (status != 'archived')
              _action(
                'Arquivar',
                LucideIcons.archive,
                () => _publish(id, 'archived'),
              ),
            _action(
              'Excluir',
              LucideIcons.trash2,
              () => _delete('academy_courses', id, _str(row['title'])),
              danger: true,
            ),
          ],
        );
      },
    );
  }

  List<_FormField> _courseFields(Map<String, dynamic> refs) => [
    const _FormField(key: 'title', label: 'Título', required: true),
    const _FormField(key: 'slug', label: 'Slug (opcional)'),
    const _FormField(key: 'subtitle', label: 'Subtítulo'),
    const _FormField(
      key: 'description',
      label: 'Descrição',
      type: _FieldType.multiline,
    ),
    const _FormField(key: 'cover_url', label: 'URL da capa'),
    _FormField(
      key: 'category_id',
      label: 'Categoria',
      type: _FieldType.dropdown,
      options: _refOptions(refs['categories'], 'name'),
    ),
    _FormField(
      key: 'instructor_id',
      label: 'Instrutor',
      type: _FieldType.dropdown,
      options: _refOptions(refs['instructors'], 'name'),
    ),
    const _FormField(
      key: 'level',
      label: 'Nível',
      type: _FieldType.dropdown,
      defaultValue: 'beginner',
      options: [
        _FormOption('beginner', 'Iniciante'),
        _FormOption('intermediate', 'Intermediário'),
        _FormOption('advanced', 'Avançado'),
      ],
    ),
    const _FormField(key: 'language', label: 'Idioma', defaultValue: 'pt-BR'),
    const _FormField(
      key: 'price_cents',
      label: 'Preço',
      type: _FieldType.money,
    ),
    const _FormField(
      key: 'is_free',
      label: 'Curso gratuito',
      type: _FieldType.boolean,
      defaultValue: false,
    ),
    const _FormField(
      key: 'status',
      label: 'Status',
      type: _FieldType.dropdown,
      defaultValue: 'draft',
      options: [
        _FormOption('draft', 'Rascunho'),
        _FormOption('published', 'Publicado'),
        _FormOption('archived', 'Arquivado'),
      ],
    ),
    const _FormField(
      key: 'featured',
      label: 'Curso em destaque',
      type: _FieldType.boolean,
      defaultValue: false,
    ),
    const _FormField(
      key: 'workload_minutes',
      label: 'Carga horária (min)',
      type: _FieldType.number,
    ),
    const _FormField(
      key: 'certificate_enabled',
      label: 'Emite certificado',
      type: _FieldType.boolean,
      defaultValue: true,
    ),
  ];

  // -------------------------------------------------------------------------
  // Categorias
  // -------------------------------------------------------------------------

  Widget _categoriesTab() {
    final async = ref.watch(academyAdminListProvider('academy_categories'));
    return _AdminListShell(
      title: 'Categorias',
      subtitle: 'Organize o catálogo por temas.',
      addLabel: 'Nova categoria',
      onAdd: () => _openForm(
        title: 'Nova categoria',
        fields: _categoryFields,
        initial: const {'active': true, 'sort_order': 0},
        onSubmit: (values) => _save('academy_categories', values),
      ),
      async: async,
      emptyMessage: 'Nenhuma categoria cadastrada.',
      itemBuilder: (row) {
        final id = _str(row['id']);
        return _AdminRowCard(
          icon: LucideIcons.tag,
          title: _str(row['name'], fallback: 'Categoria'),
          subtitle: '${_str(row['slug'])} · ${_str(row['description'])}',
          badges: [
            StatusBadge(
              label: _bool(row['active'], fallback: true) ? 'ATIVA' : 'INATIVA',
              tone: _bool(row['active'], fallback: true)
                  ? BadgeTone.success
                  : BadgeTone.neutral,
              compact: true,
            ),
          ],
          actions: [
            _action(
              'Editar',
              LucideIcons.pencil,
              () => _openForm(
                title: 'Editar categoria',
                fields: _categoryFields,
                initial: row,
                onSubmit: (values) =>
                    _save('academy_categories', values, id: id),
              ),
            ),
            _action(
              'Excluir',
              LucideIcons.trash2,
              () => _delete('academy_categories', id, _str(row['name'])),
              danger: true,
            ),
          ],
        );
      },
    );
  }

  static const _categoryFields = [
    _FormField(key: 'name', label: 'Nome', required: true),
    _FormField(key: 'slug', label: 'Slug (opcional)'),
    _FormField(
      key: 'description',
      label: 'Descrição',
      type: _FieldType.multiline,
    ),
    _FormField(key: 'icon', label: 'Ícone (nome Lucide)'),
    _FormField(key: 'sort_order', label: 'Ordem', type: _FieldType.number),
    _FormField(
      key: 'active',
      label: 'Ativa',
      type: _FieldType.boolean,
      defaultValue: true,
    ),
  ];

  // -------------------------------------------------------------------------
  // Instrutores
  // -------------------------------------------------------------------------

  Widget _instructorsTab() {
    final async = ref.watch(academyAdminListProvider('academy_instructors'));
    return _AdminListShell(
      title: 'Instrutores',
      subtitle: 'Quem assina os cursos da Academy.',
      addLabel: 'Novo instrutor',
      onAdd: () => _openForm(
        title: 'Novo instrutor',
        fields: _instructorFields,
        initial: const {'active': true, 'sort_order': 0},
        onSubmit: (values) => _save('academy_instructors', values),
      ),
      async: async,
      emptyMessage: 'Nenhum instrutor cadastrado.',
      itemBuilder: (row) {
        final id = _str(row['id']);
        return _AdminRowCard(
          icon: LucideIcons.userCheck,
          title: _str(row['name'], fallback: 'Instrutor'),
          subtitle: '${_str(row['title'])} · ${_str(row['email'])}',
          badges: [
            StatusBadge(
              label: _bool(row['active'], fallback: true) ? 'ATIVO' : 'INATIVO',
              tone: _bool(row['active'], fallback: true)
                  ? BadgeTone.success
                  : BadgeTone.neutral,
              compact: true,
            ),
          ],
          actions: [
            _action(
              'Editar',
              LucideIcons.pencil,
              () => _openForm(
                title: 'Editar instrutor',
                fields: _instructorFields,
                initial: row,
                onSubmit: (values) =>
                    _save('academy_instructors', values, id: id),
              ),
            ),
            _action(
              'Excluir',
              LucideIcons.trash2,
              () => _delete('academy_instructors', id, _str(row['name'])),
              danger: true,
            ),
          ],
        );
      },
    );
  }

  static const _instructorFields = [
    _FormField(key: 'name', label: 'Nome', required: true),
    _FormField(key: 'slug', label: 'Slug (opcional)'),
    _FormField(key: 'title', label: 'Cargo / especialidade'),
    _FormField(key: 'bio', label: 'Bio', type: _FieldType.multiline),
    _FormField(key: 'avatar_url', label: 'URL do avatar'),
    _FormField(key: 'email', label: 'E-mail'),
    _FormField(key: 'user_id', label: 'ID do usuário (auth)'),
    _FormField(key: 'sort_order', label: 'Ordem', type: _FieldType.number),
    _FormField(
      key: 'active',
      label: 'Ativo',
      type: _FieldType.boolean,
      defaultValue: true,
    ),
  ];

  // -------------------------------------------------------------------------
  // Conteúdo do curso
  // -------------------------------------------------------------------------

  Widget _contentTab(Map<String, dynamic> refs) {
    final courses = _mapList(refs['courses']);
    if (courses.isEmpty) {
      return AppCard(
        child: EmptyState(
          icon: LucideIcons.bookOpen,
          title: 'Crie um curso primeiro',
          message:
              'Cadastre um curso para adicionar módulos, aulas, materiais e vídeos.',
          actionLabel: 'Ir para cursos',
          onAction: () => setState(() => _tab = 1),
        ),
      );
    }
    final courseIds = courses.map((course) => _str(course['id'])).toList();
    if (_contentCourseId == null || !courseIds.contains(_contentCourseId)) {
      _contentCourseId = courseIds.first;
    }
    final courseId = _contentCourseId!;
    final content = ref.watch(academyAdminCourseContentProvider(courseId));
    final course = courses.firstWhere(
      (item) => _str(item['id']) == courseId,
      orElse: () => courses.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: courseId,
                  decoration: const InputDecoration(labelText: 'Curso'),
                  items: courses
                      .map(
                        (item) => DropdownMenuItem(
                          value: _str(item['id']),
                          child: Text(
                            '${_str(item['title'])} (${_str(item['status'], fallback: 'draft')})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _contentCourseId = value);
                  },
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: () => _openForm(
                  title: 'Novo módulo',
                  fields: _moduleFields,
                  initial: {
                    'course_id': courseId,
                    'sort_order':
                        _mapList(content.valueOrNull?['modules']).length + 1,
                  },
                  onSubmit: (values) => _save('academy_modules', {
                    ...values,
                    'course_id': courseId,
                  }),
                ),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: const Text('Módulo'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space3),
        content.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppTokens.space10),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => _error(error.toString()),
          data: (data) {
            final modules = _mapList(data['modules']);
            final lessons = _mapList(data['lessons']);
            final materials = _mapList(data['materials']);
            final videos = _mapList(data['videos']);
            if (modules.isEmpty) {
              return AppCard(
                child: EmptyState(
                  icon: LucideIcons.layers,
                  title: 'Curso sem módulos',
                  message:
                      'Crie o primeiro módulo de "${_str(course['title'])}".',
                  actionLabel: 'Criar módulo',
                  onAction: () => _openForm(
                    title: 'Novo módulo',
                    fields: _moduleFields,
                    initial: {'course_id': courseId, 'sort_order': 1},
                    onSubmit: (values) => _save('academy_modules', {
                      ...values,
                      'course_id': courseId,
                    }),
                  ),
                ),
              );
            }
            return Column(
              children: modules.asMap().entries.map((entry) {
                final module = entry.value;
                final moduleId = _str(module['id']);
                final moduleLessons = lessons
                    .where((lesson) => _str(lesson['module_id']) == moduleId)
                    .toList();
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppTokens.space3),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              LucideIcons.layers,
                              size: 17,
                              color: context.palette.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _str(module['title'], fallback: 'Módulo'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            _iconAction(
                              'Subir',
                              LucideIcons.arrowUp,
                              () => _reorder('academy_modules', moduleId, 'up'),
                            ),
                            _iconAction(
                              'Descer',
                              LucideIcons.arrowDown,
                              () =>
                                  _reorder('academy_modules', moduleId, 'down'),
                            ),
                            _iconAction(
                              'Editar',
                              LucideIcons.pencil,
                              () => _openForm(
                                title: 'Editar módulo',
                                fields: _moduleFields,
                                initial: module,
                                onSubmit: (values) => _save(
                                  'academy_modules',
                                  values,
                                  id: moduleId,
                                ),
                              ),
                            ),
                            _iconAction(
                              'Excluir',
                              LucideIcons.trash2,
                              () => _delete(
                                'academy_modules',
                                moduleId,
                                _str(module['title']),
                              ),
                              danger: true,
                            ),
                          ],
                        ),
                        if (_str(module['description']).isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            _str(module['description']),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: AppTokens.space3),
                        if (moduleLessons.isEmpty)
                          Text(
                            'Nenhuma aula neste módulo.',
                            style: Theme.of(context).textTheme.bodySmall,
                          )
                        else
                          ...moduleLessons.asMap().entries.map((lessonEntry) {
                            final lesson = lessonEntry.value;
                            final lessonId = _str(lesson['id']);
                            final lessonMaterials = materials
                                .where(
                                  (material) =>
                                      _str(material['lesson_id']) == lessonId,
                                )
                                .toList();
                            final video = videos
                                .where(
                                  (item) => _str(item['lesson_id']) == lessonId,
                                )
                                .firstOrNull;
                            return _LessonAdminRow(
                              lesson: lesson,
                              materials: lessonMaterials,
                              video: video,
                              courseId: courseId,
                              onMoveUp: () =>
                                  _reorder('academy_lessons', lessonId, 'up'),
                              onMoveDown: () =>
                                  _reorder('academy_lessons', lessonId, 'down'),
                              onEdit: () => _openForm(
                                title: 'Editar aula',
                                fields: _lessonFields,
                                initial: lesson,
                                onSubmit: (values) => _save(
                                  'academy_lessons',
                                  values,
                                  id: lessonId,
                                ),
                              ),
                              onDelete: () => _delete(
                                'academy_lessons',
                                lessonId,
                                _str(lesson['title']),
                              ),
                              onAddMaterial: () => _openForm(
                                title: 'Novo material',
                                fields: _materialFields,
                                initial: {
                                  'lesson_id': lessonId,
                                  'kind': 'link',
                                  'sort_order': lessonMaterials.length + 1,
                                },
                                onSubmit: (values) => _save(
                                  'academy_lesson_materials',
                                  {...values, 'lesson_id': lessonId},
                                ),
                              ),
                              onUploadVideo: () => showDialog<void>(
                                context: context,
                                builder: (context) => _VideoUploadDialog(
                                  lessonId: lessonId,
                                  lessonTitle: _str(lesson['title']),
                                ),
                              ).then((_) => _invalidate()),
                              onRefreshVideo: video == null
                                  ? null
                                  : () => _videoAction(
                                      () => ref
                                          .read(academyRepositoryProvider)
                                          .adminRefreshVideos(
                                            assetId: _str(video['id']),
                                          )
                                          .then((_) {}),
                                      success: 'Status do vídeo atualizado.',
                                    ),
                              onEditMaterial: (material) => _openForm(
                                title: 'Editar material',
                                fields: _materialFields,
                                initial: material,
                                onSubmit: (values) => _save(
                                  'academy_lesson_materials',
                                  values,
                                  id: _str(material['id']),
                                ),
                              ),
                              onDeleteMaterial: (material) => _delete(
                                'academy_lesson_materials',
                                _str(material['id']),
                                _str(material['title']),
                              ),
                            );
                          }),
                        const SizedBox(height: AppTokens.space2),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _openForm(
                              title: 'Nova aula',
                              fields: _lessonFields,
                              initial: {
                                'module_id': moduleId,
                                'course_id': courseId,
                                'sort_order': moduleLessons.length + 1,
                                'duration_seconds': 0,
                                'is_free_preview': false,
                                'is_published': true,
                              },
                              onSubmit: (values) => _save('academy_lessons', {
                                ...values,
                                'module_id': moduleId,
                                'course_id': courseId,
                              }),
                            ),
                            icon: const Icon(LucideIcons.plus, size: 15),
                            label: const Text('Adicionar aula'),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  static const _moduleFields = [
    _FormField(key: 'title', label: 'Título', required: true),
    _FormField(
      key: 'description',
      label: 'Descrição',
      type: _FieldType.multiline,
    ),
    _FormField(key: 'sort_order', label: 'Ordem', type: _FieldType.number),
  ];

  static const _lessonFields = [
    _FormField(key: 'title', label: 'Título', required: true),
    _FormField(
      key: 'description',
      label: 'Descrição',
      type: _FieldType.multiline,
    ),
    _FormField(key: 'sort_order', label: 'Ordem', type: _FieldType.number),
    _FormField(
      key: 'duration_seconds',
      label: 'Duração (segundos)',
      type: _FieldType.number,
    ),
    _FormField(
      key: 'is_free_preview',
      label: 'Prévia gratuita',
      type: _FieldType.boolean,
    ),
    _FormField(
      key: 'is_published',
      label: 'Publicada',
      type: _FieldType.boolean,
      defaultValue: true,
    ),
  ];

  static const _materialFields = [
    _FormField(key: 'title', label: 'Título', required: true),
    _FormField(
      key: 'description',
      label: 'Descrição',
      type: _FieldType.multiline,
    ),
    _FormField(
      key: 'kind',
      label: 'Tipo',
      type: _FieldType.dropdown,
      defaultValue: 'link',
      options: [
        _FormOption('pdf', 'PDF'),
        _FormOption('link', 'Link'),
        _FormOption('file', 'Arquivo'),
        _FormOption('video', 'Vídeo'),
        _FormOption('other', 'Outro'),
      ],
    ),
    _FormField(key: 'url', label: 'URL externa'),
    _FormField(
      key: 'storage_path',
      label: 'Caminho no Storage (academy-materials)',
    ),
    _FormField(key: 'sort_order', label: 'Ordem', type: _FieldType.number),
  ];

  // -------------------------------------------------------------------------
  // Matrículas
  // -------------------------------------------------------------------------

  Widget _enrollmentsTab(Map<String, dynamic> refs) {
    final async = ref.watch(academyAdminListProvider('academy_enrollments'));
    final courses = _mapList(refs['courses']);
    final profiles = _mapList(refs['profiles']);
    return _AdminListShell(
      title: 'Matrículas',
      subtitle:
          'Matrículas são criadas apenas pelo backend; aqui você administra o acesso.',
      addLabel: 'Matricular aluno',
      onAdd: () => _openForm(
        title: 'Matricular aluno',
        fields: [
          _FormField(
            key: 'course_id',
            label: 'Curso',
            type: _FieldType.dropdown,
            required: true,
            options: _refOptions(refs['courses'], 'title', includeEmpty: false),
          ),
          const _FormField(
            key: 'email',
            label: 'E-mail do aluno cadastrado',
            required: true,
            hint: 'usuario@email.com',
          ),
        ],
        onSubmit: (values) async {
          try {
            await ref
                .read(academyRepositoryProvider)
                .adminEnroll(
                  courseId: _str(values['course_id']),
                  email: _str(values['email']),
                );
            _invalidate();
            if (mounted) AppSnackbar.success(context, 'Aluno matriculado.');
            return true;
          } catch (error) {
            if (mounted) AppSnackbar.error(context, error.toString());
            return false;
          }
        },
      ),
      async: async,
      emptyMessage: 'Nenhuma matrícula registrada.',
      headerActions: [
        OutlinedButton.icon(
          onPressed: () async {
            final rows = async.valueOrNull ?? const [];
            await exportCsv(context, 'academy_matriculas.csv', [
              [
                'Aluno',
                'E-mail',
                'Curso',
                'Status',
                'Progresso',
                'Origem',
                'Data',
              ],
              ...rows.map((row) {
                final profile = profiles.firstWhereOrNull(
                  (item) => _str(item['user_id']) == _str(row['user_id']),
                );
                return [
                  _str(profile?['name']),
                  _str(profile?['email']),
                  _lookup(courses, _str(row['course_id']), 'title') ?? '',
                  _str(row['status']),
                  _str(row['progress_percent']),
                  _str(row['source']),
                  _str(row['created_at']),
                ];
              }),
            ]);
          },
          icon: const Icon(LucideIcons.download, size: 15),
          label: const Text('Exportar CSV'),
        ),
      ],
      itemBuilder: (row) {
        final profile = profiles.firstWhereOrNull(
          (item) => _str(item['user_id']) == _str(row['user_id']),
        );
        final id = _str(row['id']);
        final status = _str(row['status'], fallback: 'active');
        return _AdminRowCard(
          icon: LucideIcons.userCheck,
          title: _str(
            profile?['name'],
            fallback: _str(profile?['email'], fallback: 'Aluno'),
          ),
          subtitle:
              '${_lookup(courses, _str(row['course_id']), 'title') ?? 'Curso'} · ${_str(profile?['email'])}',
          badges: [
            _enrollmentBadge(status),
            StatusBadge(
              label:
                  '${(num.tryParse('${row['progress_percent'] ?? 0}') ?? 0).round()}%',
              tone: BadgeTone.info,
              compact: true,
            ),
            StatusBadge(
              label: _str(row['source'], fallback: 'purchase').toUpperCase(),
              tone: BadgeTone.neutral,
              compact: true,
            ),
          ],
          actions: [
            PopupMenuButton<String>(
              tooltip: 'Alterar status',
              onSelected: (value) => _enrollmentStatus(id, value),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'active', child: Text('Ativa')),
                PopupMenuItem(value: 'completed', child: Text('Concluída')),
                PopupMenuItem(value: 'canceled', child: Text('Cancelada')),
                PopupMenuItem(value: 'expired', child: Text('Expirada')),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(LucideIcons.settings, size: 14),
                    SizedBox(width: 4),
                    Text(
                      'Status',
                      style: TextStyle(fontFamily: 'Sora', fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
            _action(
              'Excluir',
              LucideIcons.trash2,
              () => _delete(
                'academy_enrollments',
                id,
                _str(profile?['name'], fallback: 'aluno'),
              ),
              danger: true,
            ),
          ],
        );
      },
    );
  }

  // -------------------------------------------------------------------------
  // Questionários
  // -------------------------------------------------------------------------

  Widget _quizzesTab(Map<String, dynamic> refs) {
    final async = ref.watch(academyAdminListProvider('academy_quizzes'));
    final courses = _mapList(refs['courses']);
    return _AdminListShell(
      title: 'Questionários',
      subtitle: 'Perguntas e respostas corretas ficam protegidas no backend.',
      addLabel: 'Novo questionário',
      onAdd: () => _openForm(
        title: 'Novo questionário',
        fields: _quizFields(refs),
        initial: const {
          'active': true,
          'passing_score': 70,
          'max_attempts': 0,
          'sort_order': 0,
        },
        onSubmit: (values) => _save('academy_quizzes', values),
      ),
      async: async,
      emptyMessage: 'Nenhum questionário cadastrado.',
      itemBuilder: (row) {
        final id = _str(row['id']);
        return _AdminRowCard(
          icon: LucideIcons.clipboardList,
          title: _str(row['title'], fallback: 'Questionário'),
          subtitle:
              '${_lookup(courses, _str(row['course_id']), 'title') ?? 'Curso'} · nota mínima ${_int(row['passing_score'], fallback: 70)}%',
          badges: [
            StatusBadge(
              label: _bool(row['active'], fallback: true) ? 'ATIVO' : 'INATIVO',
              tone: _bool(row['active'], fallback: true)
                  ? BadgeTone.success
                  : BadgeTone.neutral,
              compact: true,
            ),
          ],
          actions: [
            _action('Perguntas', LucideIcons.listChecks, () async {
              await showDialog<void>(
                context: context,
                builder: (context) => _QuizQuestionsDialog(
                  quizId: id,
                  quizTitle: _str(row['title']),
                ),
              );
              _invalidate();
            }),
            _action(
              'Editar',
              LucideIcons.pencil,
              () => _openForm(
                title: 'Editar questionário',
                fields: _quizFields(refs),
                initial: row,
                onSubmit: (values) => _save('academy_quizzes', values, id: id),
              ),
            ),
            _action(
              'Excluir',
              LucideIcons.trash2,
              () => _delete('academy_quizzes', id, _str(row['title'])),
              danger: true,
            ),
          ],
        );
      },
    );
  }

  List<_FormField> _quizFields(Map<String, dynamic> refs) => [
    _FormField(
      key: 'course_id',
      label: 'Curso',
      type: _FieldType.dropdown,
      required: true,
      options: _refOptions(refs['courses'], 'title', includeEmpty: false),
    ),
    _FormField(
      key: 'lesson_id',
      label: 'Aula (opcional)',
      type: _FieldType.dropdown,
      options: _refOptions(refs['lessons'], 'title'),
    ),
    const _FormField(key: 'title', label: 'Título', required: true),
    const _FormField(
      key: 'description',
      label: 'Descrição',
      type: _FieldType.multiline,
    ),
    const _FormField(
      key: 'passing_score',
      label: 'Nota mínima (%)',
      type: _FieldType.number,
    ),
    const _FormField(
      key: 'max_attempts',
      label: 'Máximo de tentativas (0 = ilimitado)',
      type: _FieldType.number,
    ),
    const _FormField(
      key: 'sort_order',
      label: 'Ordem',
      type: _FieldType.number,
    ),
    const _FormField(
      key: 'active',
      label: 'Ativo',
      type: _FieldType.boolean,
      defaultValue: true,
    ),
  ];

  // -------------------------------------------------------------------------
  // Certificados
  // -------------------------------------------------------------------------

  Widget _certificatesTab(Map<String, dynamic> refs) {
    final async = ref.watch(academyAdminListProvider('academy_certificates'));
    final profiles = _mapList(refs['profiles']);
    final courses = _mapList(refs['courses']);
    return _AdminListShell(
      title: 'Certificados',
      subtitle: 'Emita, audite e revogue certificados.',
      async: async,
      emptyMessage: 'Nenhum certificado emitido.',
      headerActions: [
        OutlinedButton.icon(
          onPressed: () async {
            final rows = async.valueOrNull ?? const [];
            await exportCsv(context, 'academy_certificados.csv', [
              [
                'Código',
                'Aluno',
                'Curso',
                'Carga horária',
                'Emitido em',
                'Status',
              ],
              ...rows.map((row) {
                final profile = profiles.firstWhereOrNull(
                  (item) => _str(item['user_id']) == _str(row['user_id']),
                );
                return [
                  _str(row['code']),
                  _str(profile?['name'], fallback: _str(row['student_name'])),
                  _str(
                    row['course_title'],
                    fallback:
                        _lookup(courses, _str(row['course_id']), 'title') ?? '',
                  ),
                  _str(row['workload_minutes']),
                  _str(row['issued_at']),
                  _str(row['revoked_at']).isEmpty ? 'válido' : 'revogado',
                ];
              }),
            ]);
          },
          icon: const Icon(LucideIcons.download, size: 15),
          label: const Text('Exportar CSV'),
        ),
      ],
      itemBuilder: (row) {
        final id = _str(row['id']);
        final revoked = _str(row['revoked_at']).isNotEmpty;
        return _AdminRowCard(
          icon: LucideIcons.award,
          title: _str(row['code'], fallback: 'Certificado'),
          subtitle:
              '${_str(row['student_name'])} · ${_str(row['course_title'])}',
          badges: [
            StatusBadge(
              label: revoked ? 'REVOGADO' : 'VÁLIDO',
              tone: revoked ? BadgeTone.danger : BadgeTone.success,
              compact: true,
            ),
            StatusBadge(
              label: '${_int(row['workload_minutes'])} min',
              tone: BadgeTone.neutral,
              compact: true,
            ),
          ],
          actions: [
            _action(
              revoked ? 'Restaurar' : 'Revogar',
              revoked ? LucideIcons.rotateCcw : LucideIcons.ban,
              () => _revokeCertificate(id, !revoked),
              danger: !revoked,
            ),
            _action(
              'Excluir',
              LucideIcons.trash2,
              () => _delete('academy_certificates', id, _str(row['code'])),
              danger: true,
            ),
          ],
        );
      },
    );
  }

  // -------------------------------------------------------------------------
  // Avaliações
  // -------------------------------------------------------------------------

  Widget _reviewsTab(Map<String, dynamic> refs) {
    final async = ref.watch(academyAdminListProvider('academy_reviews'));
    final profiles = _mapList(refs['profiles']);
    final courses = _mapList(refs['courses']);
    return _AdminListShell(
      title: 'Avaliações',
      subtitle: 'Modere comentários e mantenha a qualidade do catálogo.',
      async: async,
      emptyMessage: 'Nenhuma avaliação recebida.',
      itemBuilder: (row) {
        final id = _str(row['id']);
        final profile = profiles.firstWhereOrNull(
          (item) => _str(item['user_id']) == _str(row['user_id']),
        );
        final status = _str(row['status'], fallback: 'published');
        return _AdminRowCard(
          icon: LucideIcons.star,
          title:
              '${_int(row['rating'])}/5 · ${_lookup(courses, _str(row['course_id']), 'title') ?? 'Curso'}',
          subtitle:
              '${_str(profile?['name'], fallback: 'Aluno')}: ${_str(row['comment'])}',
          badges: [
            StatusBadge(
              label: status.toUpperCase(),
              tone: status == 'published'
                  ? BadgeTone.success
                  : status == 'pending'
                  ? BadgeTone.warning
                  : BadgeTone.neutral,
              compact: true,
            ),
          ],
          actions: [
            _action(
              'Editar',
              LucideIcons.pencil,
              () => _openForm(
                title: 'Editar avaliação',
                fields: const [
                  _FormField(
                    key: 'rating',
                    label: 'Nota (1–5)',
                    type: _FieldType.number,
                    required: true,
                  ),
                  _FormField(
                    key: 'comment',
                    label: 'Comentário',
                    type: _FieldType.multiline,
                  ),
                  _FormField(
                    key: 'status',
                    label: 'Status',
                    type: _FieldType.dropdown,
                    options: [
                      _FormOption('pending', 'Pendente'),
                      _FormOption('published', 'Publicada'),
                      _FormOption('hidden', 'Oculta'),
                    ],
                  ),
                ],
                initial: row,
                onSubmit: (values) => _save('academy_reviews', values, id: id),
              ),
            ),
            if (status != 'published')
              _action(
                'Publicar',
                LucideIcons.eye,
                () => _reviewStatus(id, 'published'),
              ),
            if (status != 'hidden')
              _action(
                'Ocultar',
                LucideIcons.eyeOff,
                () => _reviewStatus(id, 'hidden'),
              ),
            _action(
              'Excluir',
              LucideIcons.trash2,
              () => _delete('academy_reviews', id, 'avaliação'),
              danger: true,
            ),
          ],
        );
      },
    );
  }

  // -------------------------------------------------------------------------
  // Vídeos
  // -------------------------------------------------------------------------

  Widget _videosTab(Map<String, dynamic> refs) {
    final async = ref.watch(academyAdminListProvider('academy_video_assets'));
    final courses = _mapList(refs['courses']);
    final lessons = _mapList(refs['lessons']);
    return _AdminListShell(
      title: 'Vídeos',
      subtitle:
          'Upload direto para o provedor, sem armazenar vídeos grandes no Supabase.',
      addLabel: 'Enviar vídeo',
      onAdd: () => _pickLessonAndUpload(refs),
      async: async,
      emptyMessage: 'Nenhum vídeo cadastrado.',
      headerActions: [
        OutlinedButton.icon(
          onPressed: () => _videoAction(
            () => ref
                .read(academyRepositoryProvider)
                .adminRefreshVideos()
                .then((_) {}),
            success: 'Status dos vídeos atualizado.',
          ),
          icon: const Icon(LucideIcons.refreshCw, size: 15),
          label: const Text('Atualizar status'),
        ),
      ],
      itemBuilder: (row) {
        final id = _str(row['id']);
        final status = _str(row['status'], fallback: 'pending');
        return _AdminRowCard(
          icon: LucideIcons.video,
          title: _lookup(lessons, _str(row['lesson_id']), 'title') ?? 'Vídeo',
          subtitle:
              '${_lookup(courses, _str(row['course_id']), 'title') ?? 'Curso'} · ${_str(row['provider'])}',
          badges: [
            _videoBadge(status),
            StatusBadge(
              label: academyFormatDuration(_int(row['duration_seconds'])),
              tone: BadgeTone.neutral,
              compact: true,
            ),
          ],
          actions: [
            _action(
              'Atualizar',
              LucideIcons.refreshCw,
              () => _videoAction(
                () => ref
                    .read(academyRepositoryProvider)
                    .adminRefreshVideos(assetId: id)
                    .then((_) {}),
                success: 'Vídeo atualizado.',
              ),
            ),
            _action('Excluir', LucideIcons.trash2, () async {
              final confirmed = await ConfirmDialog.show(
                context,
                title: 'Excluir vídeo',
                message:
                    'O vídeo será removido do provedor e não poderá ser recuperado.',
                confirmLabel: 'Excluir vídeo',
                destructive: true,
              );
              if (!confirmed) return;
              await _videoAction(
                () => ref.read(academyRepositoryProvider).adminDeleteVideo(id),
                success: 'Vídeo excluído.',
              );
            }, danger: true),
          ],
        );
      },
    );
  }

  Future<void> _pickLessonAndUpload(Map<String, dynamic> refs) async {
    final lessons = _mapList(refs['lessons']);
    if (lessons.isEmpty) {
      AppSnackbar.info(context, 'Cadastre uma aula antes de enviar vídeos.');
      return;
    }
    String? lessonId = _str(lessons.first['id']);
    final picked = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Enviar vídeo'),
          content: SizedBox(
            width: 430,
            child: DropdownButtonFormField<String>(
              initialValue: lessonId,
              decoration: const InputDecoration(labelText: 'Aula de destino'),
              items: lessons
                  .map(
                    (lesson) => DropdownMenuItem(
                      value: _str(lesson['id']),
                      child: Text(
                        _str(lesson['title'], fallback: 'Aula'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => lessonId = value),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Selecionar arquivo'),
            ),
          ],
        ),
      ),
    );
    final selectedLessonId = lessonId;
    if (picked != true || selectedLessonId == null || !mounted) return;
    final title = _lookup(lessons, selectedLessonId, 'title') ?? 'Aula';
    await showDialog<void>(
      context: context,
      builder: (context) =>
          _VideoUploadDialog(lessonId: selectedLessonId, lessonTitle: title),
    );
    _invalidate();
  }

  // -------------------------------------------------------------------------
  // Formulários e helpers
  // -------------------------------------------------------------------------

  Future<void> _openForm({
    required String title,
    required List<_FormField> fields,
    Map<String, dynamic> initial = const {},
    required Future<bool> Function(Map<String, dynamic> values) onSubmit,
  }) {
    return showDialog<void>(
      context: context,
      builder: (context) => _AdminFormDialog(
        title: title,
        fields: fields,
        initial: initial,
        onSubmit: onSubmit,
      ),
    );
  }

  Widget _error(String message) {
    return AppCard(
      child: EmptyState(
        icon: LucideIcons.alertTriangle,
        title: 'Erro',
        message: message,
        compact: true,
      ),
    );
  }

  static StatusBadge _statusBadge(String status) => switch (status) {
    'published' => const StatusBadge(
      label: 'PUBLICADO',
      tone: BadgeTone.success,
      compact: true,
    ),
    'archived' => const StatusBadge(
      label: 'ARQUIVADO',
      tone: BadgeTone.neutral,
      compact: true,
    ),
    _ => const StatusBadge(
      label: 'RASCUNHO',
      tone: BadgeTone.warning,
      compact: true,
    ),
  };

  static StatusBadge _enrollmentBadge(String status) => switch (status) {
    'completed' => const StatusBadge(
      label: 'CONCLUÍDA',
      tone: BadgeTone.success,
      compact: true,
    ),
    'canceled' => const StatusBadge(
      label: 'CANCELADA',
      tone: BadgeTone.danger,
      compact: true,
    ),
    'expired' => const StatusBadge(
      label: 'EXPIRADA',
      tone: BadgeTone.warning,
      compact: true,
    ),
    _ => const StatusBadge(label: 'ATIVA', tone: BadgeTone.info, compact: true),
  };

  static StatusBadge _videoBadge(String status) => switch (status) {
    'ready' => const StatusBadge(
      label: 'PRONTO',
      tone: BadgeTone.success,
      compact: true,
    ),
    'failed' => const StatusBadge(
      label: 'FALHOU',
      tone: BadgeTone.danger,
      compact: true,
    ),
    'deleted' => const StatusBadge(
      label: 'EXCLUÍDO',
      tone: BadgeTone.neutral,
      compact: true,
    ),
    'uploading' => const StatusBadge(
      label: 'ENVIANDO',
      tone: BadgeTone.info,
      compact: true,
    ),
    _ => const StatusBadge(
      label: 'PROCESSANDO',
      tone: BadgeTone.warning,
      compact: true,
    ),
  };

  Widget _action(
    String label,
    IconData icon,
    VoidCallback onTap, {
    bool danger = false,
  }) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 14),
      label: Text(label),
      style: danger
          ? TextButton.styleFrom(foregroundColor: context.palette.danger)
          : null,
    );
  }

  Widget _iconAction(
    String tooltip,
    IconData icon,
    VoidCallback onTap, {
    bool danger = false,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      color: danger ? context.palette.danger : null,
    );
  }
}

// ---------------------------------------------------------------------------
// Shell de lista
// ---------------------------------------------------------------------------

class _AdminListShell extends StatelessWidget {
  const _AdminListShell({
    required this.title,
    required this.subtitle,
    required this.async,
    required this.itemBuilder,
    required this.emptyMessage,
    this.addLabel,
    this.onAdd,
    this.headerActions = const [],
  });

  final String title;
  final String subtitle;
  final AsyncValue<List<Map<String, dynamic>>> async;
  final Widget Function(Map<String, dynamic> row) itemBuilder;
  final String emptyMessage;
  final String? addLabel;
  final VoidCallback? onAdd;
  final List<Widget> headerActions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 2),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...headerActions,
                if (addLabel != null && onAdd != null)
                  GradientButton(
                    label: addLabel!,
                    icon: LucideIcons.plus,
                    onPressed: onAdd,
                    compact: true,
                    height: AppTokens.touchMin,
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space3),
        async.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppTokens.space10),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => AppCard(
            child: EmptyState(
              icon: LucideIcons.alertTriangle,
              title: 'Erro ao carregar',
              message: error.toString(),
              compact: true,
            ),
          ),
          data: (rows) {
            if (rows.isEmpty) {
              return AppCard(
                child: EmptyState(
                  icon: LucideIcons.inbox,
                  title: 'Nada por aqui',
                  message: emptyMessage,
                  compact: true,
                ),
              );
            }
            return Column(
              children: rows
                  .map(
                    (row) => Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.space2),
                      child: itemBuilder(row),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _AdminRowCard extends StatelessWidget {
  const _AdminRowCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actions,
    this.badges = const [],
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<StatusBadge> badges;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: context.palette.primarySoft,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            ),
            child: Icon(icon, size: 17, color: context.palette.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (badges.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: badges),
                ],
                const SizedBox(height: 2),
                Wrap(spacing: 0, runSpacing: 0, children: actions),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LessonAdminRow extends StatelessWidget {
  const _LessonAdminRow({
    required this.lesson,
    required this.materials,
    required this.video,
    required this.courseId,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onEdit,
    required this.onDelete,
    required this.onAddMaterial,
    required this.onUploadVideo,
    required this.onRefreshVideo,
    required this.onEditMaterial,
    required this.onDeleteMaterial,
  });

  final Map<String, dynamic> lesson;
  final List<Map<String, dynamic>> materials;
  final Map<String, dynamic>? video;
  final String courseId;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAddMaterial;
  final VoidCallback onUploadVideo;
  final VoidCallback? onRefreshVideo;
  final ValueChanged<Map<String, dynamic>> onEditMaterial;
  final ValueChanged<Map<String, dynamic>> onDeleteMaterial;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(AppTokens.space3),
      decoration: BoxDecoration(
        color: palette.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_bool(lesson['is_published'], fallback: true) ? '' : '[rascunho] '}'
                  '${_str(lesson['title'], fallback: 'Aula')}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Text(
                academyFormatDuration(_int(lesson['duration_seconds'])),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_bool(lesson['is_free_preview']))
                const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: StatusBadge(
                    label: 'PRÉVIA',
                    tone: BadgeTone.info,
                    compact: true,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 0,
            children: [
              _iconButton(context, LucideIcons.arrowUp, 'Subir', onMoveUp),
              _iconButton(context, LucideIcons.arrowDown, 'Descer', onMoveDown),
              _iconButton(context, LucideIcons.pencil, 'Editar aula', onEdit),
              _iconButton(
                context,
                LucideIcons.trash2,
                'Excluir aula',
                onDelete,
                danger: true,
              ),
              TextButton.icon(
                onPressed: onUploadVideo,
                icon: const Icon(LucideIcons.upload, size: 14),
                label: const Text('Vídeo'),
              ),
              if (video != null) ...[
                _AdminVideoStatus(video: video!),
                if (onRefreshVideo != null)
                  _iconButton(
                    context,
                    LucideIcons.refreshCw,
                    'Atualizar vídeo',
                    onRefreshVideo!,
                  ),
              ],
              TextButton.icon(
                onPressed: onAddMaterial,
                icon: const Icon(LucideIcons.filePlus, size: 14),
                label: const Text('Material'),
              ),
            ],
          ),
          if (materials.isNotEmpty) ...[
            const SizedBox(height: 4),
            ...materials.map(
              (material) => Padding(
                padding: const EdgeInsets.only(left: 4, top: 2),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.fileText,
                      size: 13,
                      color: palette.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _str(material['title'], fallback: 'Material'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    _iconButton(
                      context,
                      LucideIcons.pencil,
                      'Editar material',
                      () => onEditMaterial(material),
                    ),
                    _iconButton(
                      context,
                      LucideIcons.trash2,
                      'Excluir material',
                      () => onDeleteMaterial(material),
                      danger: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static Widget _iconButton(
    BuildContext context,
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    bool danger = false,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, size: 15),
      color: danger ? context.palette.danger : null,
      constraints: const BoxConstraints(),
      padding: const EdgeInsets.all(6),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _AdminVideoStatus extends StatelessWidget {
  const _AdminVideoStatus({required this.video});

  final Map<String, dynamic> video;

  @override
  Widget build(BuildContext context) {
    final status = _str(video['status'], fallback: 'pending');
    return Padding(
      padding: const EdgeInsets.only(right: 4, left: 4),
      child: switch (status) {
        'ready' => const StatusBadge(
          label: 'VÍDEO OK',
          tone: BadgeTone.success,
          compact: true,
        ),
        'failed' => const StatusBadge(
          label: 'VÍDEO FALHOU',
          tone: BadgeTone.danger,
          compact: true,
        ),
        _ => StatusBadge(
          label: _str(video['status']).toUpperCase(),
          tone: BadgeTone.warning,
          compact: true,
        ),
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Formulário genérico
// ---------------------------------------------------------------------------

enum _FieldType { text, multiline, number, money, boolean, dropdown }

class _FormOption {
  const _FormOption(this.value, this.label);
  final String value;
  final String label;
}

class _FormField {
  const _FormField({
    required this.key,
    required this.label,
    this.type = _FieldType.text,
    this.required = false,
    this.options = const [],
    this.defaultValue,
    this.hint,
  });

  final String key;
  final String label;
  final _FieldType type;
  final bool required;
  final List<_FormOption> options;
  final dynamic defaultValue;
  final String? hint;
}

class _AdminFormDialog extends StatefulWidget {
  const _AdminFormDialog({
    required this.title,
    required this.fields,
    required this.initial,
    required this.onSubmit,
  });

  final String title;
  final List<_FormField> fields;
  final Map<String, dynamic> initial;
  final Future<bool> Function(Map<String, dynamic> values) onSubmit;

  @override
  State<_AdminFormDialog> createState() => _AdminFormDialogState();
}

class _AdminFormDialogState extends State<_AdminFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, bool> _booleans = {};
  final Map<String, String?> _dropdowns = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final field in widget.fields) {
      final value = widget.initial[field.key] ?? field.defaultValue;
      switch (field.type) {
        case _FieldType.boolean:
          _booleans[field.key] = value == true;
        case _FieldType.dropdown:
          _dropdowns[field.key] = value == null || '$value'.isEmpty
              ? null
              : '$value';
        case _FieldType.money:
          final cents = value is num
              ? value.toInt()
              : int.tryParse('${value ?? 0}') ?? 0;
          _controllers[field.key] = TextEditingController(
            text: Formatters.centsToInput(cents),
          );
        case _FieldType.number:
          _controllers[field.key] = TextEditingController(
            text: value == null ? '0' : '$value',
          );
        case _FieldType.text:
        case _FieldType.multiline:
          _controllers[field.key] = TextEditingController(
            text: value?.toString() ?? '',
          );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 640,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: widget.fields.map(_buildField).toList(),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Salvar'),
        ),
      ],
    );
  }

  Widget _buildField(_FormField field) {
    final label = field.required ? '${field.label} *' : field.label;
    if (field.type == _FieldType.boolean) {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: _booleans[field.key] ?? false,
        onChanged: (value) => setState(() => _booleans[field.key] = value),
      );
    }
    if (field.type == _FieldType.dropdown) {
      final options = field.options;
      final selected = _dropdowns[field.key];
      final validSelected = options.any((option) => option.value == selected)
          ? selected
          : null;
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: DropdownButtonFormField<String>(
          initialValue: validSelected,
          decoration: InputDecoration(labelText: label),
          items: options
              .map(
                (option) => DropdownMenuItem(
                  value: option.value,
                  child: Text(option.label, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(),
          onChanged: (value) => setState(() => _dropdowns[field.key] = value),
          validator: field.required
              ? (value) => value == null || value.isEmpty
                    ? 'Selecione ${field.label.toLowerCase()}'
                    : null
              : null,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: _controllers[field.key],
        maxLines: field.type == _FieldType.multiline ? 4 : 1,
        keyboardType:
            field.type == _FieldType.number || field.type == _FieldType.money
            ? TextInputType.number
            : TextInputType.text,
        decoration: InputDecoration(labelText: label, hintText: field.hint),
        validator: field.required
            ? (value) => (value ?? '').trim().isEmpty
                  ? 'Informe ${field.label.toLowerCase()}'
                  : null
            : null,
      ),
    );
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final values = <String, dynamic>{};
    for (final field in widget.fields) {
      switch (field.type) {
        case _FieldType.boolean:
          values[field.key] = _booleans[field.key] ?? false;
        case _FieldType.dropdown:
          values[field.key] = _dropdowns[field.key];
        case _FieldType.money:
          values[field.key] = Formatters.parseCurrencyToCents(
            _controllers[field.key]!.text,
          );
        case _FieldType.number:
          values[field.key] =
              int.tryParse(_controllers[field.key]!.text.trim()) ?? 0;
        case _FieldType.text:
        case _FieldType.multiline:
          final text = _controllers[field.key]!.text.trim();
          values[field.key] = text.isEmpty ? null : text;
      }
    }
    setState(() => _saving = true);
    final saved = await widget.onSubmit(values);
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
    }
  }
}

// ---------------------------------------------------------------------------
// Upload de vídeo
// ---------------------------------------------------------------------------

class _VideoUploadDialog extends ConsumerStatefulWidget {
  const _VideoUploadDialog({required this.lessonId, required this.lessonTitle});

  final String lessonId;
  final String lessonTitle;

  @override
  ConsumerState<_VideoUploadDialog> createState() => _VideoUploadDialogState();
}

class _VideoUploadDialogState extends ConsumerState<_VideoUploadDialog> {
  bool _uploading = false;
  String? _status;
  double _progress = 0;

  Future<void> _pickAndUpload() async {
    setState(() {
      _uploading = true;
      _status = 'Selecionando arquivo...';
    });
    try {
      final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (picked == null) {
        setState(() {
          _uploading = false;
          _status = null;
        });
        return;
      }
      final length = await picked.length();
      setState(() => _status = 'Criando upload seguro...');
      final ticket = await ref
          .read(academyRepositoryProvider)
          .adminCreateVideoUpload(
            lessonId: widget.lessonId,
            title: widget.lessonTitle,
            filename: picked.name,
            filesize: length,
            fileType: picked.mimeType,
          );
      setState(() => _status = 'Enviando vídeo para o provedor...');
      final bytes = await picked.readAsBytes();
      await ref
          .read(academyRepositoryProvider)
          .uploadVideoBytes(
            ticket,
            bytes,
            onProgress: (progress) => setState(() => _progress = progress),
          );
      setState(() => _status = 'Upload concluído. Sincronizando status...');
      await ref
          .read(academyRepositoryProvider)
          .adminRefreshVideos(assetId: ticket.assetId);
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _progress = 1;
        _status = 'Vídeo enviado! O processamento pode levar alguns minutos.';
      });
      ref.invalidate(academyAdminListProvider);
      ref.invalidate(academyAdminCourseContentProvider);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _status = 'Erro: $error';
      });
      AppSnackbar.error(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Vídeo da aula · ${widget.lessonTitle}'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'O arquivo é enviado diretamente ao provedor de streaming. '
              'Nenhum vídeo grande é gravado no Supabase Storage.',
            ),
            const SizedBox(height: 14),
            if (_status != null) Text(_status!),
            if (_uploading) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: _progress > 0 ? _progress : null),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _uploading ? null : () => Navigator.of(context).pop(),
          child: const Text('Fechar'),
        ),
        FilledButton.icon(
          onPressed: _uploading ? null : _pickAndUpload,
          icon: const Icon(LucideIcons.upload, size: 16),
          label: const Text('Selecionar vídeo'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Perguntas e opções do questionário
// ---------------------------------------------------------------------------

class _QuizQuestionsDialog extends ConsumerStatefulWidget {
  const _QuizQuestionsDialog({required this.quizId, required this.quizTitle});

  final String quizId;
  final String quizTitle;

  @override
  ConsumerState<_QuizQuestionsDialog> createState() =>
      _QuizQuestionsDialogState();
}

class _QuizQuestionsDialogState extends ConsumerState<_QuizQuestionsDialog> {
  List<Map<String, dynamic>> _questions = [];
  List<Map<String, dynamic>> _options = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final questions = await ref
          .read(academyRepositoryProvider)
          .adminList('academy_quiz_questions');
      final options = await ref
          .read(academyRepositoryProvider)
          .adminList('academy_quiz_options');
      if (!mounted) return;
      setState(() {
        _questions =
            questions
                .where((question) => _str(question['quiz_id']) == widget.quizId)
                .toList()
              ..sort(
                (a, b) =>
                    _int(a['sort_order']).compareTo(_int(b['sort_order'])),
              );
        _options = options;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 780,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.quizTitle,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          'Perguntas e opções',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _editQuestion(),
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('Pergunta'),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space3),
              if (_loading)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                Expanded(
                  child: Center(
                    child: Text(
                      _error!,
                      style: TextStyle(color: context.palette.danger),
                    ),
                  ),
                )
              else if (_questions.isEmpty)
                const Expanded(
                  child: Center(child: Text('Nenhuma pergunta cadastrada.')),
                )
              else
                Expanded(
                  child: ListView(
                    children: _questions.asMap().entries.map((entry) {
                      final question = entry.value;
                      final questionId = _str(question['id']);
                      final questionOptions =
                          _options
                              .where(
                                (option) =>
                                    _str(option['question_id']) == questionId,
                              )
                              .toList()
                            ..sort(
                              (a, b) => _int(
                                a['sort_order'],
                              ).compareTo(_int(b['sort_order'])),
                            );
                      return AppCard(
                        padding: const EdgeInsets.all(AppTokens.space4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${entry.key + 1}. ${_str(question['prompt'])}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleSmall,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Adicionar opção',
                                  onPressed: () =>
                                      _editOption(questionId: questionId),
                                  icon: const Icon(
                                    LucideIcons.plusCircle,
                                    size: 17,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Editar pergunta',
                                  onPressed: () =>
                                      _editQuestion(question: question),
                                  icon: const Icon(
                                    LucideIcons.pencil,
                                    size: 16,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Excluir pergunta',
                                  onPressed: () => _deleteQuestion(question),
                                  icon: const Icon(
                                    LucideIcons.trash2,
                                    size: 16,
                                  ),
                                  color: context.palette.danger,
                                ),
                              ],
                            ),
                            if (_str(question['explanation']).isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  _str(question['explanation']),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ...questionOptions.map(
                              (option) => Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(
                                  children: [
                                    Icon(
                                      _bool(option['is_correct'])
                                          ? LucideIcons.checkCircle2
                                          : LucideIcons.circle,
                                      size: 15,
                                      color: _bool(option['is_correct'])
                                          ? context.palette.success
                                          : context.palette.textMuted,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _str(option['label']),
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodyMedium,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Editar opção',
                                      onPressed: () => _editOption(
                                        questionId: questionId,
                                        option: option,
                                      ),
                                      icon: const Icon(
                                        LucideIcons.pencil,
                                        size: 14,
                                      ),
                                      constraints: const BoxConstraints(),
                                      padding: const EdgeInsets.all(5),
                                    ),
                                    IconButton(
                                      tooltip: 'Excluir opção',
                                      onPressed: () => _deleteOption(option),
                                      icon: const Icon(
                                        LucideIcons.trash2,
                                        size: 14,
                                      ),
                                      color: context.palette.danger,
                                      constraints: const BoxConstraints(),
                                      padding: const EdgeInsets.all(5),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (questionOptions.isEmpty)
                              const Padding(
                                padding: EdgeInsets.only(top: 4),
                                child: Text('Adicione pelo menos uma opção.'),
                              ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editQuestion({Map<String, dynamic>? question}) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _AdminFormDialog(
        title: question == null ? 'Nova pergunta' : 'Editar pergunta',
        fields: const [
          _FormField(
            key: 'prompt',
            label: 'Pergunta',
            required: true,
            type: _FieldType.multiline,
          ),
          _FormField(
            key: 'explanation',
            label: 'Explicação',
            type: _FieldType.multiline,
          ),
          _FormField(key: 'points', label: 'Pontos', type: _FieldType.number),
          _FormField(
            key: 'sort_order',
            label: 'Ordem',
            type: _FieldType.number,
          ),
        ],
        initial:
            question ??
            {
              'quiz_id': widget.quizId,
              'points': 1,
              'sort_order': _questions.length + 1,
            },
        onSubmit: (values) async {
          try {
            await ref.read(academyRepositoryProvider).adminSave(
              'academy_quiz_questions',
              {...values, 'quiz_id': widget.quizId},
              id: question == null ? null : _str(question['id']),
            );
            await _reload();
            return true;
          } catch (error) {
            if (context.mounted) AppSnackbar.error(context, error.toString());
            return false;
          }
        },
      ),
    );
  }

  Future<void> _editOption({
    required String questionId,
    Map<String, dynamic>? option,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (context) => _AdminFormDialog(
        title: option == null ? 'Nova opção' : 'Editar opção',
        fields: const [
          _FormField(
            key: 'label',
            label: 'Texto da opção',
            required: true,
            type: _FieldType.multiline,
          ),
          _FormField(
            key: 'is_correct',
            label: 'Resposta correta',
            type: _FieldType.boolean,
          ),
          _FormField(
            key: 'sort_order',
            label: 'Ordem',
            type: _FieldType.number,
          ),
        ],
        initial:
            option ??
            {
              'question_id': questionId,
              'is_correct': false,
              'sort_order':
                  _options
                      .where((item) => _str(item['question_id']) == questionId)
                      .length +
                  1,
            },
        onSubmit: (values) async {
          try {
            await ref.read(academyRepositoryProvider).adminSave(
              'academy_quiz_options',
              {...values, 'question_id': questionId},
              id: option == null ? null : _str(option['id']),
            );
            await _reload();
            return true;
          } catch (error) {
            if (context.mounted) AppSnackbar.error(context, error.toString());
            return false;
          }
        },
      ),
    );
  }

  Future<void> _deleteQuestion(Map<String, dynamic> question) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Excluir pergunta',
      message: 'As opções desta pergunta também serão excluídas.',
      confirmLabel: 'Excluir',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await ref
          .read(academyRepositoryProvider)
          .adminDelete('academy_quiz_questions', _str(question['id']));
      await _reload();
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }

  Future<void> _deleteOption(Map<String, dynamic> option) async {
    try {
      await ref
          .read(academyRepositoryProvider)
          .adminDelete('academy_quiz_options', _str(option['id']));
      await _reload();
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

List<Map<String, dynamic>> _mapList(dynamic value) {
  if (value is! List) return const [];
  return value.map((item) => Map<String, dynamic>.from(item as Map)).toList();
}

List<_FormOption> _refOptions(
  dynamic rows,
  String labelKey, {
  bool includeEmpty = true,
}) {
  final options = <_FormOption>[
    if (includeEmpty) const _FormOption('', 'Nenhum'),
    ..._mapList(rows).map(
      (row) => _FormOption(
        _str(row['id']),
        _str(row[labelKey], fallback: 'Sem nome'),
      ),
    ),
  ];
  return options;
}

String? _lookup(List<Map<String, dynamic>> rows, String id, String key) {
  if (id.isEmpty) return null;
  final row = rows.firstWhereOrNull(
    (item) => _str(item['id']) == id || _str(item['user_id']) == id,
  );
  if (row == null) return null;
  final value = row[key];
  return value == null ? null : '$value';
}

String _str(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  final text = value.toString();
  return text.isEmpty ? fallback : text;
}

int _int(dynamic value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.round();
  return int.tryParse('${value ?? ''}') ?? fallback;
}

bool _bool(dynamic value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) return value.toLowerCase() == 'true' || value == '1';
  return fallback;
}
