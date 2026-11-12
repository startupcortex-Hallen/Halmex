import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../core/utils/image_url.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/page_header.dart';
import '../../../shared/widgets/page_scaffold.dart';
import '../../../shared/widgets/section_label.dart';
import '../../../shared/widgets/status_badge.dart';
import 'academy_actions.dart';
import 'academy_quiz_dialog.dart';

class CoursePlayerPage extends ConsumerStatefulWidget {
  const CoursePlayerPage({super.key, required this.slug, this.lessonId});

  final String slug;
  final String? lessonId;

  @override
  ConsumerState<CoursePlayerPage> createState() => _CoursePlayerPageState();
}

class _CoursePlayerPageState extends ConsumerState<CoursePlayerPage> {
  String? _selectedId;
  bool _saving = false;
  final Set<String> _completionNotified = {};

  @override
  void initState() {
    super.initState();
    _selectedId = widget.lessonId;
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(academyCourseDetailProvider(widget.slug));
    return detailAsync.when(
      loading: () =>
          const PageScaffold(child: Center(child: CircularProgressIndicator())),
      error: (error, _) => PageScaffold(
        child: EmptyState(
          icon: LucideIcons.alertTriangle,
          title: 'Curso indisponível',
          message: error.toString(),
          actionLabel: 'Voltar',
          onAction: () => context.go('/cursos/catalogo'),
        ),
      ),
      data: (detail) {
        if (detail.lessons.isEmpty) {
          return PageScaffold(
            child: EmptyState(
              icon: LucideIcons.listVideo,
              title: 'Sem aulas publicadas',
              message: 'Este curso ainda não possui aulas disponíveis.',
              actionLabel: 'Voltar ao curso',
              onAction: () => context.go('/cursos/curso/${detail.course.slug}'),
            ),
          );
        }
        final selectedId =
            _selectedId ??
            detail.enrollment?.nextLessonId ??
            detail.enrollment?.lastLessonId ??
            detail.lessons.first.id;
        _selectedId = selectedId;
        final lesson = detail.lessonById(selectedId) ?? detail.lessons.first;
        final flat = detail.lessons;
        final index = flat.indexWhere((item) => item.id == lesson.id);
        final previous = index > 0 ? flat[index - 1] : null;
        final next = index >= 0 && index < flat.length - 1
            ? flat[index + 1]
            : null;
        final progress = detail.enrollment?.progress ?? 0;

        return PageScaffold(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PageHeader(
                title: detail.course.title,
                subtitle:
                    '${lesson.title} · ${academyFormatDuration(lesson.durationSeconds)}',
                breadcrumb: TextButton.icon(
                  onPressed: () =>
                      context.go('/cursos/curso/${detail.course.slug}'),
                  icon: const Icon(LucideIcons.arrowLeft, size: 16),
                  label: const Text('Detalhes do curso'),
                ),
                actions: [
                  OutlinedButton.icon(
                    onPressed: () => context.go('/cursos/meus'),
                    icon: const Icon(LucideIcons.graduationCap, size: 16),
                    label: const Text('Meus cursos'),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space3),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: context.palette.border,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          context.palette.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '${(progress * 100).round()}%',
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: context.palette.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space4),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 1020;
                  final main = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (lesson.isLocked)
                        _LockedPanel(detail: detail)
                      else
                        _PlayerSurface(
                          key: ValueKey(lesson.id),
                          lesson: lesson,
                          initialPosition:
                              lesson.progress?.positionSeconds ?? 0,
                          hasPrevious: previous != null && !previous.isLocked,
                          hasNext: next != null && !next.isLocked,
                          onPrevious: previous == null
                              ? null
                              : () => _select(previous),
                          onNext: next == null ? null : () => _select(next),
                          onProgress: (position, watched, completed) =>
                              _saveProgress(
                                lesson: lesson,
                                position: position,
                                watched: watched,
                                completed: completed,
                              ),
                          onCompleted: () => _saveProgress(
                            lesson: lesson,
                            position: lesson.durationSeconds,
                            watched: lesson.durationSeconds,
                            completed: true,
                          ),
                        ),
                      const SizedBox(height: AppTokens.space4),
                      _LessonNav(
                        previous: previous,
                        next: next,
                        onSelect: _select,
                      ),
                      const SizedBox(height: AppTokens.space4),
                      _LessonInfo(lesson: lesson),
                      if (lesson.materials.isNotEmpty) ...[
                        const SizedBox(height: AppTokens.space4),
                        _MaterialsCard(lesson: lesson, onOpen: _openMaterial),
                      ],
                      if (lesson.quizId != null) ...[
                        const SizedBox(height: AppTokens.space4),
                        _QuizCard(
                          quizId: lesson.quizId!,
                          onOpen: () =>
                              showAcademyQuiz(context, ref, lesson.quizId!),
                        ),
                      ],
                      if (!wide) ...[
                        const SizedBox(height: AppTokens.space4),
                        _LessonSidebar(
                          detail: detail,
                          selectedId: lesson.id,
                          onSelect: _select,
                        ),
                      ],
                    ],
                  );
                  if (!wide) return main;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: main),
                      const SizedBox(width: AppTokens.space5),
                      SizedBox(
                        width: 340,
                        child: _LessonSidebar(
                          detail: detail,
                          selectedId: lesson.id,
                          onSelect: _select,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _select(AcademyLesson lesson) {
    if (lesson.isLocked) {
      AppSnackbar.info(context, 'Matricule-se para acessar esta aula.');
      return;
    }
    setState(() => _selectedId = lesson.id);
  }

  Future<void> _saveProgress({
    required AcademyLesson lesson,
    required int position,
    required int watched,
    required bool completed,
  }) async {
    if (_saving && !completed) return;
    _saving = true;
    try {
      await ref
          .read(academyRepositoryProvider)
          .saveProgress(
            lessonId: lesson.id,
            positionSeconds: position,
            watchedSeconds: watched,
            completed: completed,
          );
      if (completed && !_completionNotified.contains(lesson.id)) {
        _completionNotified.add(lesson.id);
        if (!mounted) return;
        AppSnackbar.success(
          context,
          'Aula concluída! Seu progresso foi atualizado.',
        );
        academyRefreshStudentData(ref, slug: widget.slug);
      }
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    } finally {
      _saving = false;
    }
  }

  Future<void> _openMaterial(AcademyMaterial material) async {
    try {
      final url = material.requiresSignedUrl || material.url == null
          ? await ref
                .read(academyRepositoryProvider)
                .getMaterialUrl(material.id)
          : material.url!;
      final uri = Uri.tryParse(url);
      if (uri == null) throw StateError('Link inválido');
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        AppSnackbar.error(context, 'Não foi possível abrir o material.');
      }
    } catch (error) {
      if (mounted) AppSnackbar.error(context, error.toString());
    }
  }
}

class _PlayerSurface extends ConsumerStatefulWidget {
  const _PlayerSurface({
    super.key,
    required this.lesson,
    required this.initialPosition,
    required this.onProgress,
    required this.onCompleted,
    this.onNext,
    this.onPrevious,
    this.hasNext = false,
    this.hasPrevious = false,
  });

  final AcademyLesson lesson;
  final int initialPosition;
  final void Function(int position, int watched, bool completed) onProgress;
  final VoidCallback onCompleted;
  final VoidCallback? onNext;
  final VoidCallback? onPrevious;
  final bool hasNext;
  final bool hasPrevious;

  @override
  ConsumerState<_PlayerSurface> createState() => _PlayerSurfaceState();
}

class _PlayerSurfaceState extends ConsumerState<_PlayerSurface> {
  VideoPlayerController? _controller;
  Timer? _saveTimer;
  Timer? _hideTimer;
  String? _loadedUrl;
  bool _initializing = false;
  bool _showControls = true;
  bool _completedSent = false;
  bool _muted = false;
  double _speed = 1;
  int _watched = 0;

  @override
  void initState() {
    super.initState();
    _watched = widget.initialPosition;
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _hideTimer?.cancel();
    final controller = _controller;
    if (controller != null &&
        controller.value.isInitialized &&
        !_completedSent) {
      final position = controller.value.position.inSeconds;
      if (position > 0) {
        widget.onProgress(position, position, false);
      }
    }
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playback = ref.watch(academyPlaybackProvider(widget.lesson.id));
    playback.whenData(_scheduleInit);
    final controller = _controller;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      child: Container(
        color: Colors.black,
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: playback.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
            error: (error, _) => _PlayerError(
              message: error.toString(),
              onRetry: () =>
                  ref.invalidate(academyPlaybackProvider(widget.lesson.id)),
            ),
            data: (data) {
              if (controller == null || !controller.value.isInitialized) {
                if (data.embedUrl != null &&
                    (data.hlsUrl == null && data.mp4Url == null)) {
                  return _EmbedFallback(url: data.embedUrl!);
                }
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    if (data.thumbnailUrl?.trim().isNotEmpty ?? false)
                      Image.network(
                        resolveImageUrl(data.thumbnailUrl),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  ],
                );
              }
              return ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(
                        child: AspectRatio(
                          aspectRatio: value.aspectRatio <= 0
                              ? 16 / 9
                              : value.aspectRatio,
                          child: VideoPlayer(controller),
                        ),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _toggleControls,
                        child: AnimatedOpacity(
                          opacity: _showControls ? 1 : 0,
                          duration: AppTokens.durationFast,
                          child: IgnorePointer(
                            ignoring: !_showControls,
                            child: DecoratedBox(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xB3000000),
                                    Colors.transparent,
                                    Colors.transparent,
                                    Color(0xCC000000),
                                  ],
                                  stops: [0, 0.25, 0.58, 1],
                                ),
                              ),
                              child: Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      12,
                                      10,
                                      8,
                                      0,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            widget.lesson.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontFamily: 'Sora',
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Tela cheia',
                                          onPressed: _openFullscreen,
                                          icon: const Icon(
                                            LucideIcons.maximize,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: Center(
                                      child: _BigPlayButton(
                                        playing: value.isPlaying,
                                        onTap: _togglePlay,
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      12,
                                      0,
                                      12,
                                      10,
                                    ),
                                    child: Column(
                                      children: [
                                        SliderTheme(
                                          data: SliderTheme.of(context)
                                              .copyWith(
                                                trackHeight: 3,
                                                thumbShape:
                                                    const RoundSliderThumbShape(
                                                      enabledThumbRadius: 6,
                                                    ),
                                              ),
                                          child: Slider(
                                            value:
                                                value.duration.inMilliseconds <=
                                                    0
                                                ? 0
                                                : value.position.inMilliseconds
                                                      .clamp(
                                                        0,
                                                        value
                                                            .duration
                                                            .inMilliseconds,
                                                      )
                                                      .toDouble(),
                                            max:
                                                value.duration.inMilliseconds <=
                                                    0
                                                ? 1
                                                : value.duration.inMilliseconds
                                                      .toDouble(),
                                            onChanged: (position) {
                                              controller.seekTo(
                                                Duration(
                                                  milliseconds: position
                                                      .round(),
                                                ),
                                              );
                                            },
                                            onChangeEnd: (_) =>
                                                _reportProgress(),
                                          ),
                                        ),
                                        Row(
                                          children: [
                                            Text(
                                              '${_format(value.position)} / ${_format(value.duration)}',
                                              style: const TextStyle(
                                                fontFamily: 'Sora',
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.white,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            if (value.isBuffering)
                                              const SizedBox(
                                                width: 12,
                                                height: 12,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 1.6,
                                                      color: Colors.white,
                                                    ),
                                              ),
                                            const Spacer(),
                                            IconButton(
                                              tooltip: 'Aula anterior',
                                              onPressed: widget.hasPrevious
                                                  ? widget.onPrevious
                                                  : null,
                                              icon: Icon(
                                                LucideIcons.skipBack,
                                                size: 17,
                                                color: widget.hasPrevious
                                                    ? Colors.white
                                                    : Colors.white24,
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Próxima aula',
                                              onPressed: widget.hasNext
                                                  ? widget.onNext
                                                  : null,
                                              icon: Icon(
                                                LucideIcons.skipForward,
                                                size: 17,
                                                color: widget.hasNext
                                                    ? Colors.white
                                                    : Colors.white24,
                                              ),
                                            ),
                                            _SpeedButton(
                                              speed: _speed,
                                              onChanged: _setSpeed,
                                            ),
                                            IconButton(
                                              tooltip: _muted
                                                  ? 'Ativar som'
                                                  : 'Silenciar',
                                              onPressed: () {
                                                setState(
                                                  () => _muted = !_muted,
                                                );
                                                controller.setVolume(
                                                  _muted ? 0 : 1,
                                                );
                                              },
                                              icon: Icon(
                                                _muted
                                                    ? LucideIcons.volumeX
                                                    : LucideIcons.volume2,
                                                size: 17,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (value.isBuffering)
                        const Center(
                          child: SizedBox(
                            width: 42,
                            height: 42,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          ),
                        ),
                      if (value.hasError)
                        _PlayerError(
                          message:
                              value.errorDescription ??
                              'Erro ao reproduzir o vídeo.',
                          onRetry: () => ref.invalidate(
                            academyPlaybackProvider(widget.lesson.id),
                          ),
                        ),
                      if (value.isCompleted && widget.hasNext)
                        Positioned(
                          right: 14,
                          bottom: 70,
                          child: FilledButton.icon(
                            onPressed: widget.onNext,
                            icon: const Icon(LucideIcons.skipForward, size: 16),
                            label: const Text('Próxima aula'),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  void _scheduleInit(AcademyPlayback playback) {
    final url = kIsWeb
        ? (playback.mp4Url ?? playback.hlsUrl)
        : (playback.hlsUrl ?? playback.mp4Url);
    if (url == null || url.isEmpty) return;
    if (_loadedUrl == url || _initializing) return;
    _initializing = true;
    _loadedUrl = url;
    Future<void>.microtask(() => _initController(url));
  }

  Future<void> _initController(String url) async {
    final previous = _controller;
    await previous?.dispose();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(url),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    try {
      await controller.initialize();
      await controller.setPlaybackSpeed(_speed);
      final resume = widget.initialPosition;
      if (resume > 0 && resume < controller.value.duration.inSeconds) {
        await controller.seekTo(Duration(seconds: resume));
      }
      controller.addListener(_onControllerUpdate);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _initializing = false;
      });
      _startSaveTimer();
      _scheduleHide();
    } catch (error) {
      await controller.dispose();
      if (mounted) {
        setState(() {
          _initializing = false;
          _loadedUrl = null;
        });
        AppSnackbar.error(context, 'Não foi possível carregar o vídeo: $error');
      }
    }
  }

  void _onControllerUpdate() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final value = controller.value;
    final position = value.position.inSeconds;
    if (position > _watched) _watched = position;
    if (value.isCompleted && !_completedSent) {
      _completedSent = true;
      _reportProgress(completed: true);
      widget.onCompleted();
    }
  }

  void _startSaveTimer() {
    _saveTimer?.cancel();
    _saveTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_controller?.value.isPlaying ?? false) _reportProgress();
    });
  }

  void _reportProgress({bool completed = false}) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final position = controller.value.position.inSeconds;
    final watched = position > _watched ? position : _watched;
    widget.onProgress(position, watched, completed);
  }

  Future<void> _togglePlay() async {
    final controller = _controller;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      await controller.pause();
      _reportProgress();
      setState(() => _showControls = true);
      _hideTimer?.cancel();
    } else {
      if (controller.value.isCompleted) {
        await controller.seekTo(Duration.zero);
      }
      await controller.play();
      _scheduleHide();
    }
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _scheduleHide();
    } else {
      _hideTimer?.cancel();
    }
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    if (!(_controller?.value.isPlaying ?? false)) return;
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showControls = false);
    });
  }

  Future<void> _setSpeed(double speed) async {
    setState(() => _speed = speed);
    await _controller?.setPlaybackSpeed(speed);
    _scheduleHide();
  }

  Future<void> _openFullscreen() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final position = controller.value.position;
    final wasPlaying = controller.value.isPlaying;
    await controller.pause();
    _reportProgress();
    if (!mounted) return;
    final result = await Navigator.of(context).push<Duration>(
      MaterialPageRoute<Duration>(
        fullscreenDialog: true,
        builder: (context) => _FullscreenPlayer(
          url: _loadedUrl!,
          title: widget.lesson.title,
          initialPosition: position,
          speed: _speed,
        ),
      ),
    );
    if (!mounted) return;
    if (result != null) await controller.seekTo(result);
    if (wasPlaying) await controller.play();
  }

  String _format(Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }
}

class _BigPlayButton extends StatelessWidget {
  const _BigPlayButton({required this.playing, required this.onTap});

  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Icon(
            playing ? LucideIcons.pause : LucideIcons.play,
            color: Colors.white,
            size: 30,
          ),
        ),
      ),
    );
  }
}

class _SpeedButton extends StatelessWidget {
  const _SpeedButton({required this.speed, required this.onChanged});

  final double speed;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<double>(
      tooltip: 'Velocidade',
      initialValue: speed,
      onSelected: onChanged,
      itemBuilder: (context) => const [
        PopupMenuItem(value: 0.75, child: Text('0,75x')),
        PopupMenuItem(value: 1, child: Text('1x')),
        PopupMenuItem(value: 1.25, child: Text('1,25x')),
        PopupMenuItem(value: 1.5, child: Text('1,5x')),
        PopupMenuItem(value: 2, child: Text('2x')),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white38),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          '${speed.toStringAsFixed(speed == speed.roundToDouble() ? 0 : 2).replaceAll('.', ',')}x',
          style: const TextStyle(
            fontFamily: 'Sora',
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _PlayerError extends StatelessWidget {
  const _PlayerError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.all(AppTokens.space5),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.alertTriangle,
              color: Colors.white70,
              size: 32,
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Sora',
                fontSize: 12,
                color: Colors.white70,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmbedFallback extends StatelessWidget {
  const _EmbedFallback({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.all(AppTokens.space5),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              LucideIcons.externalLink,
              color: Colors.white70,
              size: 30,
            ),
            const SizedBox(height: 10),
            const Text(
              'Este provedor disponibilizou apenas o player incorporado.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Sora',
                fontSize: 12,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () async {
                final uri = Uri.tryParse(url);
                if (uri != null) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
              child: const Text('Abrir player'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FullscreenPlayer extends StatefulWidget {
  const _FullscreenPlayer({
    required this.url,
    required this.title,
    required this.initialPosition,
    required this.speed,
  });

  final String url;
  final String title;
  final Duration initialPosition;
  final double speed;

  @override
  State<_FullscreenPlayer> createState() => _FullscreenPlayerState();
}

class _FullscreenPlayerState extends State<_FullscreenPlayer> {
  VideoPlayerController? _controller;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _init();
  }

  Future<void> _init() async {
    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    await controller.initialize();
    await controller.seekTo(widget.initialPosition);
    await controller.setPlaybackSpeed(widget.speed);
    controller.addListener(() {
      if (mounted) setState(() {});
    });
    await controller.play();
    if (mounted) setState(() => _controller = controller);
  }

  @override
  void dispose() {
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return WillPopScope(
      onWillPop: () async {
        Navigator.of(
          context,
        ).pop(controller?.value.position ?? widget.initialPosition);
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: controller == null || !controller.value.isInitialized
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: AspectRatio(
                        aspectRatio: controller.value.aspectRatio <= 0
                            ? 16 / 9
                            : controller.value.aspectRatio,
                        child: VideoPlayer(controller),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () =>
                          setState(() => _showControls = !_showControls),
                      child: AnimatedOpacity(
                        opacity: _showControls ? 1 : 0,
                        duration: const Duration(milliseconds: 180),
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black54,
                                Colors.transparent,
                                Colors.black87,
                              ],
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Sair da tela cheia',
                                    onPressed: () => Navigator.of(
                                      context,
                                    ).pop(controller.value.position),
                                    icon: const Icon(
                                      LucideIcons.minimize,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      widget.title,
                                      style: const TextStyle(
                                        fontFamily: 'Sora',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              IconButton(
                                onPressed: () {
                                  if (controller.value.isPlaying) {
                                    controller.pause();
                                  } else {
                                    controller.play();
                                  }
                                },
                                icon: Icon(
                                  controller.value.isPlaying
                                      ? LucideIcons.pause
                                      : LucideIcons.play,
                                  color: Colors.white,
                                  size: 34,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  0,
                                  18,
                                  14,
                                ),
                                child: Slider(
                                  value:
                                      controller
                                              .value
                                              .duration
                                              .inMilliseconds <=
                                          0
                                      ? 0
                                      : controller.value.position.inMilliseconds
                                            .clamp(
                                              0,
                                              controller
                                                  .value
                                                  .duration
                                                  .inMilliseconds,
                                            )
                                            .toDouble(),
                                  max:
                                      controller
                                              .value
                                              .duration
                                              .inMilliseconds <=
                                          0
                                      ? 1
                                      : controller.value.duration.inMilliseconds
                                            .toDouble(),
                                  onChanged: (value) => controller.seekTo(
                                    Duration(milliseconds: value.round()),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _LockedPanel extends StatelessWidget {
  const _LockedPanel({required this.detail});

  final AcademyCourseDetail detail;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: EmptyState(
        icon: LucideIcons.lock,
        title: 'Aula bloqueada',
        message: detail.course.isFree
            ? 'Matricule-se gratuitamente para acessar esta aula.'
            : 'Este curso é pago. Finalize o checkout simulado para liberar o conteúdo.',
        actionLabel: detail.course.isFree
            ? 'Matricular grátis'
            : 'Ir para o checkout',
        onAction: () async {
          if (detail.course.isFree) {
            // A matrícula gratuita é realizada pela tela de detalhes.
            context.go('/cursos/curso/${detail.course.slug}');
          } else {
            context.go('/cursos/curso/${detail.course.slug}/checkout');
          }
        },
      ),
    );
  }
}

class _LessonNav extends StatelessWidget {
  const _LessonNav({
    required this.previous,
    required this.next,
    required this.onSelect,
  });

  final AcademyLesson? previous;
  final AcademyLesson? next;
  final ValueChanged<AcademyLesson> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: previous == null || previous!.isLocked
                ? null
                : () => onSelect(previous!),
            icon: const Icon(LucideIcons.chevronLeft, size: 16),
            label: Text(
              previous == null ? 'Primeira aula' : previous!.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: next == null || next!.isLocked
                ? null
                : () => onSelect(next!),
            icon: const Icon(LucideIcons.chevronRight, size: 16),
            label: Text(
              next == null ? 'Última aula' : next!.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            iconAlignment: IconAlignment.end,
          ),
        ),
      ],
    );
  }
}

class _LessonInfo extends StatelessWidget {
  const _LessonInfo({required this.lesson});

  final AcademyLesson lesson;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  lesson.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (lesson.completed)
                const StatusBadge(
                  label: 'CONCLUÍDA',
                  tone: BadgeTone.success,
                  compact: true,
                  icon: LucideIcons.checkCircle2,
                ),
            ],
          ),
          if (lesson.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              lesson.description,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(height: 1.6),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(LucideIcons.clock, size: 14, color: palette.primary),
              const SizedBox(width: 5),
              Text(
                lesson.durationLabel,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MaterialsCard extends StatelessWidget {
  const _MaterialsCard({required this.lesson, required this.onOpen});

  final AcademyLesson lesson;
  final ValueChanged<AcademyMaterial> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel(
            label: 'Materiais complementares',
            icon: LucideIcons.fileText,
          ),
          const SizedBox(height: AppTokens.space3),
          ...lesson.materials.map(
            (material) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: palette.surfaceSubtle,
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  onTap: () => onOpen(material),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.download,
                          size: 16,
                          color: palette.primary,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                material.title,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              if (material.description.isNotEmpty)
                                Text(
                                  material.description,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        const Icon(LucideIcons.chevronRight, size: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({required this.quizId, required this.onOpen});

  final String quizId;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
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
                  'Questionário da aula',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  'Responda para testar o que aprendeu.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          FilledButton(onPressed: onOpen, child: const Text('Responder')),
        ],
      ),
    );
  }
}

class _LessonSidebar extends StatelessWidget {
  const _LessonSidebar({
    required this.detail,
    required this.selectedId,
    required this.onSelect,
  });

  final AcademyCourseDetail detail;
  final String selectedId;
  final ValueChanged<AcademyLesson> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionLabel(
            label: 'Conteúdo do curso',
            icon: LucideIcons.listVideo,
            trailing: Text(
              '${detail.completedLessons}/${detail.lessons.length}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: AppTokens.space3),
          ...detail.modules.map((module) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppTokens.space3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    module.title,
                    style: TextStyle(
                      fontFamily: 'Sora',
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: palette.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...module.lessons.map((lesson) {
                    final selected = lesson.id == selectedId;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Material(
                        color: selected
                            ? palette.primarySoft
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(
                            AppTokens.radiusSm,
                          ),
                          onTap: () => onSelect(lesson),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 9,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  lesson.completed
                                      ? LucideIcons.checkCircle2
                                      : lesson.isLocked
                                      ? LucideIcons.lock
                                      : selected
                                      ? LucideIcons.playCircle
                                      : LucideIcons.circle,
                                  size: 15,
                                  color: lesson.completed
                                      ? palette.success
                                      : lesson.isLocked
                                      ? palette.textMuted
                                      : selected
                                      ? palette.primary
                                      : palette.textMuted,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    lesson.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Sora',
                                      fontSize: 11,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      height: 1.3,
                                      color: lesson.isLocked
                                          ? palette.textMuted
                                          : palette.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  lesson.durationLabel,
                                  style: TextStyle(
                                    fontFamily: 'Sora',
                                    fontSize: 9,
                                    color: palette.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
