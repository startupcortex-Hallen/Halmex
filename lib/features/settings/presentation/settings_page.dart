import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/store.dart';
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

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _bankController = TextEditingController();
  final _pixKeyController = TextEditingController();
  final _pixNameController = TextEditingController();
  final _pixCityController = TextEditingController();
  final _emitterNameController = TextEditingController();
  final _emitterDocumentController = TextEditingController();
  final _telegramChatController = TextEditingController();
  final _notificationEmailController = TextEditingController();
  final _notificationWhatsappController = TextEditingController();
  String _pixType = 'CPF';
  bool _pushEnabled = true;
  bool _telegramEnabled = false;
  bool _emailEnabled = false;
  bool _whatsappEnabled = false;
  bool _loaded = false;
  bool _prefsLoaded = false;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _bankController.dispose();
    _pixKeyController.dispose();
    _pixNameController.dispose();
    _pixCityController.dispose();
    _emitterNameController.dispose();
    _emitterDocumentController.dispose();
    _telegramChatController.dispose();
    _notificationEmailController.dispose();
    _notificationWhatsappController.dispose();
    super.dispose();
  }

  void _load(Store store) {
    if (_loaded) return;
    _loaded = true;
    _nameController.text = store.ownerName.isEmpty ? store.name : store.ownerName;
    _phoneController.text = store.phone ?? '';
    _bankController.text = store.bankName ?? '';
    _pixKeyController.text = store.pixKey ?? '';
    _pixNameController.text = store.pixReceiverName ?? '';
    _pixCityController.text = store.pixReceiverCity ?? '';
    _emitterNameController.text = store.documentEmitterName ?? '';
    _emitterDocumentController.text = store.documentEmitterDocument ?? '';
    _pixType = store.pixKeyType;
  }

  void _loadPreferences(Map<String, dynamic> prefs) {
    if (_prefsLoaded || prefs.isEmpty) return;
    _prefsLoaded = true;
    _pushEnabled = prefs['push_enabled'] as bool? ?? true;
    _telegramEnabled = prefs['telegram_enabled'] as bool? ?? false;
    _emailEnabled = prefs['email_enabled'] as bool? ?? false;
    _whatsappEnabled = prefs['whatsapp_enabled'] as bool? ?? false;
    _telegramChatController.text = prefs['telegram_chat_id'] as String? ?? '';
    _notificationEmailController.text = prefs['email'] as String? ?? '';
    _notificationWhatsappController.text = prefs['whatsapp'] as String? ?? '';
  }

  Future<void> _save(Store store) async {
    setState(() => _saving = true);
    try {
      final updated = store.copyWith(
        ownerName: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        bankName: _bankController.text.trim(),
        pixKeyType: _pixType,
        pixKey: _pixKeyController.text.trim(),
        pixReceiverName: _pixNameController.text.trim(),
        pixReceiverCity: _pixCityController.text.trim(),
        documentEmitterName: _emitterNameController.text.trim(),
        documentEmitterDocument: _emitterDocumentController.text.trim(),
      );
      await ref.read(repositoryProvider).updateStore(updated);
      await ref.read(repositoryProvider).saveNotificationPreferences({
        'push_enabled': _pushEnabled,
        'telegram_enabled': _telegramEnabled,
        'email_enabled': _emailEnabled,
        'whatsapp_enabled': _whatsappEnabled,
        'telegram_chat_id': _telegramChatController.text.trim(),
        'email': _notificationEmailController.text.trim(),
        'whatsapp': _notificationWhatsappController.text.trim(),
      });
      ref.invalidate(storeProvider);
      ref.invalidate(notificationPreferencesProvider);
      if (mounted) AppSnackbar.success(context, 'Configurações salvas.');
    } catch (error) {
      if (mounted) AppSnackbar.error(context, 'Erro ao salvar: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final storeAsync = ref.watch(storeProvider);
    final user = ref.watch(authStateProvider).user;
    final themeMode = ref.watch(themeModeProvider);
    final prefs = ref.watch(notificationPreferencesProvider).valueOrNull;
    if (prefs != null) _loadPreferences(prefs);
    return storeAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('Erro ao carregar configurações: $error')),
      data: (store) {
        _load(store);
        return PageScaffold(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PageHeader(title: 'Configurações'),
              const SizedBox(height: AppTokens.space4),
              SectionLabel(label: 'Perfil', icon: LucideIcons.user),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: AppColors.primarySoft,
                          child: Text(
                            Formatters.initials(_nameController.text.isEmpty ? 'Loja' : _nameController.text),
                            style: const TextStyle(
                              fontFamily: 'Sora',
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextFormField(
                                controller: _nameController,
                                decoration: const InputDecoration(labelText: 'Nome'),
                                onChanged: (_) => setState(() {}),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                user?.email ?? '',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Telefone',
                        hintText: '(00) 00000-0000',
                        prefixIcon: Icon(LucideIcons.phone, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(label: 'Aparência', icon: LucideIcons.sun),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tema escuro'),
                  subtitle: const Text('O BriquePRO usa o tema escuro por padrão.'),
                  value: themeMode == ThemeMode.dark,
                  onChanged: (value) {
                    ref.read(themeModeProvider.notifier).setMode(
                          value ? ThemeMode.dark : ThemeMode.light,
                        );
                  },
                ),
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(label: 'Notificações', icon: LucideIcons.bell),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Push no dispositivo'),
                      subtitle: const Text('Depende do FCM configurado no build mobile.'),
                      value: _pushEnabled,
                      onChanged: (value) => setState(() => _pushEnabled = value),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Telegram'),
                      subtitle: const Text('Alertas de oportunidades, fiado e assinatura.'),
                      value: _telegramEnabled,
                      onChanged: (value) => setState(() => _telegramEnabled = value),
                    ),
                    if (_telegramEnabled)
                      TextFormField(
                        controller: _telegramChatController,
                        decoration: const InputDecoration(
                          labelText: 'Chat ID do Telegram',
                          hintText: 'Ex: 123456789',
                        ),
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('E-mail'),
                      value: _emailEnabled,
                      onChanged: (value) => setState(() => _emailEnabled = value),
                    ),
                    if (_emailEnabled)
                      TextFormField(
                        controller: _notificationEmailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(labelText: 'E-mail para alertas'),
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('WhatsApp'),
                      subtitle: const Text('Em manutenção no original; requer provedor.'),
                      value: _whatsappEnabled,
                      onChanged: (value) => setState(() => _whatsappEnabled = value),
                    ),
                    if (_whatsappEnabled)
                      TextFormField(
                        controller: _notificationWhatsappController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'WhatsApp para alertas'),
                      ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'As preferências são salvas. O envio real depende de bot/FCM/provedor configurado.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(label: 'Cadastro bancário / Pix', icon: LucideIcons.creditCard),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  children: [
                    Text(
                      'Configure sua conta para gerar QR Code PIX no botão do topo do app.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 700;
                        final fields = [
                          TextFormField(
                            controller: _bankController,
                            decoration: const InputDecoration(
                              labelText: 'Nome do banco',
                              hintText: 'Ex: Nubank, Inter, Bradesco',
                            ),
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: _pixType,
                            decoration: const InputDecoration(labelText: 'Tipo de chave Pix'),
                            items: const [
                              DropdownMenuItem(value: 'CPF', child: Text('CPF')),
                              DropdownMenuItem(value: 'CNPJ', child: Text('CNPJ')),
                              DropdownMenuItem(value: 'E-mail', child: Text('E-mail')),
                              DropdownMenuItem(value: 'Telefone', child: Text('Telefone')),
                              DropdownMenuItem(value: 'Aleatória', child: Text('Aleatória')),
                            ],
                            onChanged: (value) => setState(() => _pixType = value ?? _pixType),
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
                      controller: _pixKeyController,
                      decoration: const InputDecoration(
                        labelText: 'Chave Pix',
                        hintText: 'Digite a chave Pix',
                      ),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 700;
                        final fields = [
                          TextFormField(
                            controller: _pixNameController,
                            decoration: const InputDecoration(labelText: 'Nome do recebedor'),
                          ),
                          TextFormField(
                            controller: _pixCityController,
                            decoration: const InputDecoration(labelText: 'Cidade do recebedor'),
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
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(label: 'Dados do emissor (documentos)', icon: LucideIcons.fileText),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                child: Column(
                  children: [
                    Text(
                      'Como você aparece nos recibos, termos e declarações gerados em Documentos.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth > 700;
                        final fields = [
                          TextFormField(
                            controller: _emitterNameController,
                            decoration: const InputDecoration(labelText: 'Nome / razão social'),
                          ),
                          TextFormField(
                            controller: _emitterDocumentController,
                            decoration: const InputDecoration(labelText: 'CPF / CNPJ'),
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
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space5),
              GradientButton(
                label: 'Salvar configurações',
                icon: LucideIcons.check,
                loading: _saving,
                expand: true,
                onPressed: () => _save(store),
              ),
              const SizedBox(height: AppTokens.space5),
              SectionLabel(label: 'Atalhos', icon: LucideIcons.link),
              const SizedBox(height: AppTokens.space2),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(LucideIcons.creditCard, size: 18),
                      title: const Text('Minha assinatura'),
                      trailing: const Icon(LucideIcons.chevronRight, size: 16),
                      onTap: () => context.go('/assinatura'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(LucideIcons.helpCircle, size: 18),
                      title: const Text('Como usar'),
                      trailing: const Icon(LucideIcons.chevronRight, size: 16),
                      onTap: () => context.go('/como-usar'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(LucideIcons.fileText, size: 18),
                      title: const Text('Termos de uso'),
                      trailing: const Icon(LucideIcons.chevronRight, size: 16),
                      onTap: () => context.go('/termos'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(LucideIcons.shield, size: 18),
                      title: const Text('Privacidade'),
                      trailing: const Icon(LucideIcons.chevronRight, size: 16),
                      onTap: () => context.go('/politica-de-privacidade'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.space4),
            ],
          ),
        );
      },
    );
  }
}
