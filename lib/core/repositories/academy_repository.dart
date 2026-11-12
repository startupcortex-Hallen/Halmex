import 'dart:typed_data';

import '../models/academy.dart';

class AcademyCatalogQuery {
  const AcademyCatalogQuery({
    this.search = '',
    this.categorySlug,
    this.price = 'all',
    this.level = 'all',
    this.favoritesOnly = false,
    this.featuredOnly = false,
    this.limit = 60,
    this.offset = 0,
  });

  final String search;
  final String? categorySlug;
  final String price;
  final String level;
  final bool favoritesOnly;
  final bool featuredOnly;
  final int limit;
  final int offset;

  AcademyCatalogQuery copyWith({
    String? search,
    String? categorySlug,
    bool clearCategory = false,
    String? price,
    String? level,
    bool? favoritesOnly,
    bool? featuredOnly,
    int? limit,
    int? offset,
  }) {
    return AcademyCatalogQuery(
      search: search ?? this.search,
      categorySlug: clearCategory ? null : (categorySlug ?? this.categorySlug),
      price: price ?? this.price,
      level: level ?? this.level,
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
      featuredOnly: featuredOnly ?? this.featuredOnly,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
    );
  }
}

abstract class AcademyRepository {
  Future<List<AcademyCategory>> getCategories();
  Future<AcademyCatalogResult> getCatalog(AcademyCatalogQuery query);
  Future<AcademyCourseDetail> getCourseDetail(String slug);
  Future<List<AcademyEnrollment>> getMyCourses();
  Future<List<AcademyCertificate>> getCertificates();
  Future<AcademyCertificateVerification> verifyCertificate(String code);
  Future<AcademyCheckoutResult> checkout(String courseId);
  Future<bool> toggleFavorite(String courseId);
  Future<AcademyPlayback> getPlayback(String lessonId);
  Future<Map<String, dynamic>> saveProgress({
    required String lessonId,
    required int positionSeconds,
    required int watchedSeconds,
    required bool completed,
  });
  Future<AcademyQuiz> getQuiz(String quizId);
  Future<AcademyQuizAttemptResult> submitQuiz(
    String quizId,
    Map<String, String> answers,
  );
  Future<AcademyCertificate> issueCertificate(String courseId);
  Future<String> getMaterialUrl(String materialId);
  Future<void> saveReview({
    required String courseId,
    required int rating,
    required String comment,
  });

  Future<AcademyAdminDashboard> getAdminDashboard();
  Future<List<Map<String, dynamic>>> adminList(String entity);
  Future<Map<String, dynamic>> adminRefs();
  Future<void> adminSave(
    String entity,
    Map<String, dynamic> values, {
    String? id,
  });
  Future<void> adminDelete(String entity, String id);
  Future<void> adminPublish(String courseId, String status);
  Future<void> adminReorder(String entity, String id, String direction);
  Future<void> adminEnroll({
    required String courseId,
    String? userId,
    String? email,
  });
  Future<void> adminEnrollmentStatus(String enrollmentId, String status);
  Future<void> adminReviewStatus(String reviewId, String status);
  Future<void> adminRevokeCertificate(
    String certificateId, {
    bool revoke = true,
  });
  Future<AcademyVideoUploadTicket> adminCreateVideoUpload({
    required String lessonId,
    required String filename,
    String? title,
    int filesize = 0,
    String? fileType,
    String? provider,
  });
  Future<List<Map<String, dynamic>>> adminRefreshVideos({String? assetId});
  Future<void> adminDeleteVideo(String assetId);
  Future<Map<String, dynamic>> adminCourseContent(String courseId);
  Future<void> uploadVideoBytes(
    AcademyVideoUploadTicket ticket,
    Uint8List bytes, {
    void Function(double progress)? onProgress,
  });
}
