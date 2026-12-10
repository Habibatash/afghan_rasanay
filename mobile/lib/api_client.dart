import 'dart:convert';
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://afghanrasanay.kesug.com/api.php',
);

class RasanayApi {
  RasanayApi._(this._dio, this._cookies);

  final Dio _dio;
  final PersistCookieJar _cookies;
  String? _csrf;

  static Future<RasanayApi> create() async {
    final dir = await getApplicationSupportDirectory();
    final cookiePath = '${dir.path}/rasanay-session-cookies';
    await Directory(cookiePath).create(recursive: true);
    final jar = PersistCookieJar(
      storage: FileStorage(cookiePath),
      ignoreExpires: false,
    );
    final dio = Dio(BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 45),
      headers: const {
        'Accept': 'application/json',
        'X-Requested-With': 'fetch',
      },
      responseType: ResponseType.plain,
    ));
    dio.interceptors.add(CookieManager(jar));
    return RasanayApi._(dio, jar);
  }

  Uri _url(String route, [Map<String, dynamic>? query]) {
    final params = <String, String>{'r': route};
    query?.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) {
        params[key] = value.toString();
      }
    });
    return Uri.parse(apiBaseUrl).replace(queryParameters: params);
  }

  Future<dynamic> get(String route, [Map<String, dynamic>? query]) async {
    try {
      final response = await _dio.getUri<dynamic>(_url(route, query));
      return decodeResponse(response.data);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<dynamic> send(String route, [Map<String, dynamic>? body]) async {
    // A PHP session may rotate or a mobile app may resume with an old CSRF
    // value. Retry once only for the server's explicit CSRF error; do not retry
    // ordinary 401/403 permission failures.
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await csrfToken();
      try {
        final response = await _dio.postUri<dynamic>(
          _url(route),
          data: body ?? <String, dynamic>{},
          options: Options(headers: {
            'X-Requested-With': 'fetch',
            'X-CSRF-Token': token,
            'Content-Type': 'application/json',
          }),
        );
        return decodeResponse(response.data);
      } on DioException catch (error) {
        final responseBody = decodeResponse(error.response?.data);
        final serverMessage = responseBody is Map
            ? responseBody['error']?.toString() ?? ''
            : '';
        final staleCsrf = error.response?.statusCode == 403 &&
            (serverMessage.contains('امنیت نښه') ||
             serverMessage.contains('CSRF'));
        if (attempt == 0 && staleCsrf) {
          _csrf = null;
          continue;
        }
        if (error.response?.statusCode == 401) {
          _csrf = null;
        }
        throw _error(error);
      }
    }
    throw const ApiException('د امنیت نښه تازه نه شوه؛ بیا هڅه وکړئ.');
  }

  Future<String> csrfToken() async {
    if (_csrf != null) return _csrf!;
    final result = await get('csrf');
    if (result is Map) {
      // The PHP API returns {"token":"..."}. Also accept a wrapped response
      // from a hosting proxy; never print or log the token itself.
      final nested = result['data'] is Map
          ? RasanayApi.map(result['data'])
          : <String, dynamic>{};
      final candidates = [
        result['token'],
        result['csrf'],
        result['csrf_token'],
        nested['token'],
        nested['csrf'],
        nested['csrf_token'],
      ];
      for (final candidate in candidates) {
        if (candidate is String && candidate.trim().isNotEmpty) {
          _csrf = candidate.trim();
          return _csrf!;
        }
      }
      final serverError = result['error'];
      if (serverError is String && serverError.trim().isNotEmpty) {
        throw ApiException(serverError.trim());
      }
      final fields = result.keys.map((key) => key.toString()).join(', ');
      throw ApiException(
        'د سرور د امنیت لارې ځواب ناسم دی؛ token ونه موندل شو. '
        'د ځواب ساحې: ${fields.isEmpty ? 'تش' : fields}',
      );
    }
    final kind = result == null ? 'تش ځواب' : result.runtimeType.toString();
    throw ApiException(
      'د امنیت لاره JSON نقشه نه راګرځوي؛ د ځواب ډول: $kind',
    );
  }

  Future<dynamic> session() => get('session');
  Future<dynamic> login(String handle, String password) =>
      send('login', {'h': handle, 'pw': password});

  Future<dynamic> sendSignupCode({
    required String name,
    required String handle,
    required String email,
    required String password,
    required bool termsAccepted,
  }) =>
      send('sendSignupCode', {
        'n': name,
        'h': handle,
        'email': email,
        'pw': password,
        'terms_accepted': termsAccepted,
      });

  Future<dynamic> signup(String code) => send('signup', {'code': code});
  Future<dynamic> forgotPassword(String identifier) =>
      send('forgotPassword', {'identifier': identifier});
  Future<dynamic> resetPassword(
    String identifier,
    String code,
    String newPassword,
  ) =>
      send('resetPassword', {
        'identifier': identifier,
        'code': code,
        'new_password': newPassword,
      });

  Future<void> logout() async {
    try {
      await send('logout');
    } finally {
      _csrf = null;
      await _cookies.deleteAll();
    }
  }

  Future<Map<String, dynamic>> feed({
    String tab = 'fy',
    String? cursor,
  }) async =>
      map(await get('feedPage', {'tab': tab, 'cursor': cursor}));

  Future<Map<String, dynamic>> feedNew({
    required String tab,
    required int since,
  }) async =>
      map(await get('feed_new', {'tab': tab, 'since': since}));

  Future<Map<String, dynamic>> createPost(
    String text,
    List<String> images,
  ) async =>
      map(await send('post', {'text': text, 'images': images}));

  Future<Map<String, dynamic>> react(String postId, String kind) async =>
      map(await send('react', {'pid': postId, 'kind': kind}));

  Future<Map<String, dynamic>> editPost(String postId, String text) async =>
      map(await send('editPost', {'pid': postId, 'text': text}));

  Future<void> deletePost(String postId) async {
    await send('del', {'pid': postId});
  }

  Future<void> pinPost(String postId, bool pin) async {
    await send('pinPost', {'pid': postId, 'pin': pin});
  }

  Future<Map<String, dynamic>> quotePost(String postId, String text) async =>
      map(await send('quotePost', {'pid': postId, 'text': text}));

  Future<Map<String, dynamic>> postDetail(String postId) async =>
      map(await get('getPost', {'pid': postId}));

  Future<Map<String, dynamic>> comments(String postId, {String? cursor}) async =>
      map(await get('commentsPage', {'pid': postId, 'cursor': cursor}));

  Future<void> comment(
    String postId,
    String text, {
    String? parentId,
  }) async {
    await send('comment', {
      'pid': postId,
      'text': text,
      if (parentId != null) 'parent_id': parentId,
    });
  }

  Future<void> deleteComment(String id) async {
    await send('deleteComment', {'id': id});
  }

  Future<Map<String, dynamic>> profile(String handle) async =>
      map(await get('profile', {'h': handle}));

  Future<Map<String, dynamic>> profileTab(String handle, String tab) async =>
      map(await get('profileTab', {'h': handle, 'tab': tab}));

  Future<dynamic> follow(String userId) => send('follow', {'id': userId});

  Future<Map<String, dynamic>> search(
    String term,
    String type, {
    String? cursor,
  }) async =>
      map(await get('searchPage', {
        'q': term,
        'type': type,
        'cursor': cursor,
      }));

  Future<List<dynamic>> trends() async =>
      list(await get('trendingTags'));

  Future<List<dynamic>> suggestions() async =>
      list(await get('suggest'));

  Future<List<dynamic>> followList(String userId, String type) async =>
      list(await get('followList', {'id': userId, 'type': type}));

  Future<List<dynamic>> stories({String? userId}) async =>
      list(await get('stories', {'uid': userId}));

  Future<void> createStory(String imageData) async {
    await send('createStory', {'image': imageData});
  }

  Future<void> deleteStory(String storyId) async {
    await send('deleteStory', {'id': storyId});
  }

  Future<List<dynamic>> bookmarks() async =>
      list(await get('bookmarks'));

  Future<Map<String, dynamic>> notifications({
    String? cursor,
    String tab = 'all',
  }) async =>
      map(await get('notifsPage', {'cursor': cursor, 'tab': tab}));

  Future<void> markNotificationsRead([List<String>? ids]) async {
    await send('markNotifsRead', {
      if (ids != null && ids.isNotEmpty) 'ids': ids,
    });
  }

  Future<Map<String, dynamic>> unreadCounts() async =>
      map(await get('unreadCounts'));

  Future<List<dynamic>> chats() async => list(await get('chats'));

  Future<Map<String, dynamic>> thread(String userId) async =>
      map(await get('thread', {'uid': userId}));

  Future<void> sendMessage(String userId, String text) async {
    await send('send', {'uid': userId, 'text': text});
  }

  Future<void> deleteMessage(String messageId) async {
    await send('deleteMessage', {'id': messageId});
  }

  Future<void> sendEmailCode() async {
    await send('sendEmailCode');
  }

  Future<void> verifyEmailCode(String code) async {
    await send('verifyEmailCode', {'code': code});
  }

  Future<Map<String, dynamic>> settings() async =>
      map(await get('settings'));

  Future<void> saveSettings(Map<String, dynamic> settings) async {
    await send('saveSettings', settings);
  }

  Future<Map<String, dynamic>> updateProfile(
    Map<String, dynamic> values,
  ) async =>
      map(await send('update', values));

  Future<Map<String, dynamic>> updateAccount({
    required String name,
    required String handle,
    String? email,
    bool clearEmail = false,
  }) async =>
      map(await send('updateAccount', {
        'name': name,
        'handle': handle,
        if (email != null) 'email': email,
        'clear_email': clearEmail,
      }));

  Future<Map<String, dynamic>> changePassword(
    String current,
    String next,
  ) async =>
      map(await send('changePassword', {
        'current_password': current,
        'new_password': next,
      }));

  Future<Map<String, dynamic>> deleteAccount(String password) async =>
      map(await send('deleteAccount', {
        'password': password,
        'confirm': 'DELETE',
      }));

  Future<Map<String, dynamic>> exportData() async =>
      map(await get('export'));

  Future<List<dynamic>> sessions() async =>
      list(await get('sessions'));

  Future<void> revokeSession(String id) async {
    await send('revokeSession', {'id': id});
  }

  Future<void> logoutAll() async {
    await send('logoutAll');
    _csrf = null;
    await _cookies.deleteAll();
  }

  Future<List<dynamic>> followRequests() async =>
      list(await get('followRequests'));

  Future<void> reviewFollow(String id, bool approve) async {
    await send('reviewFollow', {
      'id': id,
      'action': approve ? 'approve' : 'reject',
    });
  }

  Future<Map<String, dynamic>> blockLists() async =>
      map(await get('blockLists'));

  Future<void> relation(String route, String id) async {
    await send(route, {'id': id});
  }

  Future<void> report(
    String type,
    String id,
    String reason,
    String note,
  ) async {
    await send('report', {
      'target_type': type,
      'target_id': id,
      'reason': reason,
      'note': note,
    });
  }

  Future<dynamic> verificationStatus() => get('verificationStatus');

  Future<void> requestVerification(
    String name,
    String category,
    String links, {
    String? idImage,
  }) async {
    await send('requestVerification', {
      'full_name': name,
      'category': category,
      'proof_links': links,
      if (idImage != null && idImage.isNotEmpty) 'id_image': idImage,
    });
  }

  Future<List<dynamic>> adminReports() async =>
      list(await get('adminReports'));

  Future<List<dynamic>> adminUsers(String query) async =>
      list(await get('adminUsers', {'q': query}));

  Future<List<dynamic>> adminVerifications() async =>
      list(await get('adminVerifications'));

  Future<List<dynamic>> adminAudit() async =>
      list(await get('adminAudit'));

  Future<void> adminReportAction({
    required String reportId,
    required String action,
    required String reason,
    int days = 7,
  }) async {
    await send('adminReportAction', {
      'id': reportId,
      'action': action,
      'reason': reason,
      'days': days,
    });
  }

  Future<void> adminUserAction({
    required String userId,
    required String action,
    required String reason,
    int days = 7,
    String? role,
  }) async {
    await send('adminUserAction', {
      'id': userId,
      'action': action,
      'reason': reason,
      'days': days,
      if (role != null) 'role': role,
    });
  }

  Future<void> adminVerificationAction({
    required String requestId,
    required String action,
    required String reason,
  }) async {
    await send('adminVerificationAction', {
      'id': requestId,
      'action': action,
      'reason': reason,
    });
  }

  String imageUrl(String? path) {
    if (path == null || path.isEmpty) return '';
    final parsed = Uri.tryParse(path);
    if (parsed != null && parsed.hasScheme) return path;
    final base = Uri.parse(apiBaseUrl);
    return base.resolve(path.startsWith('/') ? path.substring(1) : path).toString();
  }

  void close() => _dio.close(force: true);

  ApiException _error(DioException error) {
    final status = error.response?.statusCode;
    final body = decodeResponse(error.response?.data);
    if (body is Map && body['error'] is String) {
      return ApiException(body['error'] as String, statusCode: status);
    }
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return const ApiException('د سرور ځواب ځنډېږي؛ بیا هڅه وکړئ.');
    }
    if (error.type == DioExceptionType.connectionError ||
        error.error is SocketException) {
      return const ApiException('انټرنېټ یا د سرور اړیکه وګورئ.');
    }
    return ApiException('د سرور ستونزه ده. (HTTP ${status ?? '—'})',
        statusCode: status);
  }

  /// Dio may return a JSON response as String when a shared host sends
  /// an incorrect/missing Content-Type header. Decode JSON text before any
  /// route handler inspects it. The legacy endpoint may also return the raw
  /// 64-character PHP CSRF hex token as plain text.
  static dynamic decodeResponse(dynamic value) {
    dynamic current = value;
    for (var depth = 0; depth < 3 && current is String; depth++) {
      var source = current.trim();
      if (source.startsWith('\uFEFF')) source = source.substring(1).trimLeft();
      if (source.isEmpty) return null;
      try {
        current = jsonDecode(source);
      } on FormatException {
        current = source;
        break;
      }
    }
    if (current is String) {
      final token = current.trim();
      if (RegExp(r'^[a-fA-F0-9]{64}
    if (value is Map) {
      return value.map((key, val) => MapEntry(key.toString(), val));
    }
    return <String, dynamic>{};
  }

  static List<dynamic> list(dynamic value) =>
      value is List ? value : const [];

  static String str(dynamic value, [String fallback = '']) =>
      value == null ? fallback : value.toString();

  static int integer(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;

  static bool boolean(dynamic value) =>
      value == true || value == 1 || value == '1';
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}
).hasMatch(token)) {
        return <String, dynamic>{'token': token};
      }
    }
    return current;
  }

  static Map<String, dynamic> map(dynamic value) {
    value = decodeResponse(value);
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, val) => MapEntry(key.toString(), val));
    }
    return <String, dynamic>{};
  }

  static List<dynamic> list(dynamic value) =>
      value is List ? value : const [];

  static String str(dynamic value, [String fallback = '']) =>
      value == null ? fallback : value.toString();

  static int integer(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;

  static bool boolean(dynamic value) =>
      value == true || value == 1 || value == '1';
}

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}
