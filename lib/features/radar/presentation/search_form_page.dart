import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/data/brazilian_states.dart';
import '../../../core/models/radar.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/section_label.dart';

class SearchFormPage extends ConsumerStatefulWidget {
  const SearchFormPage({super.key, this.searchId});

  final String? searchId;

  @override
  ConsumerState<SearchFormPage> createState() => _SearchFormPageState();
}

class _SearchFormPageState extends ConsumerState<SearchFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _termController = TextEditingController();
  final _minPriceController = TextEditingController(text: '0,00');
  final _maxPriceController = TextEditingController();
  final _cityController = TextEditingController();
  MarketplaceSource _source = MarketplaceSource.enjoei;
  String _state = 'RJ';
  int _frequency = 30;
  SearchMode _mode = SearchMode.automatic;
  bool _active = true;
  bool _saving = false;
  bool _loaded = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _termController.dispose();
    _minPriceController.dispose();
    _maxPriceController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  void _load(RadarSearch search) {
    if (_loaded) return;
    _loaded = true;
    _nameController.text = search.name;
    _descriptionController.text = search.description;
    _termController.text = search.term;
    _minPriceController.text = Formatters.centsToInput(search.minPriceCents);
    _maxPriceController.text = Formatters.centsToInput(search.maxPriceCents);
    _cityController.text = search.city;
    _source = search.source;
    _state = search.state.isEmpty ? 'RJ' : search.state;
    _frequency = search.frequencyMinutes;
    _mode = search.mode;
    _active = search.active;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_source != MarketplaceSource.enjoei && _cityController.text.trim().isEmpty) {
      AppSnackbar.error(context, 'Informe a cidade para filtrar anúncios da OLX ou do Facebook.');
      return;
    }
    final minCents = Formatters.parseCurrencyToCents(_minPriceController.text);
    final maxCents = Formatters.parseCurrencyToCents(_maxPriceController.text);
    if (minCents > 0 && maxCents > 0 && minCents > maxCents) {
      AppSnackbar.error(context, 'O preço mínimo não pode ser maior que o máximo.');
      return;
    }
    setState(() => _saving = true);
    try {
      final search = RadarSearch(
        id: widget.searchId ?? '',
        storeId: '',
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        term: _termController.text.trim(),
        source: _source,
        minPriceCents: Formatters.parseCurrencyToCents(_minPriceController.text),
        maxPriceCents: Formatters.parseCurrencyToCents(_maxPriceController.text),
        state: _state,
        city: _cityController.text.trim(),
        frequencyMinutes: _frequency,
        active: _active,
        mode: _mode,
      );
      await ref.read(repositoryProvider).saveSearch(search);
      ref.invalidate(searchesProvider);
      ref.invalidate(dashboardProvider);
      if (!mounted) return;
      AppSnackbar.success(context, widget.searchId == null ? 'Busca criada.' : 'Busca atualizada.');
      context.go('/buscas-programadas');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao salvar busca: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final searches = ref.watch(searchesProvider).valueOrNull ?? [];
    final existing = widget.searchId == null
        ? null
        : searches.where((e) => e.id == widget.searchId).firstOrNull;
    if (existing != null) _load(existing);
    final isEditing = widget.searchId != null;

    return PageScaffold(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Breadcrumb(onParent: () => context.go('/buscas-programadas')),
            PageHeader(
              title: isEditing ? 'Editar busca' : 'Nova busca',
              actions: [
                OutlinedButton(
                  onPressed: () => context.go('/buscas-programadas'),
                  child: const Text('Cancelar'),
                ),
                GradientButton(
                  label: isEditing ? 'Salvar alterações' : 'Criar busca',
                  icon: LucideIcons.check,
                  loading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Informações básicas', icon: LucideIcons.info),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth > 700;
                  final fields = [
                    TextFormField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nome da busca (para controle interno) *',
                        hintText: 'Ex: iPhone 13 Pro Max',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty ? 'Informe um nome.' : null,
                    ),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Descrição',
                        hintText: 'Detalhes adicionais (opcional)',
                      ),
                    ),
                  ];
                  return wide
                      ? Row(
                          children: [
                            Expanded(child: fields[0]),
                            const SizedBox(width: 12),
                            Expanded(child: fields[1]),
                          ],
                        )
                      : Column(
                          children: [
                            fields[0],
                            const SizedBox(height: 12),
                            fields[1],
                          ],
                        );
                },
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Marketplace e filtros', icon: LucideIcons.search),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                children: [
                  DropdownButtonFormField<MarketplaceSource>(
                    initialValue: _source,
                    decoration: const InputDecoration(labelText: 'Selecione o marketplace *'),
                    items: MarketplaceSource.values
                        .map(
                          (source) => DropdownMenuItem(
                            value: source,
                            enabled: source.hasRealCollector,
                            child: Text(
                              switch (source) {
                                MarketplaceSource.enjoei => 'Enjoei (coleta real)',
                                MarketplaceSource.olx => 'OLX (Apify)',
                                MarketplaceSource.facebook => 'Facebook (Apify)',
                                MarketplaceSource.all => 'Todas as fontes (OLX + Facebook + Enjoei)',
                              },
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() => _source = value ?? _source),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    switch (_source) {
                      MarketplaceSource.enjoei => 'O Enjoei é consultado em tempo real e importa anúncios reais.',
                      MarketplaceSource.olx => 'A OLX usa um actor autorizado no Apify. Configure APIFY_TOKEN e OLX_ACTOR_ID no Painel admin.',
                      MarketplaceSource.facebook => 'O Facebook usa um actor oficial no Apify. Configure APIFY_TOKEN e FACEBOOK_ACTOR_ID no Painel admin.',
                      MarketplaceSource.all => 'Consulta OLX, Facebook e Enjoei em paralelo; se uma fonte falhar, mostra os resultados das demais.',
                    },
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        TextFormField(
                          controller: _termController,
                          decoration: const InputDecoration(
                            labelText: 'Termo de busca *',
                            hintText: 'Ex: iPhone 13 Pro Max',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty ? 'Informe o termo.' : null,
                        ),
                        TextFormField(
                          controller: _minPriceController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Preço mínimo (R\$)',
                            prefixText: 'R\$ ',
                          ),
                        ),
                        TextFormField(
                          controller: _maxPriceController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Preço máximo (R\$) *',
                            prefixText: 'R\$ ',
                          ),
                          validator: (value) {
                            if (Formatters.parseCurrencyToCents(value ?? '') <= 0) {
                              return 'Informe o preço máximo.';
                            }
                            return null;
                          },
                        ),
                      ];
                      return wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 2, child: fields[0]),
                                const SizedBox(width: 12),
                                Expanded(child: fields[1]),
                                const SizedBox(width: 12),
                                Expanded(child: fields[2]),
                              ],
                            )
                          : Column(
                              children: [
                                fields[0],
                                const SizedBox(height: 12),
                                fields[1],
                                const SizedBox(height: 12),
                                fields[2],
                              ],
                            );
                    },
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        DropdownButtonFormField<String>(
                          initialValue: _state,
                          decoration: const InputDecoration(labelText: 'Localização *'),
                          items: BrazilianStates.all
                              .map((state) => DropdownMenuItem(value: state, child: Text(state)))
                              .toList(),
                          onChanged: (value) => setState(() => _state = value ?? _state),
                        ),
                        TextFormField(
                          controller: _cityController,
                          decoration: const InputDecoration(
                            labelText: 'Cidade / região',
                            hintText: 'Toda a região',
                          ),
                        ),
                      ];
                      return wide
                          ? Row(
                              children: [
                                Expanded(child: fields[0]),
                                const SizedBox(width: 12),
                                Expanded(flex: 2, child: fields[1]),
                              ],
                            )
                          : Column(
                              children: [
                                fields[0],
                                const SizedBox(height: 12),
                                fields[1],
                              ],
                            );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Modo de filtro da busca', icon: LucideIcons.filter),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Defina como a busca decide o que vale a pena salvar.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  _ModeTile(
                    icon: LucideIcons.sparkles,
                    title: 'Automática',
                    description: 'Executa sozinha no intervalo configurado e avisa quando encontrar oportunidades novas.',
                    selected: _mode == SearchMode.automatic,
                    onTap: () => setState(() => _mode = SearchMode.automatic),
                  ),
                  const SizedBox(height: 8),
                  _ModeTile(
                    icon: LucideIcons.slidersHorizontal,
                    title: 'Manual',
                    description: 'Só executa quando você tocar em “Executar agora”. Não entra no agendamento automático.',
                    selected: _mode == SearchMode.manual,
                    onTap: () => setState(() => _mode = SearchMode.manual),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Frequência e status', icon: LucideIcons.clock),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: _frequency,
                    decoration: const InputDecoration(labelText: 'Frequência da varredura'),
                    items: const [
                      DropdownMenuItem(value: 15, child: Text('A cada 15 minutos')),
                      DropdownMenuItem(value: 30, child: Text('A cada 30 minutos')),
                      DropdownMenuItem(value: 60, child: Text('A cada 60 minutos')),
                      DropdownMenuItem(value: 120, child: Text('A cada 2 horas')),
                    ],
                    onChanged: (value) => setState(() => _frequency = value ?? _frequency),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Busca ativa'),
                    subtitle: const Text('Receba alertas quando aparecer um achado novo.'),
                    value: _active,
                    onChanged: (value) => setState(() => _active = value),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            GradientButton(
              label: isEditing ? 'Salvar alterações' : 'Criar busca',
              icon: LucideIcons.check,
              loading: _saving,
              expand: true,
              onPressed: _save,
            ),
            const SizedBox(height: AppTokens.space4),
          ],
        ),
      ),
    );
  }
}

class _Breadcrumb extends StatelessWidget {
  const _Breadcrumb({required this.onParent});

  final VoidCallback onParent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Row(
              children: [
                Icon(LucideIcons.search, size: 10, color: AppColors.primary),
                SizedBox(width: 4),
                Text(
                  'BUSCAS',
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text('/', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onParent,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('Nova busca', style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            border: Border.all(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.45)
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? AppColors.primary : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'Sora',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected ? AppColors.primary : Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(description, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              Radio<bool>(
                value: true,
                groupValue: selected,
                onChanged: (_) => onTap(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
