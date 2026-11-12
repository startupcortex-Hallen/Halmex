import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/academy.dart';
import '../../../core/providers/academy_providers.dart';
import '../../../core/utils/app_snackbar.dart';

Future<void> academyToggleFavorite(
  BuildContext context,
  WidgetRef ref,
  AcademyCourse course,
) async {
  try {
    final favorite = await ref
        .read(academyRepositoryProvider)
        .toggleFavorite(course.id);
    ref.invalidate(academyCatalogProvider);
    ref.invalidate(academyFeaturedCoursesProvider);
    ref.invalidate(academyFreeCoursesProvider);
    ref.invalidate(academyPaidCoursesProvider);
    ref.invalidate(academyCourseDetailProvider(course.slug));
    if (context.mounted) {
      AppSnackbar.success(
        context,
        favorite
            ? 'Curso adicionado aos favoritos.'
            : 'Curso removido dos favoritos.',
      );
    }
  } catch (error) {
    if (context.mounted) AppSnackbar.error(context, error.toString());
  }
}

void academyRefreshStudentData(WidgetRef ref, {String? slug}) {
  ref.invalidate(academyMyCoursesProvider);
  ref.invalidate(academyCertificatesProvider);
  ref.invalidate(academyCatalogProvider);
  ref.invalidate(academyFeaturedCoursesProvider);
  ref.invalidate(academyFreeCoursesProvider);
  ref.invalidate(academyPaidCoursesProvider);
  if (slug != null) ref.invalidate(academyCourseDetailProvider(slug));
}
