import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../models/academy.dart';
import '../repositories/academy_repository.dart';
import '../repositories/demo_academy_repository.dart';
import '../repositories/supabase_academy_repository.dart';
import 'app_providers.dart';

final academyRepositoryProvider = Provider<AcademyRepository>((ref) {
  if (AppConfig.isDemo) return DemoAcademyRepository();
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return DemoAcademyRepository();
  return SupabaseAcademyRepository(client);
});

class AcademyCatalogFilterController
    extends StateNotifier<AcademyCatalogQuery> {
  AcademyCatalogFilterController() : super(const AcademyCatalogQuery());

  void setSearch(String value) => state = state.copyWith(search: value);

  void setCategory(String? slug) {
    state = slug == null || slug.isEmpty
        ? state.copyWith(clearCategory: true)
        : state.copyWith(categorySlug: slug);
  }

  void setPrice(String value) => state = state.copyWith(price: value);
  void setLevel(String value) => state = state.copyWith(level: value);
  void toggleFavorites() =>
      state = state.copyWith(favoritesOnly: !state.favoritesOnly);
  void setFavoritesOnly(bool value) =>
      state = state.copyWith(favoritesOnly: value);
  void setFeaturedOnly(bool value) =>
      state = state.copyWith(featuredOnly: value);

  void reset() => state = const AcademyCatalogQuery();
}

final academyCatalogFilterProvider =
    StateNotifierProvider<AcademyCatalogFilterController, AcademyCatalogQuery>((
      ref,
    ) {
      return AcademyCatalogFilterController();
    });

final academyCategoriesProvider = FutureProvider<List<AcademyCategory>>((ref) {
  return ref.watch(academyRepositoryProvider).getCategories();
});

final academyCatalogProvider = FutureProvider<AcademyCatalogResult>((ref) {
  final query = ref.watch(academyCatalogFilterProvider);
  return ref.watch(academyRepositoryProvider).getCatalog(query);
});

final academyCourseDetailProvider =
    FutureProvider.family<AcademyCourseDetail, String>((ref, slug) {
      return ref.watch(academyRepositoryProvider).getCourseDetail(slug);
    });

final academyMyCoursesProvider = FutureProvider<List<AcademyEnrollment>>((ref) {
  return ref.watch(academyRepositoryProvider).getMyCourses();
});

final academyCertificatesProvider = FutureProvider<List<AcademyCertificate>>((
  ref,
) {
  return ref.watch(academyRepositoryProvider).getCertificates();
});

final academyCertificateVerifyProvider =
    FutureProvider.family<AcademyCertificateVerification, String>((ref, code) {
      return ref.watch(academyRepositoryProvider).verifyCertificate(code);
    });

final academyFeaturedCoursesProvider = FutureProvider<List<AcademyCourse>>((
  ref,
) async {
  final result = await ref
      .watch(academyRepositoryProvider)
      .getCatalog(const AcademyCatalogQuery(featuredOnly: true, limit: 8));
  return result.courses;
});

final academyFreeCoursesProvider = FutureProvider<List<AcademyCourse>>((
  ref,
) async {
  final result = await ref
      .watch(academyRepositoryProvider)
      .getCatalog(const AcademyCatalogQuery(price: 'free', limit: 8));
  return result.courses;
});

final academyPaidCoursesProvider = FutureProvider<List<AcademyCourse>>((
  ref,
) async {
  final result = await ref
      .watch(academyRepositoryProvider)
      .getCatalog(const AcademyCatalogQuery(price: 'paid', limit: 8));
  return result.courses;
});

final academyPlaybackProvider = FutureProvider.family<AcademyPlayback, String>((
  ref,
  lessonId,
) {
  return ref.watch(academyRepositoryProvider).getPlayback(lessonId);
});

final academyQuizProvider = FutureProvider.family<AcademyQuiz, String>((
  ref,
  quizId,
) {
  return ref.watch(academyRepositoryProvider).getQuiz(quizId);
});

final academyAdminDashboardProvider = FutureProvider<AcademyAdminDashboard>((
  ref,
) {
  return ref.watch(academyRepositoryProvider).getAdminDashboard();
});

final academyAdminListProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, entity) {
      return ref.watch(academyRepositoryProvider).adminList(entity);
    });

final academyAdminRefsProvider = FutureProvider<Map<String, dynamic>>((ref) {
  return ref.watch(academyRepositoryProvider).adminRefs();
});

final academyAdminCourseContentProvider =
    FutureProvider.family<Map<String, dynamic>, String>((ref, courseId) {
      return ref.watch(academyRepositoryProvider).adminCourseContent(courseId);
    });
