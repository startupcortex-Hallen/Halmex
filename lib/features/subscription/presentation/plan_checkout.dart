import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/models/checkout_session.dart';
import '../../../core/models/plan.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/repositories/payment_repository.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/checkout_navigation.dart';

Future<void> startInfinitePayPlanCheckout({
  required BuildContext context,
  required WidgetRef ref,
  required Plan plan,
}) {
  return _startInfinitePayCheckout(
    context: context,
    ref: ref,
    createSession: (repository) =>
        repository.createInfinitepayPlanCheckout(planSlug: plan.slug),
    waitingMessage:
        'Finalize o pagamento na InfinitePay (Pix ou cartão). Ao voltar, '
        'toque em "Verificar pagamento" para liberar seu plano.',
    successMessage: 'Pagamento aprovado! Assinatura ativada.',
    pendingMessage:
        'A InfinitePay ainda não confirmou o pagamento. '
        'Aguarde alguns instantes e verifique novamente.',
  );
}

Future<void> _startInfinitePayCheckout({
  required BuildContext context,
  required WidgetRef ref,
  required Future<SignupCheckout> Function(PaymentRepository repository)
  createSession,
  required String waitingMessage,
  required String successMessage,
  required String pendingMessage,
}) async {
  final repository = ref.read(paymentRepositoryProvider);
  if (repository == null) {
    AppSnackbar.info(context, 'Pagamento indisponível no modo demonstração.');
    return;
  }
  var loadingOpen = true;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => const _CheckoutLoadingDialog(),
  );

  try {
    final session = await createSession(repository);
    final uri = Uri.tryParse(session.checkoutUrl);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw const AppException('Link de checkout indisponível.');
    }
    if (kIsWeb) {
      if (loadingOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        loadingOpen = false;
      }
      final opened = await openCheckoutUri(uri);
      if (!opened) {
        throw const AppException('Não foi possível abrir o pagamento.');
      }
      return;
    }
    final opened = await openCheckoutUri(uri);
    if (!opened) {
      throw const AppException(
        'Não foi possível abrir o navegador para o pagamento.',
      );
    }
    if (loadingOpen && context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      loadingOpen = false;
    }
    if (!context.mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Pagamento aberto no navegador'),
        content: Text(waitingMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Fechar'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.of(dialogContext).pop();
              await verifySignupPayment(
                context: context,
                ref: ref,
                orderNsu: session.orderNsu,
                successMessage: successMessage,
                pendingMessage: pendingMessage,
              );
            },
            child: const Text('Verificar pagamento'),
          ),
        ],
      ),
    );
  } catch (error) {
    if (loadingOpen && context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      loadingOpen = false;
    }
    if (context.mounted) {
      AppSnackbar.error(context, friendlyError(error));
    }
  } finally {
    if (loadingOpen && context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }
}

Future<void> verifySignupPayment({
  required BuildContext context,
  required WidgetRef ref,
  required String orderNsu,
  String successMessage = 'Pagamento aprovado!',
  String pendingMessage =
      'O pagamento ainda não foi confirmado. Aguarde alguns instantes e verifique novamente.',
}) async {
  final repository = ref.read(paymentRepositoryProvider);
  if (repository == null) return;
  try {
    if (context.mounted) {
      AppSnackbar.info(context, 'Consultando o pagamento...');
    }
    final verification = await repository.verifySignupCheckout(
      orderNsu: orderNsu,
    );
    refreshCheckoutStatus(ref);
    if (!context.mounted) return;
    if (verification.completed) {
      AppSnackbar.success(context, successMessage);
      return;
    }
    if (verification.failed) {
      AppSnackbar.error(
        context,
        'O pagamento não foi aprovado. Tente novamente com outro método.',
      );
      return;
    }
    AppSnackbar.info(context, pendingMessage);
  } catch (error) {
    if (context.mounted) {
      AppSnackbar.error(context, friendlyError(error));
    }
  }
}

void refreshCheckoutStatus(WidgetRef ref) {
  ref.invalidate(subscriptionProvider);
  ref.invalidate(usageProvider);
  ref.invalidate(plansProvider);
  ref.invalidate(storeProvider);
  ref.invalidate(vipSupplierDirectoryProvider);
}

class _CheckoutLoadingDialog extends StatelessWidget {
  const _CheckoutLoadingDialog();

  @override
  Widget build(BuildContext context) {
    return const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: 16),
            Expanded(child: Text('Preparando o checkout seguro...')),
          ],
        ),
      ),
    );
  }
}
