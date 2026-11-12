import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/service_order.dart';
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

class ServiceOrderFormPage extends ConsumerStatefulWidget {
  const ServiceOrderFormPage({super.key});

  @override
  ConsumerState<ServiceOrderFormPage> createState() => _ServiceOrderFormPageState();
}

class _ServiceOrderFormPageState extends ConsumerState<ServiceOrderFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _customerController = TextEditingController();
  final _phoneController = TextEditingController();
  final _documentController = TextEditingController();
  final _deviceController = TextEditingController();
  final _imeiController = TextEditingController();
  final _serviceController = TextEditingController();
  final _conditionController = TextEditingController();
  final _serviceValueController = TextEditingController();
  final _partsCostController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _openedAt = DateTime.now();
  DateTime? _estimatedDelivery;
  bool _saving = false;

  @override
  void dispose() {
    _customerController.dispose();
    _phoneController.dispose();
    _documentController.dispose();
    _deviceController.dispose();
    _imeiController.dispose();
    _serviceController.dispose();
    _conditionController.dispose();
    _serviceValueController.dispose();
    _partsCostController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final order = ServiceOrder(
        id: '',
        storeId: '',
        customerName: _customerController.text.trim(),
        customerPhone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
        customerDocument: _documentController.text.trim().isEmpty ? null : _documentController.text.trim(),
        device: _deviceController.text.trim(),
        imei: _imeiController.text.trim().isEmpty ? null : _imeiController.text.trim(),
        serviceDescription: _serviceController.text.trim(),
        entryCondition: _conditionController.text.trim().isEmpty ? null : _conditionController.text.trim(),
        status: ServiceOrderStatus.open,
        openedAt: _openedAt,
        estimatedDelivery: _estimatedDelivery,
        serviceValueCents: Formatters.parseCurrencyToCents(_serviceValueController.text),
        partsCostCents: Formatters.parseCurrencyToCents(_partsCostController.text),
        notes: _notesController.text.trim(),
      );
      await ref.read(repositoryProvider).saveServiceOrder(order);
      ref.invalidate(serviceOrdersProvider);
      ref.invalidate(dashboardProvider);
      if (!mounted) return;
      AppSnackbar.success(context, 'Ordem de serviço aberta.');
      context.go('/ordem-de-servico');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao abrir OS: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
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
            _Breadcrumb(onParent: () => context.go('/ordem-de-servico')),
            PageHeader(
              title: 'Nova OS',
              actions: [
                OutlinedButton(
                  onPressed: () => context.go('/ordem-de-servico'),
                  child: const Text('Cancelar'),
                ),
                GradientButton(
                  label: 'Abrir OS',
                  icon: LucideIcons.check,
                  loading: _saving,
                  onPressed: _save,
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Cliente', icon: LucideIcons.user),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        TextFormField(
                          controller: _customerController,
                          decoration: const InputDecoration(
                            labelText: 'Nome do cliente *',
                            hintText: 'Nome completo',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty ? 'Informe o cliente.' : null,
                        ),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Telefone (opcional)',
                            hintText: '(00) 00000-0000',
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
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _documentController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'CPF (opcional)',
                      hintText: 'Só se for necessário no comprovante',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Bem e serviço', icon: LucideIcons.wrench),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        TextFormField(
                          controller: _deviceController,
                          decoration: const InputDecoration(
                            labelText: 'O que o cliente deixou *',
                            hintText: 'Ex: iPhone 11 preto 64GB',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty ? 'Descreva o aparelho.' : null,
                        ),
                        TextFormField(
                          controller: _imeiController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'IMEI / nº de série (opcional)',
                            hintText: 'Identificação do aparelho',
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
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _serviceController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Serviço combinado *',
                      hintText: 'Ex: troca de tela; não liga — revisar placa',
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty ? 'Descreva o serviço.' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _conditionController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Estado de entrada e observações (opcional)',
                      hintText: 'Ex: carcaça riscada, sem chip, sem capinha',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Prazo e valor', icon: LucideIcons.calendar),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _openedAt,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(const Duration(days: 3650)),
                            );
                            if (picked != null) setState(() => _openedAt = picked);
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Abertura',
                              suffixIcon: Icon(LucideIcons.calendar, size: 16),
                            ),
                            child: Text(Formatters.date(_openedAt)),
                          ),
                        ),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _estimatedDelivery ?? DateTime.now().add(const Duration(days: 3)),
                              firstDate: DateTime.now(),
                              lastDate: DateTime.now().add(const Duration(days: 3650)),
                            );
                            if (picked != null) setState(() => _estimatedDelivery = picked);
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Previsão de entrega (opcional)',
                              suffixIcon: Icon(LucideIcons.calendar, size: 16),
                            ),
                            child: Text(
                              _estimatedDelivery == null
                                  ? 'Sem previsão'
                                  : Formatters.date(_estimatedDelivery!),
                            ),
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
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        TextFormField(
                          controller: _serviceValueController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Valor do serviço (opcional)',
                            prefixText: 'R\$ ',
                          ),
                        ),
                        TextFormField(
                          controller: _partsCostController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Custo de peças (opcional)',
                            prefixText: 'R\$ ',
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
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesController,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Observações (opcional)',
                      hintText: 'Combinados, autorização do cliente, etc.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            GradientButton(
              label: 'Abrir ordem de serviço',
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
                    Icon(LucideIcons.wrench, size: 10, color: context.palette.primary),
                SizedBox(width: 4),
                Text(
                  'ORDENS DE SERVIÇO',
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
            child: Text('Nova OS', style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
