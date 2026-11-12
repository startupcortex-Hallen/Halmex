import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/ad_generation.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/section_label.dart';

class AdOptimizerFormPage extends ConsumerStatefulWidget {
  const AdOptimizerFormPage({super.key});

  @override
  ConsumerState<AdOptimizerFormPage> createState() => _AdOptimizerFormPageState();
}

class _AdOptimizerFormPageState extends ConsumerState<AdOptimizerFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _productController = TextEditingController();
  final _priceController = TextEditingController();
  final _detailsController = TextEditingController();
  String _condition = 'Usado';
  String _platform = 'OLX';
  String? _result;
  bool _loading = false;

  @override
  void dispose() {
    _productController.dispose();
    _priceController.dispose();
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _result = null;
    });
    try {
      final content = await ref.read(repositoryProvider).generateAdCopy(
            product: _productController.text.trim(),
            condition: _condition,
            price: _priceController.text.trim(),
            platform: _platform,
            details: _detailsController.text.trim(),
          );
      if (!mounted) return;
      setState(() => _result = content);
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao gerar anúncio: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_result == null) return;
    try {
      await ref.read(repositoryProvider).saveAdGeneration(
            AdGeneration(
              id: const Uuid().v4(),
              product: _productController.text.trim(),
              platform: _platform,
              content: _result!,
              createdAt: DateTime.now(),
            ),
          );
      ref.invalidate(adGenerationsProvider);
      if (!mounted) return;
      AppSnackbar.success(context, 'Geração salva.');
      context.go('/anuncios/otimizar');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao salvar geração: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PageScaffold(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Breadcrumb(onParent: () => context.go('/anuncios/otimizar')),
            PageHeader(
              title: 'Nova otimização',
              actions: [
                OutlinedButton(
                  onPressed: () => context.go('/anuncios/otimizar'),
                  child: const Text('Cancelar'),
                ),
                GradientButton(
                  label: 'Gerar anúncio',
                  icon: LucideIcons.sparkles,
                  loading: _loading,
                  onPressed: _generate,
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Dados do anúncio', icon: LucideIcons.wand2),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                children: [
                  TextFormField(
                    controller: _productController,
                    decoration: const InputDecoration(
                      labelText: 'Produto *',
                      hintText: 'Ex: iPhone 13 128Gb',
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty ? 'Informe o produto.' : null,
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        DropdownButtonFormField<String>(
                          initialValue: _condition,
                          decoration: const InputDecoration(labelText: 'Condição'),
                          items: const [
                            DropdownMenuItem(value: 'Novo', child: Text('Novo')),
                            DropdownMenuItem(value: 'Usado', child: Text('Usado')),
                            DropdownMenuItem(value: 'Recondicionado', child: Text('Recondicionado')),
                          ],
                          onChanged: (value) => setState(() => _condition = value ?? _condition),
                        ),
                        TextFormField(
                          controller: _priceController,
                          decoration: const InputDecoration(
                            labelText: 'Preço (R\$) *',
                            prefixText: 'R\$ ',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty ? 'Informe o preço.' : null,
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: _platform,
                          decoration: const InputDecoration(labelText: 'Plataforma'),
                          items: const [
                            DropdownMenuItem(value: 'OLX', child: Text('OLX')),
                            DropdownMenuItem(value: 'Facebook', child: Text('Facebook')),
                            DropdownMenuItem(value: 'Enjoei', child: Text('Enjoei')),
                          ],
                          onChanged: (value) => setState(() => _platform = value ?? _platform),
                        ),
                      ];
                      return wide
                          ? Row(
                              children: [
                                Expanded(child: fields[0]),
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
                  TextFormField(
                    controller: _detailsController,
                    minLines: 3,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      labelText: 'Detalhes adicionais',
                      hintText: 'Bateria, acessórios, condição, garantia...',
                    ),
                  ),
                  const SizedBox(height: 14),
                  GradientButton(
                    label: 'Gerar anúncio com IA',
                    icon: LucideIcons.sparkles,
                    loading: _loading,
                    expand: true,
                    onPressed: _generate,
                  ),
                ],
              ),
            ),
            if (_result != null) ...[
              const SizedBox(height: AppTokens.space5),
              SectionLabel(label: 'Anúncio gerado', icon: LucideIcons.fileText),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      _result!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: _result!));
                              if (context.mounted) AppSnackbar.success(context, 'Texto copiado.');
                            },
                            icon: const Icon(LucideIcons.copy, size: 16),
                            label: const Text('Copiar'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: GradientButton(
                            label: 'Salvar geração',
                            icon: LucideIcons.check,
                            compact: true,
                            onPressed: _save,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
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
                    Icon(LucideIcons.wand2, size: 10, color: context.palette.primary),
                SizedBox(width: 4),
                Text(
                  'OTIMIZADOR',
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
            child: Text('Nova otimização', style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
