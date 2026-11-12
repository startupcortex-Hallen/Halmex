import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../shared/widgets/status_badge.dart';

Future<void> showAcademyQuiz(
  BuildContext context,
  WidgetRef ref,
  String quizId,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => AcademyQuizDialog(quizId: quizId),
  );
}

class AcademyQuizDialog extends ConsumerStatefulWidget {
  const AcademyQuizDialog({super.key, required this.quizId});

  final String quizId;

  @override
  ConsumerState<AcademyQuizDialog> createState() => _AcademyQuizDialogState();
}

class _AcademyQuizDialogState extends ConsumerState<AcademyQuizDialog> {
  final Map<String, String> _answers = {};
  AcademyQuizAttemptResult? _result;
  bool _submitting = false;

  @override
  Widget build(BuildContext context) {
    final quizAsync = ref.watch(academyQuizProvider(widget.quizId));
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 680,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.space5),
          child: quizAsync.when(
            loading: () => const SizedBox(
              height: 220,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Questionário indisponível',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Fechar'),
                  ),
                ),
              ],
            ),
            data: (quiz) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: context.palette.primarySoft,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      ),
                      child: Icon(
                        LucideIcons.clipboardList,
                        color: context.palette.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            quiz.title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          if (quiz.description.isNotEmpty)
                            Text(
                              quiz.description,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.x),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space3),
                Wrap(
                  spacing: 8,
                  children: [
                    StatusBadge(
                      label: 'Nota mínima ${quiz.passingScore}%',
                      tone: BadgeTone.info,
                      compact: true,
                    ),
                    if (quiz.maxAttempts > 0)
                      StatusBadge(
                        label: '${quiz.maxAttempts} tentativas',
                        tone: BadgeTone.neutral,
                        compact: true,
                      ),
                    if (_result != null)
                      StatusBadge(
                        label: _result!.passed ? 'APROVADO' : 'REPROVADO',
                        tone: _result!.passed
                            ? BadgeTone.success
                            : BadgeTone.danger,
                        compact: true,
                      ),
                  ],
                ),
                const SizedBox(height: AppTokens.space4),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_result != null) ...[
                          _ResultBanner(result: _result!),
                          const SizedBox(height: AppTokens.space4),
                        ],
                        ...quiz.questions.asMap().entries.map(
                          (entry) => _QuestionBlock(
                            index: entry.key,
                            question: entry.value,
                            selected: _answers[entry.value.id],
                            result: _result?.results
                                .where(
                                  (item) => item.questionId == entry.value.id,
                                )
                                .firstOrNull,
                            onChanged: (value) {
                              if (_result != null) return;
                              setState(() => _answers[entry.value.id] = value);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.space3),
                Row(
                  children: [
                    if (_result == null)
                      Text(
                        '${_answers.length}/${quiz.questions.length} respondidas',
                        style: Theme.of(context).textTheme.bodySmall,
                      )
                    else
                      Text(
                        'Nota: ${_result!.score.toStringAsFixed(0)}%',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    const Spacer(),
                    if (_result != null)
                      OutlinedButton.icon(
                        onPressed: () => setState(() {
                          _result = null;
                          _answers.clear();
                        }),
                        icon: const Icon(LucideIcons.rotateCcw, size: 15),
                        label: const Text('Tentar novamente'),
                      ),
                    const SizedBox(width: 8),
                    if (_result == null)
                      FilledButton.icon(
                        onPressed:
                            _submitting ||
                                _answers.length < quiz.questions.length
                            ? null
                            : () => _submit(quiz),
                        icon: _submitting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(LucideIcons.send, size: 15),
                        label: const Text('Enviar respostas'),
                      )
                    else
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Concluir'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit(AcademyQuiz quiz) async {
    setState(() => _submitting = true);
    try {
      final result = await ref
          .read(academyRepositoryProvider)
          .submitQuiz(quiz.id, Map<String, String>.from(_answers));
      if (!mounted) return;
      setState(() {
        _result = result;
        _submitting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      AppSnackbar.error(context, error.toString());
    }
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.result});

  final AcademyQuizAttemptResult result;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = result.passed ? palette.success : palette.danger;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTokens.space4),
      decoration: BoxDecoration(
        color: result.passed ? palette.successSoft : palette.dangerSoft,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            result.passed
                ? LucideIcons.checkCircle2
                : LucideIcons.alertTriangle,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              result.passed
                  ? 'Parabéns! Você atingiu ${result.score.toStringAsFixed(0)}% e foi aprovado.'
                  : 'Você atingiu ${result.score.toStringAsFixed(0)}%. A nota mínima é ${result.passingScore}%.',
              style: TextStyle(
                fontFamily: 'Sora',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.4,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionBlock extends StatelessWidget {
  const _QuestionBlock({
    required this.index,
    required this.question,
    required this.selected,
    required this.result,
    required this.onChanged,
  });

  final int index;
  final AcademyQuizQuestion question;
  final String? selected;
  final AcademyQuizResultItem? result;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${index + 1}.',
                style: TextStyle(
                  fontFamily: 'Sora',
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  question.prompt,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (result != null)
                Icon(
                  result!.correct
                      ? LucideIcons.checkCircle2
                      : LucideIcons.xCircle,
                  size: 18,
                  color: result!.correct ? palette.success : palette.danger,
                ),
            ],
          ),
          const SizedBox(height: 8),
          ...question.options.map(
            (option) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: selected == option.id
                    ? palette.primarySoft
                    : palette.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  onTap: result == null ? () => onChanged(option.id) : null,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                      border: Border.all(
                        color: selected == option.id
                            ? palette.primary
                            : palette.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          selected == option.id
                              ? LucideIcons.checkCircle2
                              : LucideIcons.circle,
                          size: 16,
                          color: selected == option.id
                              ? palette.primary
                              : palette.textMuted,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            option.label,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(color: palette.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (result != null && result!.explanation.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              result!.explanation,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: result!.correct ? palette.success : palette.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
