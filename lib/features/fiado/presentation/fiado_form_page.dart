import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/fiado.dart';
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

class FiadoFormPage extends ConsumerStatefulWidget {
  const FiadoFormPage({super.key});

  @override
  ConsumerState<FiadoFormPage> createState() => _FiadoFormPageState();
}

class _FiadoFormPageState extends ConsumerState<FiadoFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _customerController = TextEditingController();
  final _phoneController = TextEditingController();
  final _totalController = TextEditingController();
  final _downPaymentController = TextEditingController(text: '0,00');
  final _installmentsController = TextEditingController(text: '3');
  final _descriptionController = TextEditingController();
  DateTime _date = DateTime.now();
  bool _saving = false;

  @override
  void dispose() {
    _customerController.dispose();
    _phoneController.dispose();
    _totalController.dispose();
    _downPaymentController.dispose();
    _installmentsController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  int get _total => Formatters.parseCurrencyToCents(_totalController.text);
  int get _downPayment => Formatters.parseCurrencyToCents(_downPaymentController.text);
  int get _financed => (_total - _downPayment).clamp(0, 1 << 31);

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final count = int.tryParse(_installmentsController.text.trim()) ?? 1;
    if (_financed <= 0) {
      AppSnackbar.error(context, 'O valor financiado precisa ser maior que zero.');
      return;
    }
    setState(() => _saving = true);
    try {
      final base = _financed ~/ count;
      final installments = List.generate(count, (index) {
        return FiadoInstallment(
          id: const Uuid().v4(),
          number: index + 1,
          dueDate: DateTime(_date.year, _date.month + index + 1, _date.day),
          amountCents: index == count - 1 ? _financed - base * (count - 1) : base,
        );
      });
      final fiado = Fiado(
        id: '',
        storeId: '',
        customerId: '',
        customerName: _customerController.text.trim(),
        customerPhone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
        totalCents: _total,
        paidCents: _downPayment,
        status: _downPayment >= _total ? FiadoStatus.paid : FiadoStatus.open,
        createdAt: _date,
        installments: installments,
        description: _descriptionController.text.trim(),
      );
      await ref.read(repositoryProvider).saveFiado(fiado);
      ref.invalidate(fiadosProvider);
      ref.invalidate(dashboardProvider);
      if (!mounted) return;
      AppSnackbar.success(context, 'Fiado cadastrado.');
      context.go('/fiado');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao cadastrar fiado: $error');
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
            _Breadcrumb(onParent: () => context.go('/fiado')),
            PageHeader(
              title: 'Novo fiado',
              actions: [
                OutlinedButton(onPressed: () => context.go('/fiado'), child: const Text('Cancelar')),
                GradientButton(
                  label: 'Cadastrar fiado',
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
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth > 700;
                  final fields = [
                    TextFormField(
                      controller: _customerController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Cliente *',
                        hintText: 'Nome do cliente',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty ? 'Informe o cliente.' : null,
                    ),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Telefone',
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
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Valores', icon: LucideIcons.wallet),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth > 700;
                      final fields = [
                        TextFormField(
                          controller: _totalController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Valor total (R\$) *',
                            prefixText: 'R\$ ',
                          ),
                          validator: (value) {
                            if (Formatters.parseCurrencyToCents(value ?? '') <= 0) {
                              return 'Informe o valor total.';
                            }
                            return null;
                          },
                        ),
                        TextFormField(
                          controller: _downPaymentController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'Entrada (opcional)',
                            prefixText: 'R\$ ',
                          ),
                        ),
                        TextFormField(
                          controller: _installmentsController,
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(labelText: 'Número de parcelas *'),
                          validator: (value) {
                            final parsed = int.tryParse(value?.trim() ?? '');
                            if (parsed == null || parsed < 1) return 'Informe as parcelas.';
                            return null;
                          },
                        ),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _date,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(const Duration(days: 3650)),
                            );
                            if (picked != null) setState(() => _date = picked);
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Data',
                              suffixIcon: Icon(LucideIcons.calendar, size: 16),
                            ),
                            child: Text(Formatters.date(_date)),
                          ),
                        ),
                      ];
                      return wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: fields[0]),
                                const SizedBox(width: 12),
                                Expanded(child: fields[1]),
                                const SizedBox(width: 12),
                                Expanded(child: fields[2]),
                                const SizedBox(width: 12),
                                Expanded(child: fields[3]),
                              ],
                            )
                          : Column(
                              children: [
                                fields[0],
                                const SizedBox(height: 12),
                                fields[1],
                                const SizedBox(height: 12),
                                fields[2],
                                const SizedBox(height: 12),
                                fields[3],
                              ],
                            );
                    },
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.palette.primarySoft,
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(color: context.palette.primary.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.calculator, size: 18, color: context.palette.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                        'Valor financiado: ${Formatters.currency(_financed)}',
                        style: TextStyle(
                              fontFamily: 'Sora',
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: context.palette.primary,
                            ),
                          ),
                        ),
                        if (_financed > 0)
                          Text(
                            '${int.tryParse(_installmentsController.text) ?? 1}x de ${Formatters.currency(_financed ~/ (int.tryParse(_installmentsController.text) ?? 1))}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            SectionLabel(label: 'Detalhes', icon: LucideIcons.fileText),
            const SizedBox(height: AppTokens.space2),
            AppCard(
              child: TextFormField(
                controller: _descriptionController,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Descrição (opcional)',
                  hintText: 'Detalhes do fiado...',
                ),
              ),
            ),
            const SizedBox(height: AppTokens.space5),
            GradientButton(
              label: 'Cadastrar fiado',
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
                    Icon(LucideIcons.coins, size: 10, color: context.palette.primary),
                SizedBox(width: 4),
                Text(
                  'FIADOS',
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
            child: Text('Novo fiado', style: Theme.of(context).textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
