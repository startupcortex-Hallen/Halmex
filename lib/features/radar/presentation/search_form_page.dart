import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/data/brazilian_states.dart';
import '../../../core/models/radar.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/section_label.dart';

class _CityOption {
  const _CityOption(this.name, this.state);

  final String name;
  final String state;
}

Future<List<_CityOption>>? _municipalitiesFuture;

Future<List<_CityOption>> _loadMunicipalities() {
  _municipalitiesFuture ??= () async {
    final response = await http
        .get(Uri.parse('https://servicodados.ibge.gov.br/api/v1/localidades/municipios'))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('IBGE respondeu ${response.statusCode}');
    }
    final raw = jsonDecode(utf8.decode(response.bodyBytes));
    if (raw is! List) throw Exception('Formato de municípios inválido.');
    final options = <_CityOption>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final map = Map<String, dynamic>.from(entry);
      final name = (map['nome'] as String? ?? '').trim();
      final micro = map['microrregiao'];
      final immediate = map['regiao-imediata'];
      final uf = (micro is Map
              ? (micro['mesorregiao'] is Map
                  ? (micro['mesorregiao']['UF'] is Map
                      ? micro['mesorregiao']['UF']['sigla']
                      : null)
                  : null)
              : null) ??
          (immediate is Map
              ? (immediate['regiao-intermediaria'] is Map
                  ? (immediate['regiao-intermediaria']['UF'] is Map
                      ? immediate['regiao-intermediaria']['UF']['sigla']
                      : null)
                  : null)
              : null);
      if (name.isNotEmpty && uf is String && uf.isNotEmpty) {
        options.add(_CityOption(name, uf));
      }
    }
    options.sort((a, b) => a.name.compareTo(b.name));
    return options;
  }();
  return _municipalitiesFuture!;
}

String _normalizeCityQuery(String value) {
  const accents = 'áàâãäéèêëíìîïóòôõöúùûüçÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇ';
  const plain = 'aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUC';
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    final char = String.fromCharCode(rune);
    final index = accents.indexOf(char);
    buffer.write(index >= 0 ? plain[index] : char);
  }
  return buffer.toString().toLowerCase().trim();
}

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
  final _cityFocusNode = FocusNode();
  MarketplaceSource _source = MarketplaceSource.all;
  String _state = '';
  int _frequency = 30;
  SearchMode _mode = SearchMode.automatic;
  bool _active = true;
  bool _saving = false;
  bool _loaded = false;
  bool _loadingCities = false;
  List<_CityOption> _cityOptions = const [];

  @override
  void initState() {
    super.initState();
    _loadCityOptions();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _termController.dispose();
    _minPriceController.dispose();
    _maxPriceController.dispose();
    _cityController.dispose();
    _cityFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadCityOptions() async {
    if (_loadingCities || _cityOptions.isNotEmpty) return;
    setState(() => _loadingCities = true);
    try {
      final options = await _loadMunicipalities();
      if (mounted) setState(() => _cityOptions = options);
    } catch (_) {
      // Mantém o preenchimento manual quando o IBGE não estiver acessível.
    } finally {
      if (mounted) setState(() => _loadingCities = false);
    }
  }

  Iterable<_CityOption> _citySuggestions(String query) {
    final normalized = _normalizeCityQuery(query);
    final candidates = _cityOptions.where((option) => _state.isEmpty || option.state == _state);
    if (normalized.isEmpty) return candidates.take(20);
    final startsWith = <_CityOption>[];
    final contains = <_CityOption>[];
    for (final option in candidates) {
      final name = _normalizeCityQuery(option.name);
      if (name.startsWith(normalized)) {
        startsWith.add(option);
      } else if (name.contains(normalized)) {
        contains.add(option);
      }
    }
    return [...startsWith, ...contains].take(20);
  }

  void _selectCity(_CityOption option) {
    setState(() {
      _cityController.text = option.name;
      _state = option.state;
    });
  }

  void _changeState(String? value) {
    setState(() {
      _state = value ?? '';
      _cityController.clear();
    });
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
    _state = search.state;
    _frequency = search.frequencyMinutes;
    _mode = search.mode;
    _active = search.active;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_state.isEmpty || _cityController.text.trim().isEmpty) {
      AppSnackbar.error(context, 'Selecione o estado e a cidade para filtrar os anúncios.');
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
      if (mounted) {
        final message = error.toString();
        final friendly = message.contains('radar_search_limit_reached')
            ? 'Seu plano já atingiu o limite de buscas simultâneas. Pause ou exclua uma busca ou faça upgrade.'
            : message.contains('radar_frequency_below_plan')
                ? 'A frequência escolhida é menor que a permitida no seu plano.'
                : message.contains('radar_not_available')
                    ? 'O Radar não está disponível no seu plano atual.'
                    : 'Erro ao salvar busca: $error';
        AppSnackbar.error(context, friendly);
      }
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
                                MarketplaceSource.olx => 'OLX (RapidAPI grátis)',
                                MarketplaceSource.facebook => 'Facebook (RapidAPI grátis)',
                                MarketplaceSource.mercadoLivre => 'Mercado Livre (API oficial grátis)',
                                MarketplaceSource.all => 'Todas as fontes (OLX + Facebook + Mercado Livre + Enjoei)',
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
                      MarketplaceSource.olx => 'A OLX usa o plano gratuito da RapidAPI (1.000 buscas/mês). Configure RAPIDAPI_KEY no Painel admin.',
                      MarketplaceSource.facebook => 'O Facebook usa o plano gratuito da RapidAPI (200 buscas/mês). Configure RAPIDAPI_KEY no Painel admin.',
                      MarketplaceSource.mercadoLivre => 'O Mercado Livre usa a API oficial gratuita. Configure MERCADOLIVRE_CLIENT_ID/SECRET ou MERCADOLIVRE_ACCESS_TOKEN no servidor.',
                      MarketplaceSource.all => 'Consulta OLX, Facebook, Mercado Livre e Enjoei em paralelo; se uma fonte falhar, mostra os resultados das demais.',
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
                          initialValue: _state.isEmpty ? null : _state,
                          decoration: const InputDecoration(labelText: 'Estado *'),
                          items: BrazilianStates.all
                              .map((state) => DropdownMenuItem(value: state, child: Text(state)))
                              .toList(),
                          onChanged: _changeState,
                          validator: (value) =>
                              value == null || value.isEmpty ? 'Selecione o estado.' : null,
                        ),
                        RawAutocomplete<_CityOption>(
                          textEditingController: _cityController,
                          focusNode: _cityFocusNode,
                          displayStringForOption: (option) => option.name,
                          optionsBuilder: (value) => _citySuggestions(value.text),
                          onSelected: _selectCity,
                          fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                            return TextFormField(
                              controller: controller,
                              focusNode: focusNode,
                              decoration: InputDecoration(
                                labelText: 'Cidade *',
                                hintText: 'Digite e selecione a cidade',
                                helperText: 'Sugestões do IBGE; você também pode digitar.',
                                suffixIcon: _loadingCities
                                    ? const Padding(
                                        padding: EdgeInsets.all(14),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                      )
                                    : const Icon(LucideIcons.mapPin, size: 18),
                              ),
                              validator: (value) => value == null || value.trim().isEmpty
                                  ? 'Selecione ou informe a cidade.'
                                  : null,
                              onFieldSubmitted: (_) => onFieldSubmitted(),
                            );
                          },
                          optionsViewBuilder: (context, onSelected, options) {
                            return Align(
                              alignment: Alignment.topLeft,
                              child: Material(
                                elevation: 8,
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxHeight: 280, maxWidth: 420),
                                  child: ListView.builder(
                                    padding: EdgeInsets.zero,
                                    shrinkWrap: true,
                                    itemCount: options.length,
                                    itemBuilder: (context, index) {
                                      final option = options.elementAt(index);
                                      return ListTile(
                                        dense: true,
                                        title: Text('${option.name} — ${option.state}'),
                                        onTap: () => onSelected(option),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            );
                          },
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
              color: context.palette.primarySoft,
              borderRadius: BorderRadius.circular(999),
            ),
                child: Row(
                  children: [
                    Icon(LucideIcons.search, size: 10, color: context.palette.primary),
                SizedBox(width: 4),
                Text(
                  'BUSCAS',
                  style: TextStyle(
                    fontFamily: 'Sora',
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: context.palette.primary,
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
      color: selected ? context.palette.primarySoft : Theme.of(context).colorScheme.surface,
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
                  ? context.palette.primary.withValues(alpha: 0.45)
                  : Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? context.palette.primary : Theme.of(context).colorScheme.onSurfaceVariant,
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
                        color: selected ? context.palette.primary : Theme.of(context).colorScheme.onSurface,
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
