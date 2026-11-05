import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:printing/printing.dart';

import '../../../core/models/document_template.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/document_pdf.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/section_label.dart';

class DocumentsPage extends ConsumerStatefulWidget {
  const DocumentsPage({super.key});

  @override
  ConsumerState<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends ConsumerState<DocumentsPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final templates = DocumentTemplate.catalog;
    final grouped = <DocumentCategory, List<DocumentTemplate>>{};
    for (final template in templates) {
      grouped.putIfAbsent(template.category, () => []).add(template);
    }

    return PageScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeader(title: 'Documentos'),
          const SizedBox(height: AppTokens.space4),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Documentos')),
              ButtonSegment(value: 1, label: Text('Modelos')),
            ],
            selected: {_tab},
            onSelectionChanged: (value) => setState(() => _tab = value.first),
            showSelectedIcon: false,
          ),
          const SizedBox(height: AppTokens.space4),
          Text(
            _tab == 0
                ? 'Preenchidos com seus dados e prontos para mandar no WhatsApp, imprimir e assinar.'
                : 'Modelos prontos para usar. Escolha um e gere o documento.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: AppTokens.space5),
          if (_tab == 0) ...[
            _CategorySection(
              title: 'Da venda',
              icon: LucideIcons.shoppingCart,
              templates: grouped[DocumentCategory.sale] ?? [],
              onTap: _openGenerator,
            ),
            _CategorySection(
              title: 'Do fiado',
              icon: LucideIcons.coins,
              templates: grouped[DocumentCategory.fiado] ?? [],
              onTap: _openGenerator,
            ),
            _CategorySection(
              title: 'Da ordem de serviço',
              icon: LucideIcons.wrench,
              templates: grouped[DocumentCategory.serviceOrder] ?? [],
              onTap: _openGenerator,
            ),
            _CategorySection(
              title: 'Avulsos',
              icon: LucideIcons.fileText,
              templates: grouped[DocumentCategory.misc] ?? [],
              onTap: _openGenerator,
            ),
          ] else
            Column(
              children: templates
                  .map(
                    (template) => Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.space3),
                      child: _TemplateTile(
                        template: template,
                        onTap: () => _openGenerator(template),
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Future<void> _openGenerator(DocumentTemplate template) async {
    final formKey = GlobalKey<FormState>();
    final customerController = TextEditingController();
    final descriptionController = TextEditingController();
    final amountController = TextEditingController();
    final termsController = TextEditingController();
    final store = ref.read(storeProvider).valueOrNull;
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(template.title, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(template.description, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: customerController,
                    decoration: const InputDecoration(labelText: 'Cliente *'),
                    validator: (value) =>
                        value == null || value.trim().isEmpty ? 'Informe o cliente.' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: descriptionController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Descrição do produto/serviço *',
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty ? 'Informe a descrição.' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Valor (R\$) *',
                      prefixText: 'R\$ ',
                    ),
                    validator: (value) {
                      if (Formatters.parseCurrencyToCents(value ?? '') <= 0) {
                        return 'Informe o valor.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: termsController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'Termos (opcional)'),
                  ),
                  const SizedBox(height: 16),
                  GradientButton(
                    label: 'Gerar PDF',
                    icon: LucideIcons.download,
                    expand: true,
                    onPressed: () {
                      if (!formKey.currentState!.validate()) return;
                      Navigator.of(context).pop(true);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (result == true) {
      final bytes = await DocumentPdf.build(
        title: template.title,
        storeName: store?.name ?? 'Minha loja',
        storeDocument: store?.documentEmitterDocument ?? '',
        customerName: customerController.text.trim(),
        description: descriptionController.text.trim(),
        amountCents: Formatters.parseCurrencyToCents(amountController.text),
        date: DateTime.now(),
        terms: termsController.text.trim(),
      );
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      if (!mounted) return;
      AppSnackbar.success(context, 'Documento gerado.');
    }
    customerController.dispose();
    descriptionController.dispose();
    amountController.dispose();
    termsController.dispose();
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.title,
    required this.icon,
    required this.templates,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final List<DocumentTemplate> templates;
  final ValueChanged<DocumentTemplate> onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(label: title, icon: icon),
        const SizedBox(height: AppTokens.space2),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 1000 ? 3 : constraints.maxWidth >= 640 ? 2 : 1;
            final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: templates
                  .map(
                    (template) => SizedBox(
                      width: width,
                      child: _TemplateTile(template: template, onTap: () => onTap(template)),
                    ),
                  )
                  .toList(),
            );
          },
        ),
        const SizedBox(height: AppTokens.space4),
      ],
    );
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({required this.template, required this.onTap});

  final DocumentTemplate template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = switch (template.iconName) {
      'receipt' => LucideIcons.receipt,
      'shield' => LucideIcons.shield,
      'swap' => LucideIcons.repeat2,
      'handshake' => LucideIcons.users,
      'checkCircle' => LucideIcons.checkCircle2,
      'clipboard' => LucideIcons.clipboard,
      'file' => LucideIcons.file,
      'handCoins' => LucideIcons.coins,
      'shieldCheck' => LucideIcons.shieldCheck,
      _ => LucideIcons.fileText,
    };
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppTokens.space4),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
            ),
            child: Icon(icon, size: 19, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(template.title, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 3),
                Text(
                  template.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Icon(
            LucideIcons.chevronRight,
            size: 16,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
