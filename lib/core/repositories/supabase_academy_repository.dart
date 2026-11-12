import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../errors/app_exception.dart';
import '../models/academy.dart';
import 'academy_repository.dart';

class SupabaseAcademyRepository implements AcademyRepository {
  SupabaseAcademyRepository(this._client);

  final SupabaseClient _client;

  String get _userId {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AppException('Sessão expirada. Entre novamente.');
    }
    return user.id;
  }

  Future<dynamic> _call(
    String action, [
    Map<String, dynamic> payload = const {},
  ]) async {
    try {
      final response = await _client.functions.invoke(
        'academy-api',
        body: {'action': action, 'payload': payload},
      );
      final map = Map<String, dynamic>.from(response.data as Map);
      if (map['error'] != null) throw AppException(map['error'].toString());
      return map['data'];
    } on FunctionException catch (error) {
      final details = error.details;
      if (details is Map && details['error'] != null) {
        throw AppException(details['error'].toString());
      }
      throw AppException(
        details?.toString() ?? 'Falha na operação da Academy.',
      );
    }
  }

  Future<dynamic> _rpc(
    String function, [
    Map<String, dynamic> params = const {},
  ]) async {
    try {
      return await _client.rpc<dynamic>(function, params: params);
    } on PostgrestException catch (error) {
      throw AppException(error.message);
    }
  }

  @override
  Future<List<AcademyCategory>> getCategories() async {
    try {
      final rows = await _client
          .from('academy_categories')
          .select('id,name,slug,description,icon,sort_order,active')
          .eq('active', true)
          .order('sort_order');
      return rows
          .map((row) => AcademyCategory.fromMap(Map<String, dynamic>.from(row)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<AcademyCatalogResult> getCatalog(AcademyCatalogQuery query) async {
    final data = await _rpc('academy_catalog', {
      'p_search': query.search.trim().isEmpty ? null : query.search.trim(),
      'p_category': (query.categorySlug ?? '').trim().isEmpty
          ? null
          : query.categorySlug,
      'p_price': query.price,
      'p_level': query.level,
      'p_featured': query.featuredOnly ? true : null,
      'p_limit': query.limit,
      'p_offset': query.offset,
    });
    var result = AcademyCatalogResult.fromMap(
      Map<String, dynamic>.from(data as Map),
    );
    if (query.favoritesOnly) {
      final favorites = result.courses
          .where((course) => course.isFavorite)
          .toList();
      result = AcademyCatalogResult(
        total: favorites.length,
        courses: favorites,
      );
    }
    return result;
  }

  @override
  Future<AcademyCourseDetail> getCourseDetail(String slug) async {
    final data = await _rpc('academy_course_detail', {'p_slug': slug});
    return AcademyCourseDetail.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<List<AcademyEnrollment>> getMyCourses() async {
    final data = await _rpc('academy_my_courses');
    if (data is! List) return const [];
    return data
        .map(
          (row) =>
              AcademyEnrollment.fromMap(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  @override
  Future<List<AcademyCertificate>> getCertificates() async {
    final data = await _rpc('academy_my_certificates');
    if (data is! List) return const [];
    return data
        .map(
          (row) =>
              AcademyCertificate.fromMap(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  @override
  Future<AcademyCertificateVerification> verifyCertificate(String code) async {
    final data = await _call('certificate.verify', {'code': code});
    return AcademyCertificateVerification.fromMap(
      Map<String, dynamic>.from(data as Map),
    );
  }

  @override
  Future<AcademyCheckoutResult> checkout(String courseId) async {
    final data = await _call('course.checkout', {'course_id': courseId});
    return AcademyCheckoutResult.fromMap(
      Map<String, dynamic>.from(data as Map),
    );
  }

  @override
  Future<bool> toggleFavorite(String courseId) async {
    final data = await _call('course.favorite', {'course_id': courseId});
    return (data as Map)['favorite'] as bool? ?? false;
  }

  @override
  Future<AcademyPlayback> getPlayback(String lessonId) async {
    final data = await _call('video.playback', {'lesson_id': lessonId});
    return AcademyPlayback.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<Map<String, dynamic>> saveProgress({
    required String lessonId,
    required int positionSeconds,
    required int watchedSeconds,
    required bool completed,
  }) async {
    final data = await _rpc('academy_record_progress', {
      'p_lesson_id': lessonId,
      'p_position_seconds': positionSeconds,
      'p_watched_seconds': watchedSeconds,
      'p_completed': completed,
    });
    return Map<String, dynamic>.from(data as Map);
  }

  @override
  Future<AcademyQuiz> getQuiz(String quizId) async {
    final data = await _rpc('academy_quiz', {'p_quiz_id': quizId});
    return AcademyQuiz.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<AcademyQuizAttemptResult> submitQuiz(
    String quizId,
    Map<String, String> answers,
  ) async {
    final data = await _call('quiz.submit', {
      'quiz_id': quizId,
      'answers': answers,
    });
    return AcademyQuizAttemptResult.fromMap(
      Map<String, dynamic>.from(data as Map),
    );
  }

  @override
  Future<AcademyCertificate> issueCertificate(String courseId) async {
    final data = await _call('certificate.issue', {'course_id': courseId});
    return AcademyCertificate.fromMap(Map<String, dynamic>.from(data as Map));
  }

  @override
  Future<String> getMaterialUrl(String materialId) async {
    final data = await _call('material.url', {'material_id': materialId});
    final url = (data as Map)['url'] as String?;
    if (url == null || url.isEmpty) {
      throw const AppException('Material indisponível.');
    }
    return url;
  }

  @override
  Future<void> saveReview({
    required String courseId,
    required int rating,
    required String comment,
  }) async {
    await _client.from('academy_reviews').upsert({
      'course_id': courseId,
      'user_id': _userId,
      'rating': rating.clamp(1, 5),
      'comment': comment.trim(),
      'status': 'published',
    }, onConflict: 'course_id,user_id');
  }

  @override
  Future<AcademyAdminDashboard> getAdminDashboard() async {
    final data = await _call('admin.dashboard');
    return AcademyAdminDashboard.fromMap(
      Map<String, dynamic>.from(data as Map),
    );
  }

  @override
  Future<List<Map<String, dynamic>>> adminList(String entity) async {
    final data = await _call('admin.list', {'entity': entity});
    if (data is! List) return const [];
    return data.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  @override
  Future<Map<String, dynamic>> adminRefs() async {
    final data = await _call('admin.refs');
    return Map<String, dynamic>.from(data as Map);
  }

  @override
  Future<void> adminSave(
    String entity,
    Map<String, dynamic> values, {
    String? id,
  }) async {
    await _call('admin.save', {
      'entity': entity,
      if (id != null) 'id': id,
      'values': values,
    });
  }

  @override
  Future<void> adminDelete(String entity, String id) async {
    await _call('admin.delete', {'entity': entity, 'id': id});
  }

  @override
  Future<void> adminPublish(String courseId, String status) async {
    await _call('admin.publish', {'course_id': courseId, 'status': status});
  }

  @override
  Future<void> adminReorder(String entity, String id, String direction) async {
    await _call('admin.reorder', {
      'entity': entity,
      'id': id,
      'direction': direction,
    });
  }

  @override
  Future<void> adminEnroll({
    required String courseId,
    String? userId,
    String? email,
  }) async {
    await _call('admin.enroll', {
      'course_id': courseId,
      if (userId != null) 'user_id': userId,
      if (email != null) 'email': email,
    });
  }

  @override
  Future<void> adminEnrollmentStatus(String enrollmentId, String status) async {
    await _call('admin.enrollment.status', {
      'enrollment_id': enrollmentId,
      'status': status,
    });
  }

  @override
  Future<void> adminReviewStatus(String reviewId, String status) async {
    await _call('admin.review.status', {
      'review_id': reviewId,
      'status': status,
    });
  }

  @override
  Future<void> adminRevokeCertificate(
    String certificateId, {
    bool revoke = true,
  }) async {
    await _call('admin.certificate.revoke', {
      'certificate_id': certificateId,
      'revoke': revoke,
    });
  }

  @override
  Future<AcademyVideoUploadTicket> adminCreateVideoUpload({
    required String lessonId,
    required String filename,
    String? title,
    int filesize = 0,
    String? fileType,
    String? provider,
  }) async {
    final data = await _call('admin.video.create_upload', {
      'lesson_id': lessonId,
      'filename': filename,
      if (title != null && title.trim().isNotEmpty) 'title': title,
      'filesize': filesize,
      if (fileType != null) 'file_type': fileType,
      if (provider != null) 'provider': provider,
    });
    return AcademyVideoUploadTicket.fromMap(
      Map<String, dynamic>.from(data as Map),
    );
  }

  @override
  Future<List<Map<String, dynamic>>> adminRefreshVideos({
    String? assetId,
  }) async {
    final data = await _call('admin.video.refresh', {
      if (assetId != null) 'asset_id': assetId,
    });
    if (data is! List) return const [];
    return data.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  @override
  Future<void> adminDeleteVideo(String assetId) async {
    await _call('admin.video.delete', {'asset_id': assetId});
  }

  @override
  Future<Map<String, dynamic>> adminCourseContent(String courseId) async {
    final data = await _call('admin.course_content', {'course_id': courseId});
    return Map<String, dynamic>.from(data as Map);
  }

  @override
  Future<void> uploadVideoBytes(
    AcademyVideoUploadTicket ticket,
    Uint8List bytes, {
    void Function(double progress)? onProgress,
  }) async {
    final uploadUrl = ticket.uploadUrl;
    if (uploadUrl == null || uploadUrl.isEmpty) {
      throw const AppException('O provedor não retornou uma URL de upload.');
    }
    final uri = Uri.parse(uploadUrl);
    final headers = Map<String, String>.from(ticket.uploadHeaders);
    http.Response response;

    if (ticket.uploadProtocol == 'tus') {
      headers
        ..['Tus-Resumable'] = '1.0.0'
        ..['Upload-Offset'] = '0'
        ..['Upload-Length'] = '${bytes.length}'
        ..['Content-Type'] = 'application/offset+octet-stream';
      response = await http.patch(uri, headers: headers, body: bytes);
    } else {
      response = await http.post(uri, headers: headers, body: bytes);
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final body = utf8.decode(response.bodyBytes, allowMalformed: true);
      throw AppException(
        'Falha no upload do vídeo (HTTP ${response.statusCode}). ${body.trim()}',
      );
    }
    onProgress?.call(1);
  }
}
