import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'app_utils.dart' show AppLanguage;
import 'disk_image_cache.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://nawaaf.com/api.php',
);

/// Canonical links for server-rendered social previews. Human browsers are
/// redirected by share.php; WhatsApp, Facebook and Telegram read its OG tags.
String nawaPostShareUrl(Object? postId) => Uri.https(
  'nawaaf.com',
  'share.php',
  {'type': 'post', 'id': (postId ?? '').toString().trim()},
).toString();

String nawaProfileShareUrl(Object? handle) {
  final clean = (handle ?? '').toString().trim().replaceFirst(RegExp(r'^@+'), '');
  return Uri.https(
    'nawaaf.com',
    'share.php',
    {'type': 'profile', 'handle': clean},
  ).toString();
}

String optimizeNawaCloudinaryUrl(String value, {int maxWidth = 1080}) {
  final raw = value.trim();
  final match = RegExp(r'^(https://res\\.cloudinary\\.com/[^/]+/(image|video)/upload/)(.*)
final Map<String, _GuardedActionRequest> _guardedActionRequests = <String, _GuardedActionRequest>{};

String? _guardedActionKey(String route, dynamic body) {
  final data = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
  String value(List<String> keys) {
    for (final key in keys) {
      final item = data[key];
      if (item != null && '$item'.isNotEmpty) return '$item';
    }
    return '';
  }
  String? action;
  switch (route) {
    case 'react':
      final kind = value(['kind']);
      if (kind == 'like' || kind == 'rt' || kind == 'bm') action = kind;
      break;
    case 'follow': action = 'follow'; break;
    case 'boostPost': action = 'boost-post'; break;
    case 'adminVerificationAction': action = 'admin-verification'; break;
    case 'adminSponsoredAction': action = 'admin-sponsored'; break;
    default:
      if (route.toLowerCase().contains('bookmark')) action = 'bm';
  }
  if (action == null) return null;
  final id = value(['pid', 'post_id', 'id', 'request_id']);
  final actionValue = value(['action', 'mode']);
  return '$action:$id:$actionValue';
}

class RasanayApi {
  static const String userAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';
  static const String forcedUpdateFallbackUrl =
      'https://nawaaf.com/apk';
  static void Function(Map<String, dynamic> update)? onForcedUpdateRequired;

  static Map<String, String> appClientHeaders(String buildNumber) => {
        'X-Nawa-Client': 'android',
        'X-Nawa-App-Version': buildNumber,
      };

  static Map<String, dynamic>? forcedUpdatePayload(
    int? statusCode,
    dynamic responseBody,
  ) {
    final decoded = decodeResponse(responseBody);
    final isForcedUpdate = statusCode == 426 ||
        (decoded is Map && decoded['code']?.toString() == 'APP_UPDATE_REQUIRED');
    if (!isForcedUpdate) return null;
    final payload = map(decoded);
    payload['code'] = 'APP_UPDATE_REQUIRED';
    final downloadUrl = str(payload['apk_download_url']).trim();
    payload['apk_download_url'] =
        downloadUrl.isEmpty ? forcedUpdateFallbackUrl : downloadUrl;
    return payload;
  }

  RasanayApi._(this._dio, this._cookies, this.accountKey);

  final Dio _dio;
  final PersistCookieJar _cookies;
  final String accountKey;
  String? _csrf;
  final Map<String, int> _imageVersions = <String, int>{};

  static Future<RasanayApi> create({String accountKey = 'default'}) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final dir = await getApplicationSupportDirectory();
    final safeKey = accountKey.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    final cookiePath = safeKey == 'default'
        ? '${dir.path}/rasanay-session-cookies'
        : '${dir.path}/rasanay-session-cookies-$safeKey';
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
      headers: {
        'Accept': 'application/json',
        'X-Requested-With': 'fetch',
        'User-Agent': userAgent,
        'Accept-Encoding': 'gzip',
        ...appClientHeaders(packageInfo.buildNumber),
      },
      responseType: ResponseType.plain,
    ));
    dio.interceptors.add(CookieManager(jar));
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) async {
          final body = response.data;
          final opts = response.requestOptions;
          if (body is String &&
              body.contains('slowAES.decrypt(') &&
              opts.extra['_if_retried'] != true) {
            final cookieValue = _solveInfinityFreeTestCookie(body);
            if (cookieValue != null) {
              await jar.saveFromResponse(opts.uri, [
                Cookie('__test', cookieValue)..path = '/',
              ]);
              opts.extra['_if_retried'] = true;
              try {
                final retried = await dio.fetch<dynamic>(opts);
                return handler.resolve(retried);
              } on DioException catch (err) {
                return handler.reject(err);
              }
            }
          }
          return handler.next(response);
        },
        onError: (error, handler) {
          final update = forcedUpdatePayload(
            error.response?.statusCode,
            error.response?.data,
          );
          if (update != null) {
            try {
              onForcedUpdateRequired?.call(update);
            } catch (_) {
              // UI notification must never replace the original HTTP error.
            }
          }
          handler.next(error);
        },
      ),
    );
    return RasanayApi._(dio, jar, safeKey);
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

  /// In-memory stale-while-revalidate store; cleared when the account changes.
  final Map<String, dynamic> swr = {};

  int swrEpoch = 0;
  String? _owner;
  final Map<String, Future<dynamic>> _inflightGets = <String, Future<dynamic>>{};
  void clearSwr() {
    swr.clear();
    swrEpoch++;
  }

  /// Remember posts seen in lists so detail/profile pages can paint at once.
  void _seed(dynamic v) {
    if (v is Map) {
      for (final x in v.values) {
        if (x is List) _seed(x);
      }
    } else if (v is List) {
      for (final e in v) {
        if (e is Map && e['id'] != null && e['user'] is Map) {
          swr['seed:${e['id']}'] = e;
          swr['user:${e['user']['h']}'] = e['user'];
        }
      }
    }
  }

  Future<dynamic> get(String route, [Map<String, dynamic>? query]) {
    final ordered=<String,dynamic>{};
    if(query!=null){final keys=query.keys.toList()..sort();for(final key in keys){ordered[key]=query[key];}}
    final uri=_url(route,ordered),key='$accountKey|$uri';
    final pending=_inflightGets[key];if(pending!=null)return pending;
    final future=_getUnshared(route,uri);_inflightGets[key]=future;
    future.then<void>((_) {if(identical(_inflightGets[key],future))_inflightGets.remove(key);},
      onError:(Object _) {if(identical(_inflightGets[key],future))_inflightGets.remove(key);});
    return future;
  }

  Future<dynamic> _getUnshared(String route, Uri uri) async {
    try{
      final response=await _dio.getUri<dynamic>(uri);
      final result=decodeResponse(response.data);
      if(route=='session'){
        final id=result is Map?'${result['id']}':'';
        if(_owner!=null&&_owner!=id)clearSwr();
        _owner=id;
      }
      _seed(result);return result;
    }on DioException catch(error){throw _error(error);}
  }

  Future<Map<String, dynamic>> _post(String route, [Map<String, dynamic>? body]) async =>
      map(await send(route, body));

  Future<dynamic> send(String route, [dynamic body]) {
    final actionKey=_guardedActionKey(route,body);
    if(actionKey==null)return _sendUnGuarded(route,body);
    final key='$accountKey|$actionKey',previous=_guardedActionRequests[key];
    if(previous!=null)return previous.future;
    final future=_sendUnGuarded(route,body);
    _guardedActionRequests[key]=_GuardedActionRequest(future);
    future.then<void>((_) {if(identical(_guardedActionRequests[key]?.future,future))_guardedActionRequests.remove(key);},
      onError:(Object _) {if(identical(_guardedActionRequests[key]?.future,future))_guardedActionRequests.remove(key);});
    return future;
  }

  Future<dynamic> _sendUnGuarded(String route, [dynamic body]) async {
    if (RegExp('login|logout|switch|account|signup|block|mute', caseSensitive: false)
        .hasMatch(route)) {
      clearSwr();
    }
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
            'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
            if (body is! FormData) 'Content-Type': 'application/json',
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
  Future<Map<String, dynamic>> googleConfig() async =>
      map(await get('googleConfig'));
  Future<dynamic> googleAuth(
    String idToken, {
    String code = '',
    String birthDate = '',
    bool termsAccepted = false,
  }) => send('google_auth', {
    'id_token': idToken,
    if (code.isNotEmpty) 'code': code,
    if (birthDate.isNotEmpty) 'dob': birthDate,
    'terms_accepted': termsAccepted,
  });
  Future<RasanayApi> copySessionToAccount(String handle) async {
    final target = await RasanayApi.create(accountKey: handle);
    try {
      final uri = _url('session');
      final sessionCookies = await _cookies.loadForRequest(uri);
      if (sessionCookies.isEmpty) {
        throw const ApiException('د ګوګل ناسته خوندي نه شوه؛ بیا ننوتل وازمویئ.');
      }
      await target._cookies.saveFromResponse(uri, sessionCookies);
      target._csrf = _csrf;
      return target;
    } catch (_) {
      target.close();
      rethrow;
    }
  }
  Future<dynamic> login(String handle, String password, [String code = '']) =>
      send('login', {'h': handle, 'pw': password, 'code': code});

  Future<bool> twoFactor() async => map(await get('get2fa'))['enabled'] == true;
  Future<void> setTwoFactor(bool enabled, String password) async {
    await send('set2fa', {'enabled': enabled, 'password': password});
  }

  Future<dynamic> sendSignupCode({
    required String name,
    required String handle,
    required String email,
    required String password,
    required bool termsAccepted,
    required String birthDate,
  }) =>
      send('sendSignupCode', {
        'n': name,
        'h': handle,
        'email': email,
        'pw': password,
        'dob': birthDate,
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

  Future<void> savePushToken(String token, {String platform = 'android'}) async {
    final clean = token.trim();
    if (clean.isEmpty) return;
    await send('savePushToken', {'token': clean, 'platform': platform});
  }

  Future<void> removePushToken([String? token]) async {
    await send('removePushToken', {
      if (token != null && token.trim().isNotEmpty) 'token': token.trim(),
    });
  }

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
    List<String>? topics,
    String? topic,
    bool includeMuted = false,
  }) async =>
      map(await get('feedPage', {
        'tab': tab,
        'cursor': cursor,
        if (topic != null) 'topic': topic,
        if (includeMuted) 'include_muted': '1',
        if (topics != null && topics.isNotEmpty) 'topics': topics.join(','),
      }));

  Future<Map<String, dynamic>> feedNew({
    required String tab,
    required int since,
  }) async =>
      map(await get('feed_new', {'tab': tab, 'since': since}));

  Future<Map<String, dynamic>> notificationPoll({
    int afterNotificationId = 0,
    int afterMessageId = 0,
  }) async => map(await get('notificationPoll', {
    'after_notification_id': afterNotificationId,
    'after_message_id': afterMessageId,
  }));

  Future<Map<String, dynamic>> reels() async =>
      map(await get('reels'));

  Future<Map<String, dynamic>> uploadVideo(String filePath, String text, {String replyPolicy = 'everyone', int? durationSeconds, List<String>? taggedUserIds, bool aiGenerated = false, void Function(int sent, int total)? onProgress, CancelToken? cancelToken}) async {
    try {
      final sign = await _post('videoUploadSign', <String, dynamic>{});
      if (sign['configured'] == true && sign['cloud_name'] != null) {
        final cloudName = sign['cloud_name'].toString();
        final form = FormData.fromMap({
          'file': await MultipartFile.fromFile(filePath, filename: filePath.split('/').last),
          'api_key': sign['api_key'].toString(),
          'timestamp': sign['timestamp'].toString(),
          'folder': sign['folder'].toString(),
          'public_id': sign['public_id'].toString(),
          'signature': sign['signature'].toString(),
        });
        final cldRes = await Dio().post<dynamic>(
          'https://api.cloudinary.com/v1_1/$cloudName/video/upload',
          data: form,
          cancelToken: cancelToken,
          onSendProgress: onProgress,
          options: Options(sendTimeout: const Duration(minutes: 5), receiveTimeout: const Duration(minutes: 5)),
        );
        final cldMap = map(decodeResponse(cldRes.data));
        final secureUrl = (cldMap['secure_url'] ?? '').toString();
        if (secureUrl.isNotEmpty) {
          return await _post('postVideoUrl', <String, dynamic>{
            'video_url': secureUrl,
            'text': text,
            'reply_policy': replyPolicy,
            if (aiGenerated) 'content_disclosure': {'ai_generated': true},
            'duration': durationSeconds ?? ((cldMap['duration'] is num) ? (cldMap['duration'] as num).round() : 0),
            if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
          });
        }
      } else if (sign['max_bytes'] is num) {
        final maxB = (sign['max_bytes'] as num).toInt();
        final fileLen = await File(filePath).length();
        if (maxB > 0 && fileLen > maxB) {
          throw ApiException('ویډیو تر ${maxB ~/ (1024 * 1024)} MB لویه ده (د سرور حد).');
        }
      }
    } on ApiException {
      rethrow;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
    } catch (_) {
      // Fall back to standard PHP upload if direct Cloudinary signing fails
    }
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await csrfToken();
      try {
        final form = FormData.fromMap({
          'text': text,
          'reply_policy': replyPolicy,
          'ai_generated': aiGenerated ? '1' : '0',
          if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': jsonEncode(taggedUserIds),
          'video': await MultipartFile.fromFile(
            filePath,
            filename: filePath.split('/').last,
          ),
        });
        final response = await _dio.postUri<dynamic>(
          _url('uploadVideo'),
          data: form,
          cancelToken: cancelToken,
          onSendProgress: onProgress,
          options: Options(
            sendTimeout: const Duration(minutes: 3),
            receiveTimeout: const Duration(minutes: 3),
            headers: {
              'X-Requested-With': 'fetch',
              'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
            },
          ),
        );
        return map(decodeResponse(response.data));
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
        if (error.response?.statusCode == 401) _csrf = null;
        throw _error(error);
      }
    }
    throw const ApiException('د امنیت نښه تازه نه شوه؛ بیا هڅه وکړئ.');
  }

  Future<Map<String, dynamic>> appUpdateInfo() async =>
      map(await get('appUpdateInfo'));

  Future<Map<String, dynamic>> adminAppUpdate() async =>
      map(await get('adminAppUpdate'));

  Future<void> saveAdminAppUpdate(Map<String, dynamic> settings) async {
    await send('adminAppUpdateSave', settings);
  }

  Future<Map<String, dynamic>> createPost(
    String text,
    List<String> images, {
    String? replyPolicy,
    String? topic,
    String? locationName,
    List<String>? taggedUserIds,
    Map<String, dynamic>? contentDisclosure,
    List<String>? altText,
    List<String>? pollOptions,
    int pollDurationSeconds = 86400,
  }) async =>
      map(await send('post', {
        'text': text,
        if (topic != null && topic.isNotEmpty) 'topic': topic,
        'images': images,
        if (replyPolicy != null && replyPolicy.isNotEmpty) 'reply_policy': replyPolicy,
        if (locationName != null && locationName.isNotEmpty) 'location_name': locationName,
        if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
        if (contentDisclosure != null && contentDisclosure.isNotEmpty) 'content_disclosure': contentDisclosure,
        if (altText != null && altText.any((value) => value.trim().isNotEmpty)) 'alt_text': altText,
        if (pollOptions != null && pollOptions.isNotEmpty) 'poll_options': pollOptions,
        if (pollOptions != null && pollOptions.isNotEmpty) 'poll_duration': pollDurationSeconds,
      }));

  Future<Map<String, dynamic>> votePoll(String postId, String optionId) async =>
      map(await send('pollVote', {'post_id': postId, 'option_id': optionId}));

  Future<Map<String, dynamic>> pollResults(String postId) async =>
      map(await get('pollResults', {'id': postId}));

  Future<Map<String, dynamic>> react(String postId, String kind) async =>
      map(await send('react', {'pid': postId, 'kind': kind}));

  Future<Map<String, dynamic>> mushairaChains({String? cursor}) async =>
      map(await get('mushairaChains', {if (cursor != null) 'cursor': cursor}));
  Future<Map<String, dynamic>> mushairaChain(String id) async =>
      map(await get('mushairaChain', {'id': id}));
  Future<Map<String, dynamic>> mushairaCreate({
    required String title, required String language, required String line,
  }) async => map(await send('mushairaCreate', {
        'title': title, 'language': language, 'line': line,
      }));
  Future<Map<String, dynamic>> mushairaAppend(String chainId, String text) async =>
      map(await send('mushairaAppend', {'chain_id': chainId, 'text': text}));
  Future<Map<String, dynamic>> mushairaLike(String lineId) async =>
      map(await send('mushairaLike', {'line_id': lineId}));

  Future<Map<String, dynamic>> todayPackPreview() async =>
      map(await get('todayPackPreview'));
  Future<Map<String, dynamic>> todayPackDownload() async =>
      map(await get('todayPackDownload'));
  Future<Map<String, dynamic>> offlineActionsSync(
    List<Map<String, dynamic>> actions,
  ) async => map(await send('offlineActionsSync', {'actions': actions}));
  Future<Map<String, dynamic>> pocketCandidates({String source = 'public'}) async =>
      map(await get('pocketCandidates', {'source': source}));
  Future<Map<String, dynamic>> pocketExport(
    List<String> ids, {String source = 'public'}
  ) async => map(await send('pocketExport', {'ids': ids, 'source': source}));

  Future<Map<String, dynamic>> solvedLibrary({
    String query = '', String category = 'all', String status = 'all', String? cursor,
  }) async => map(await get('solvedLibrary', {
        if (query.isNotEmpty) 'q': query,
        if (category != 'all') 'category': category,
        if (status != 'all') 'status': status,
        if (cursor != null) 'cursor': cursor,
      }));
  Future<Map<String, dynamic>> solvedQuestion(String postId) async =>
      map(await get('solvedQuestion', {'post_id': postId}));
  Future<Map<String, dynamic>> questionCreate({
    required String title, required String body, required String category,
  }) async => map(await send('questionCreate', {
        'title': title, 'body': body, 'category': category,
      }));
  Future<Map<String, dynamic>> questionSolve(String postId, String commentId) async =>
      map(await send('questionSolve', {'post_id': postId, 'comment_id': commentId}));
  Future<Map<String, dynamic>> questionReport(
    String postId, {String reason = 'other', String note = ''}
  ) async => map(await send('questionReport', {
        'post_id': postId, 'reason': reason, 'note': note,
      }));


  Future<Map<String, String>> appFonts() async {
    final res = map(await get('appFonts'));
    final raw = map(res['fonts']);
    return raw.map((k, v) => MapEntry(k, (v ?? '').toString()));
  }

  Future<Map<String, String>> adminSaveAppFont(String lang, String fontFamily) async {
    final res = map(await send('adminSaveAppFont', {'lang': lang, 'font_family': fontFamily}));
    final raw = map(res['fonts']);
    return raw.map((k, v) => MapEntry(k, (v ?? '').toString()));
  }

  Future<Map<String, dynamic>?> exploreAd() async {
    final res = map(await get('exploreAd'));
    final ad = res['ad'];
    return ad is Map ? Map<String, dynamic>.from(ad) : null;
  }

  Future<List<dynamic>> adminExploreAds() async =>
      list(map(await get('adminExploreAds'))['items']);

  Future<Map<String, dynamic>> adminSaveExploreAd(
    Map<String, dynamic> fields, {
    String? imagePath,
    String? videoPath,
    void Function(int sent, int total)? onProgress,
  }) async {
    final hasImg = imagePath != null && imagePath.trim().isNotEmpty;
    final hasVid = videoPath != null && videoPath.trim().isNotEmpty;
    final payload = Map<String, dynamic>.from(fields);
    if (hasVid) {
      final ext = videoPath.split('.').last.toLowerCase();
      if (!const ['mp4', 'mov', 'webm', 'm4v'].contains(ext)) {
        throw const ApiException('د اعلان ویډیو باید MP4، MOV، WEBM یا M4V وي.');
      }
      final byteLength = await File(videoPath).length();
      // Video files are sent directly to the signed Cloudinary endpoint below.
      // Never send a video file through InfinityFree PHP multipart uploads,
      // especially above the shared-host 8 MB request limit.
      final signed = map(await get('adminExploreAdVideoUploadSign'));
      final maxBytes = signed['max_bytes'] is num
          ? (signed['max_bytes'] as num).toInt()
          : 50 * 1024 * 1024;
      if (byteLength < 1 || byteLength > maxBytes) {
        final maxMb = (maxBytes / (1024 * 1024)).floor();
        throw ApiException('د اعلان ویډیو تر ' + maxMb.toString() +
            ' MB کوچنۍ وټاکئ، یا د ویډیو لینک وکاروئ.');
      }
      final cloudName = (signed['cloud_name'] ?? '').toString().trim();
      final apiKey = (signed['api_key'] ?? '').toString().trim();
      final folder = (signed['folder'] ?? '').toString().trim();
      final publicId = (signed['public_id'] ?? '').toString().trim();
      final signature = (signed['signature'] ?? '').toString().trim();
      final timestamp = (signed['timestamp'] ?? '').toString().trim();
      if (cloudName.isEmpty ||
          apiKey.isEmpty ||
          folder != 'afghan_rasanay_ads' ||
          !RegExp(r'^video_[a-f0-9]{24}$').hasMatch(publicId) ||
          signature.isEmpty ||
          timestamp.isEmpty) {
        throw const ApiException('د اعلان خوندي اپلوډ لاسلیک ناسم دی؛ بیا هڅه وکړئ.');
      }

      final uploadDio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(minutes: 4),
        receiveTimeout: const Duration(minutes: 3),
        responseType: ResponseType.json,
        headers: const {'Accept': 'application/json'},
      ));
      try {
        final upload = FormData.fromMap({
          'file': await MultipartFile.fromFile(
            videoPath,
            filename: videoPath.split('/').last,
          ),
          'api_key': apiKey,
          'timestamp': timestamp,
          'folder': folder,
          'public_id': publicId,
          'signature': signature,
        });
        final response = await uploadDio.post<dynamic>(
          'https://api.cloudinary.com/v1_1/$cloudName/video/upload',
          data: upload,
          onSendProgress: onProgress,
        );
        final uploaded = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        final secureUrl = (uploaded['secure_url'] ?? '').toString().trim();
        final uri = Uri.tryParse(secureUrl);
        final pathParts = uri?.pathSegments ?? const <String>[];
        var folderIndex = 3;
        if (pathParts.length > 3 && RegExp(r'^v[0-9]+$').hasMatch(pathParts[3])) {
          folderIndex = 4;
        }
        if (uri == null ||
            uri.scheme != 'https' ||
            uri.host.toLowerCase() != 'res.cloudinary.com' ||
            pathParts.length <= folderIndex + 1 ||
            pathParts[0] != cloudName ||
            pathParts[1] != 'video' ||
            pathParts[2] != 'upload' ||
            pathParts[folderIndex] != folder ||
            pathParts[folderIndex + 1].split('.').first != publicId) {
          throw const ApiException('Cloudinary د اعلان خوندي ویډیو URL بېرته ورنه کړ.');
        }
        payload['video_url'] = secureUrl;
        onProgress?.call(byteLength, byteLength);
      } on DioException catch (error) {
        var detail = _serverErrorMessage(error.response?.data) ?? '';
        if (detail.trim().isEmpty) {
          if (error.response?.statusCode == 413) {
            detail = 'Cloudinary د فایل د اندازې حد رد کړ (HTTP 413).';
          } else if (error.response?.statusCode == 415) {
            detail = 'Cloudinary د ویډیو بڼه نه مني (HTTP 415).';
          } else if (error.type == DioExceptionType.sendTimeout ||
              error.type == DioExceptionType.receiveTimeout) {
            detail = 'د Cloudinary اپلوډ وخت پای ته ورسېد؛ اړیکه وګورئ او بیا هڅه وکړئ.';
          } else if (error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout) {
            detail = 'Cloudinary ته اړیکه جوړه نه شوه؛ انټرنېټ وګورئ.';
          } else {
            detail = error.message ?? 'Cloudinary د ویډیو اپلوډ ناکام کړ.';
          }
        }
        throw ApiException('د اعلان ویډیو اپلوډ ناکام شو: ' + detail,
            statusCode: error.response?.statusCode);
      } finally {
        uploadDio.close(force: true);
      }
    }
    if (hasImg) {
      final form = FormData.fromMap({
        ...payload,
        'image': await MultipartFile.fromFile(
          imagePath,
          filename: imagePath.split('/').last,
        ),
      });
      return map(await send('adminSaveExploreAd', form));
    }
    return map(await send('adminSaveExploreAd', payload));
  }

  Future<void> adminDeleteExploreAd(int id) async {
    await send('adminDeleteExploreAd', {'id': id});
  }

  Future<Map<String, dynamic>> reactComment(String commentId, String kind) async =>
      map(await send('reactComment', {'id': commentId, 'kind': kind}));

  Future<List<dynamic>> postHistory(String postId) async =>
      (map(await get('postHistory', {'pid': postId}))['items'] as List?) ?? const [];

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

  Future<Map<String, dynamic>> comment(
    String postId,
    String text, {
    String? parentId,
    String? img,
  }) async =>
      map(await send('comment', {
        'pid': postId,
        'text': text,
        if (parentId != null) 'parent_id': parentId,
        if (img != null && img.isNotEmpty) 'img': img,
      }));

  Future<void> deleteComment(String id) async {
    await send('deleteComment', {'id': id});
  }

  Future<Map<String, dynamic>> profile(String handle) async =>
      map(await get('profile', {'h': handle}));

  Future<Map<String, dynamic>> profileTab(
    String handle,
    String tab, {
    String? cursor,
  }) async =>
      map(await get('profileTab', {
        'h': handle,
        'tab': tab,
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      }));


  Future<Map<String, dynamic>> mutedWords() async =>
      map(await get('mutedWords'));
  Future<void> saveMutedWords(List<String> words) async {
    await send('saveMutedWords', {'words': words});
  }
  Future<Map<String, dynamic>> starterPacks() async =>
      map(await get('starterPacks'));
  Future<Map<String, dynamic>> followStarterPack(String packId) async =>
      map(await send('followStarterPack', {'pack_id': packId}));
  Future<void> hideReply(String id) async {
    await send('hideReply', {'id': id});
  }
  Future<Map<String, dynamic>> revealReply(String id) async =>
      map(await get('revealReply', {'id': id}));
  Future<Map<String, dynamic>> organizationJobs(String organizationId) async =>
      map(await get('organizationJobs', {'organization_id': organizationId}));
  Future<Map<String, dynamic>> organizationJobSave(Map<String, dynamic> data) async =>
      map(await send('organizationJobSave', data));
  Future<void> organizationJobDelete(String organizationId, String id) async {
    await send('organizationJobDelete', {'organization_id': organizationId, 'id': id});
  }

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

  Future<Map<String, dynamic>> linkPreview(String url) async =>
      map(await get('linkPreview', {'url': url}));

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

  Future<List<dynamic>> bookmarks([int folder = 0]) async =>
      list(await get('bookmarks', {'folder': folder}));
  Future<Map<String, dynamic>> bookmarkFolderInfo() async =>
      map(await get('bookmarkFolders'));
  Future<List<dynamic>> bookmarkFolders() async =>
      list((await bookmarkFolderInfo())['items']);
  Future<void> createFolder(String name) async {
    await send('folderCreate', {'name': name});
  }
  Future<void> setFolder(String postId, int folder) async {
    await send('folderSet', {'pid': postId, 'folder': folder});
  }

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


  Future<List<dynamic>> sponsoredAds() async =>
      list(await get('sponsoredAds'));

  Future<void> boostPost({required String postId, required String paymentReceipt}) async {
    if (paymentReceipt.isEmpty) throw const ApiException('د پوسټ د سپانسر لپاره بانکي رسید اړین دی.');
    await send('boostPost', {'pid': postId, 'target_region': 'افغانستان', 'period': 'month', 'payment_receipt': paymentReceipt});
  }

  Future<Map<String, dynamic>> mentionBoostPost({
    required String postId,
    required String organizationId,
  }) async => map(await send('boostPost', {
        'pid': postId,
        'mode': 'mention',
        'organization_id': organizationId,
      }));

  Future<void> submitSponsoredAd({
    required String text,
    required String paymentReceipt,
    String image = '',
    String linkUrl = '',
  }) async {
    if (paymentReceipt.isEmpty) {
      throw const ApiException('د اعلان لپاره د بانکي تادیې رسید اړین دی.');
    }
    await send('submitSponsoredAd', {
      'text': text,
      'payment_receipt': paymentReceipt,
      if (image.isNotEmpty) 'image': image,
      'link_url': linkUrl,
    });
  }


  Future<Map<String, dynamic>> startLiveSession({
    required String type,
    required String title,
    String description = '',
  }) async => map(await send('startLiveSession', {
    'type': type, 'title': title, 'description': description,
  }));

  Future<List<dynamic>> liveSessions() async => list(await get('liveSessions'));

  Future<Map<String, dynamic>> liveSessionDetail(String id) async =>
      map(await get('liveSessionDetail', {'id': id}));

  Future<Map<String, dynamic>> joinLiveSession(
    String id, {bool anonymous = false}
  ) async => map(await send('joinLiveSession', {
    'id': id, 'anonymous': anonymous,
  }));

  Future<Map<String, dynamic>> requestLiveSessionMic(String id) async =>
      map(await send('requestLiveSessionMic', {'id': id}));

  Future<Map<String, dynamic>> setLiveSessionRole(
    String id, String userId, String role,
  ) async => map(await send('setLiveSessionRole', {
    'id': id, 'user_id': userId, 'role': role,
  }));

  Future<void> setLiveSessionMic(String id, bool enabled) async =>
      send('setLiveSessionMic', {'id': id, 'enabled': enabled});

  Future<void> leaveLiveSession(String id) async =>
      send('leaveLiveSession', {'id': id});

  Future<void> endLiveSession(String id) async =>
      send('endLiveSession', {'id': id});

  Future<List<dynamic>> lists() async => list(await get('lists'));

  Future<Map<String, dynamic>> createList({
    required String name,
    String description = '',
    String visibility = 'private',
  }) async => map(await send('listCreate', {
    'name': name, 'description': description, 'visibility': visibility,
  }));

  Future<void> updateList({
    required String id,
    required String name,
    String description = '',
    String visibility = 'private',
  }) async {
    await send('listUpdate', {
      'id': id, 'name': name, 'description': description, 'visibility': visibility,
    });
  }

  Future<void> deleteList(String id) async =>
      send('listDelete', {'id': id});

  Future<void> pinList(String id, bool pinned) async =>
      send('listPin', {'id': id, 'pinned': pinned});

  Future<List<dynamic>> listMembers(String id) async =>
      list(await get('listMembers', {'id': id}));

  Future<void> addListMember(String id, String handle) async =>
      send('listMemberAdd', {'id': id, 'handle': handle});

  Future<void> removeListMember(String id, String memberId) async =>
      send('listMemberRemove', {'id': id, 'member_id': memberId});

  Future<Map<String, dynamic>> listTimeline(String id, {String? cursor}) async =>
      map(await get('listTimeline', {'id': id, 'cursor': cursor}));


  Future<List<dynamic>> communityMembers(String id) async =>
      list(await get('communityMembers', {'id': id}));

  Future<List<dynamic>> communityBannedMembers(String id) async =>
      list(await get('communityBannedMembers', {'id': id}));

  Future<List<dynamic>> communityJoinRequests(String id) async =>
      list(await get('communityJoinRequests', {'id': id}));

  Future<void> setCommunityJoinApproval(String id, bool enabled) async =>
      send('communityJoinApproval', {'id': id, 'enabled': enabled});

  Future<void> updateCommunityRules(String id, String rules) async =>
      send('communityRulesUpdate', {'id': id, 'rules': rules});

  Future<void> setCommunityRole(String id, String userId, String role) async =>
      send('communityRoleSet', {'id': id, 'user_id': userId, 'role': role});

  Future<void> pinCommunityPost(String id, String postId, bool pinned) async =>
      send('communityPinPost', {'id': id, 'post_id': postId, 'pinned': pinned});

  Future<void> deleteCommunityPost(String id, String postId) async =>
      send('communityPostDelete', {'id': id, 'post_id': postId});

  Future<void> banCommunityMember(String id, String userId, {String reason = ''}) async =>
      send('communityMemberBan', {'id': id, 'user_id': userId, 'reason': reason});

  Future<void> unbanCommunityMember(String id, String userId) async =>
      send('communityMemberUnban', {'id': id, 'user_id': userId});

  Future<void> reviewCommunityJoinRequest(String id, String userId, String decision) async =>
      send('communityJoinRequestReview', {'id': id, 'user_id': userId, 'decision': decision});

  Future<void> moderateSpaceMember(String id, String userId, String action) async =>
      send('spaceModerateMember', {'id': id, 'user_id': userId, 'action': action});

  Future<void> spaceReaction(String id, String emoji) async =>
      send('spaceReaction', {'id': id, 'emoji': emoji});

  Future<List<dynamic>> communities({String query = ''}) async =>
      list(await get('communities', {'q': query}));

  Future<Map<String, dynamic>> createCommunity({
    required String name,
    String description = '',
    String rules = '',
    String visibility = 'public',
    String avatar = '',
    String banner = '',
  }) async => map(await send('createCommunity', {
    'name': name, 'description': description, 'rules': rules,
    'visibility': visibility, 'avatar': avatar, 'banner': banner,
  }));

  Future<void> joinCommunity(String id) async =>
      send('joinCommunity', {'id': id});

  Future<void> leaveCommunity(String id) async =>
      send('leaveCommunity', {'id': id});

  Future<Map<String, dynamic>> communityTimeline(String id, {String? cursor}) async =>
      map(await get('communityTimeline', {'id': id, 'cursor': cursor}));

  Future<void> communityPost(String id, String text) async =>
      send('communityPost', {'id': id, 'text': text});

  Future<Map<String, dynamic>> unreadCounts() async =>
      map(await get('unreadCounts'));

  Future<void> markMessagesRead() async {
    await send('markMessagesRead');
  }

  Future<List<dynamic>> groupChats() async => list(await get('groupChats'));

  Future<Map<String, dynamic>> createGroup({
    required String title,
    required List<String> memberIds,
  }) async => map(await send('groupCreate', {
    'title': title,
    'member_ids': memberIds,
  }));

  Future<Map<String, dynamic>> groupThread(String groupId, {int limit = 100}) async =>
      map(await get('groupThread', {'id': groupId, 'limit': limit.toString()}));

  Future<Map<String, dynamic>> groupSend(
    String groupId,
    String text, {
    String? replyToId,
    Map<String, String>? encryptedFor,
  }) async => map(await send('groupSend', {
    'group_id': groupId,
    'text': text,
    if (replyToId != null && replyToId.isNotEmpty) 'reply_to_id': replyToId,
    if (encryptedFor != null) 'encrypted_for': encryptedFor,
  }));

  Future<void> groupAddMember(String groupId, String userId) async =>
      send('groupAddMember', {'group_id': groupId, 'user_id': userId});

  Future<void> groupRemoveMember(String groupId, String userId) async =>
      send('groupRemoveMember', {'group_id': groupId, 'user_id': userId});

  Future<void> groupLeave(String groupId) async =>
      send('groupLeave', {'group_id': groupId});

  Future<void> groupTransferOwnership(String groupId, String userId) async =>
      send('groupTransferOwnership', {'group_id': groupId, 'user_id': userId});

  Future<void> groupRename(String groupId, String title) async =>
      send('groupRename', {'group_id': groupId, 'title': title});

  Future<Map<String, dynamic>> groupReactMessage(String messageId, String emoji) async =>
      map(await send('groupReactMessage', {'message_id': messageId, 'emoji': emoji}));

  Future<void> groupDeleteMessage(String messageId) async =>
      send('groupDeleteMessage', {'message_id': messageId});

  Future<Map<String, dynamic>> groupE2eeStatus(String groupId) async =>
      map(await get('groupE2eeStatus', {'id': groupId}));

  Future<void> groupSetE2ee(String groupId, bool enabled) async =>
      send('groupE2eeSet', {'group_id': groupId, 'enabled': enabled});

  Future<Map<String, dynamic>> saveDmPublicKey(String publicKey) async =>
      map(await send('dmPublicKeySave', {'public_key': publicKey}));

  Future<Map<String, dynamic>> dmE2eeStatus(String userId) async =>
      map(await get('dmE2eeStatus', {'uid': userId}));

  Future<Map<String, dynamic>> setDmE2ee(String userId, bool enabled) async =>
      map(await send('dmE2eeSet', {'uid': userId, 'enabled': enabled}));

  Future<List<dynamic>> chats() async => list(await get('chats'));

  Future<Map<String, dynamic>> thread(String userId, {int? limit}) async =>
      map(await get('thread', {
        'uid': userId,
        if (limit != null) 'limit': limit.toString(),
      }));

  Future<Map<String, dynamic>> accountNotificationPreference(String accountId) async =>
      map(await get('getAccountNotificationPref', {'account_id': accountId}));

  Future<void> setAccountNotificationPreference(
    String accountId,
    String preference,
  ) async {
    await send('setAccountNotificationPref', {
      'account_id': accountId,
      'preference': preference,
    });
  }

  Future<Map<String, dynamic>> schedulePost({
    required String text,
    required List<String> images,
    required DateTime scheduledAt,
    String? replyPolicy,
    String? topic,
    String? locationName,
    List<String>? taggedUserIds,
    Map<String, dynamic>? contentDisclosure,
    List<String>? altText,
  }) async => map(await send('schedulePost', {
    'text': text,
    'images': images,
    'scheduled_at': scheduledAt.millisecondsSinceEpoch,
    if (topic != null && topic.isNotEmpty) 'topic': topic,
    if (replyPolicy != null && replyPolicy.isNotEmpty) 'reply_policy': replyPolicy,
    if (locationName != null && locationName.isNotEmpty) 'location_name': locationName,
    if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
    if (contentDisclosure != null && contentDisclosure.isNotEmpty) 'content_disclosure': contentDisclosure,
    if (altText != null && altText.any((value) => value.trim().isNotEmpty)) 'alt_text': altText,
  }));

  Future<List<dynamic>> scheduledPosts() async =>
      list(map(await get('listScheduledPosts'))['items']);

  Future<void> deleteScheduledPost(String id) async {
    await send('deleteScheduledPost', {'id': id});
  }

  Future<Map<String, dynamic>> dmPinHash() async =>
      map(await get('getDmPinHash'));

  Future<void> setDmPinHash(String hash) async {
    await send('setDmPinHash', {'dm_pin_hash': hash});
  }

  Future<Map<String, dynamic>> sendDmPinResetCode() async =>
      map(await send('sendDmPinResetCode'));

  Future<void> resetDmPinWithCode(String code, String hash) async {
    await send('resetDmPinWithCode', {'code': code, 'dm_pin_hash': hash});
  }

  Future<Map<String, dynamic>> uploadDmAudio(
    String filePath,
    int durationSeconds,
  ) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await csrfToken();
      try {
        final form = FormData.fromMap({
          'duration': durationSeconds,
          'audio': await MultipartFile.fromFile(
            filePath,
            filename: filePath.split('/').last,
          ),
        });
        final response = await _dio.postUri<dynamic>(
          _url('uploadDmAudio'),
          data: form,
          options: Options(headers: {
            'X-Requested-With': 'fetch',
            'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
          }),
        );
        return map(decodeResponse(response.data));
      } on DioException catch (error) {
        final responseBody = decodeResponse(error.response?.data);
        final serverMessage = responseBody is Map
            ? responseBody['error']?.toString() ?? ''
            : '';
        final staleCsrf = error.response?.statusCode == 403 &&
            (serverMessage.contains('امنیت نښه') || serverMessage.contains('CSRF'));
        if (attempt == 0 && staleCsrf) {
          _csrf = null;
          continue;
        }
        if (error.response?.statusCode == 401) _csrf = null;
        throw _error(error);
      }
    }
    throw const ApiException('د امنیت نښه تازه نه شوه؛ بیا هڅه وکړئ.');
  }

  Future<void> sendVoiceMessage(
    String userId,
    String filePath,
    int durationSeconds,
  ) async {
    final audio = await uploadDmAudio(filePath, durationSeconds);
    final audioUrl = str(audio['audio_url']);
    if (audioUrl.isEmpty) throw const ApiException('غږیز فایل په سرور کې ونه ساتل شو.');
    await send('send', {
      'uid': userId,
      'text': '',
      'audio_url': audioUrl,
      'audio_duration': integer(audio['audio_duration']),
    });
  }

  Future<void> sendMessage(String userId, String text, {String? replyToId}) async {
    await send('send', {
      'uid': userId,
      'text': text,
      if (replyToId != null && replyToId.isNotEmpty) 'reply_to_id': replyToId,
    });
  }

  Future<Map<String, dynamic>> reactMessage(String messageId, String emoji) async =>
      map(await send('reactMessage', {'id': messageId, 'emoji': emoji}));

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

  Future<Map<String, dynamic>> accountData(String password) async =>
      map(await send('accountData', {'password': password}));

  Future<Map<String, dynamic>> deactivateAccount(String password) async =>
      map(await send('deactivateAccount', {
        'password': password,
        'confirm': 'DEACTIVATE',
      }));

  Future<void> relevanceFeedback(String postId, bool relevant) async {
    await send('relevanceFeedback', {
      'post_id': postId,
      'relevant': relevant,
    });
  }

  Future<Map<String, dynamic>> updateProfile(
    Map<String, dynamic> values,
  ) async {
    final result = map(await send('update', values));
    clearSwr();
    return result;
  }

  Future<Map<String, dynamic>> updateAccount({
    required String name,
    required String handle,
    String? email,
    bool clearEmail = false,
    String? currentPassword,
  }) async =>
      map(await send('updateAccount', {
        'name': name,
        'handle': handle,
        if (email != null) 'email': email,
        'clear_email': clearEmail,
        if (currentPassword != null && currentPassword.isNotEmpty)
          'current_password': currentPassword,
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


  Future<Map<String, dynamic>> organizationAffiliations() async =>
      map(await get('organizationAffiliations'));

  Future<Map<String, dynamic>> organizationBenefits({String? organizationId}) async =>
      map(await get('orgBenefits', {
        if (organizationId != null && organizationId.trim().isNotEmpty)
          'organization_id': organizationId.trim(),
      }));

  Future<Map<String, dynamic>> organizationHandleRequest({
    required String organizationId,
    required String requestedHandle,
    String note = '',
  }) async => map(await send('orgHandleRequest', {
        'organization_id': organizationId,
        'requested_handle': requestedHandle.trim().replaceFirst(RegExp(r'^@'), ''),
        'note': note,
      }));

  Future<Map<String, dynamic>> organizationImpersonationReport({
    required String organizationId,
    required String targetHandle,
    String note = '',
  }) async => map(await send('orgImpersonationReport', {
        'organization_id': organizationId,
        'target_handle': targetHandle.trim().replaceFirst(RegExp(r'^@'), ''),
        'note': note,
      }));

  Future<Map<String, dynamic>> adminOrganizationBenefitsList() async =>
      map(await get('adminOrgBenefitsList'));

  Future<void> adminOrganizationBenefitsUpdate(Map<String, dynamic> values) async =>
      send('adminOrgBenefitsUpdate', values);

  Future<List<dynamic>> adminOrganizationReReviews() async =>
      list(await get('adminOrganizationReReviews'));

  Future<void> adminOrganizationReReviewAction({
    required String userId,
    required String action,
    String note = '',
  }) async => send('adminOrganizationReReviewAction', {
        'user_id': userId,
        'action': action,
        'note': note,
      });

  Future<List<dynamic>> adminOrganizationImpersonationReports() async =>
      list(await get('adminOrgImpersonationReports'));

  Future<void> adminOrganizationImpersonationAction({
    required String id,
    required String action,
    String note = '',
  }) async => send('adminOrgImpersonationAction', {
        'id': id,
        'action': action,
        'note': note,
      });

  Future<List<dynamic>> adminOrganizationHandleRequests() async =>
      list(await get('adminOrgHandleRequests'));

  Future<void> adminOrganizationHandleAction({
    required String id,
    required String action,
    String note = '',
  }) async => send('adminOrgHandleAction', {
        'id': id,
        'action': action,
        'note': note,
      });

  Future<void> setIdVerificationOptIn(bool enabled) async =>
      send('idVerificationOptIn', {'enabled': enabled});

  Future<Map<String, dynamic>> organizationAffiliationHistory({
    required String organizationId,
    String? userId,
  }) async => map(await get('organizationAffiliationHistory', {
        'organization_id': organizationId,
        if (userId != null && userId.trim().isNotEmpty) 'user_id': userId.trim(),
      }));

  Future<Map<String, dynamic>> organizationInvite({
    required String organizationId,
    required String handle,
    String note = '',
  }) async => map(await send('organizationInvite', {
        'organization_id': organizationId,
        'handle': handle,
        'note': note,
      }));

  Future<void> organizationInviteDecision({
    required String id,
    required String decision,
  }) async => send('organizationInviteDecision', {
        'id': id,
        'decision': decision,
      });

  Future<void> organizationInviteCancel(String id) async =>
      send('organizationInviteCancel', {'id': id});

  Future<void> organizationAffiliateRemove({
    required String organizationId,
    required String userId,
  }) async => send('organizationAffiliateRemove', {
        'organization_id': organizationId,
        'user_id': userId,
      });

  Future<void> organizationLeave() async => send('organizationLeave', {});

  Future<void> organizationMemberRole({
    required String organizationId,
    required String userId,
    required String role,
  }) async => send('organizationMemberRole', {
        'organization_id': organizationId,
        'user_id': userId,
        'role': role,
      });

  Future<Map<String, dynamic>> creatorReadiness() async =>
      map(await get('creatorReadiness'));

  Future<Map<String, dynamic>> creatorDashboard() async =>
      map(await get('creatorDashboard'));

  Future<Map<String, dynamic>> creatorTip({
    required String creatorId, required int amountAfN,
    required String receiptDataUri, String note = '',
  }) async => map(await send('creatorTip', {
    'creator_id': creatorId, 'amount_afn': amountAfN,
    'payment_receipt': receiptDataUri, 'note': note,
  }));

  Future<Map<String, dynamic>> creatorSubscribe({
    required String creatorId, required String plan, required int amountAfN,
    required String receiptDataUri,
  }) async => map(await send('creatorSubscribe', {
    'creator_id': creatorId, 'plan': plan, 'amount_afn': amountAfN,
    'payment_receipt': receiptDataUri,
  }));

  Future<Map<String, dynamic>> creatorPayoutRequest({
    required int amountAfN, required String method, required String destinationDetails,
  }) async => map(await send('creatorPayoutRequest', {
    'amount_afn': amountAfN, 'method': method, 'destination_details': destinationDetails,
  }));

  Future<Map<String, dynamic>> adminCreatorQueue() async =>
      map(await get('adminCreatorQueue'));

  Future<void> reviewCreatorPayment({
    required String type, required String id, required String decision, String note = '',
  }) async => send('creatorPaymentReview', {
    'type': type, 'id': id, 'decision': decision, 'note': note,
  });

  Future<void> reviewCreatorPayout({
    required String id, required String action, String note = '',
  }) async => send('creatorPayoutReview', {
    'id': id, 'action': action, 'note': note,
  });

  Future<dynamic> verificationStatus() => get('verificationStatus');

  Future<Map<String, dynamic>> myAppeal() async => map(await get('myAppeal'));

  Future<void> submitAppeal(
    String text, {
    String? username,
    String? email,
    String? idImage,
  }) async {
    await send('submitAppeal', {
      'text': text,
      if (username != null && username.trim().isNotEmpty)
        'username': username.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (idImage != null && idImage.isNotEmpty) 'id_image': idImage,
    });
  }

  Future<void> requestVerification(
    String name,
    String category,
    String links, {
    String details = '',
    String tier = 'blue',
    String period = 'month',
    String? paymentReceipt,
    String? idImage,
    String? registrationDocument,
    String? authorityDocument,
    String organizationEmail = '',
    String websiteUrl = '',
    String parentOrganizationHandle = '',
    bool idVerificationOptIn = false,
  }) async {
    if (!const {'blue', 'gold', 'gray'}.contains(tier)) {
      throw const ApiException('د تایید نښې کچه ناسم انتخاب شوی.');
    }
    if (tier != 'blue' && (paymentReceipt == null || paymentReceipt.isEmpty)) {
      throw const ApiException('د Gold/Gray تایید لپاره د بانکي تادیې رسید اړین دی.');
    }
    if (tier != 'blue' && (idImage == null || idImage.isEmpty || authorityDocument == null || authorityDocument.isEmpty)) {
      throw const ApiException('د استازي پېژندپاڼه او د صلاحیت سند اړین دي.');
    }
    if ((tier == 'gold' && category == 'organization' ||
            tier == 'gray' && const {'government_organization','multilateral_organization'}.contains(category)) &&
        (registrationDocument == null || registrationDocument.isEmpty)) {
      throw const ApiException('د سازمان د ثبت یا جواز سند اړین دی.');
    }
    if (tier != 'blue' && (organizationEmail.trim().isEmpty || websiteUrl.trim().isEmpty)) {
      throw const ApiException('د سازمان رسمي برېښنالیک او وېبپاڼه ولیکئ.');
    }
    await send('requestVerification', {
      'full_name': name,
      'category': category,
      'proof_links': links,
      'details': details,
      'tier': tier,
      'period': period,
      'organization_email': organizationEmail.trim(),
      'website_url': websiteUrl.trim(),
      'parent_organization_handle': parentOrganizationHandle.trim(),
      'id_verification_opt_in': idVerificationOptIn,
      if (paymentReceipt != null && paymentReceipt.isNotEmpty)
        'payment_receipt': paymentReceipt,
      if (idImage != null && idImage.isNotEmpty) 'id_image': idImage,
      if (registrationDocument != null && registrationDocument.isNotEmpty)
        'registration_document': registrationDocument,
      if (authorityDocument != null && authorityDocument.isNotEmpty)
        'authority_document': authorityDocument,
    });
  }

  /// Admin lists show decided items older than 7 days when this is on.
  bool adminArchived = false;
  /// Topic for the video being published.
  String pendingTopic = '';
  Map<String, String> get _archiveQuery => adminArchived ? {'archived': '1'} : {};

  Future<List<dynamic>> adminReports() async =>
      list(await get('adminReports', _archiveQuery));

  Future<List<dynamic>> adminAppeals() async =>
      list(await get('adminAppeals', _archiveQuery));

  Future<void> adminAppealAction({
    required String id,
    required String action,
    String note = '',
  }) async {
    await send('adminAppealAction', {'id': id, 'action': action, 'note': note});
  }

  Future<List<dynamic>> adminUsers(String query) async =>
      list(await get('adminUsers', {'q': query}));

  Future<List<dynamic>> adminVerifications() async =>
      list(await get('adminVerifications', _archiveQuery));

  Future<List<dynamic>> adminDeletionRequests() async =>
      list(await get('adminDeletionRequests'));

  Future<List<dynamic>> adminSponsoredAds() async =>
      list(await get('adminSponsoredAds', _archiveQuery));

  Future<void> adminDeletionAction({
    required String id,
    required String action,
    String reason = '',
    bool identityConfirmed = false,
  }) async {
    await send('adminDeletionAction', {
      'id': id,
      'action': action,
      'reason': reason,
      'identity_confirmed': identityConfirmed,
    });
  }

  Future<void> adminSponsoredAction({
    required String id,
    required String action,
    String note = '',
  }) async {
    await send('adminSponsoredAction', {
      'id': id,
      'action': action,
      'note': note,
    });
  }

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
    String? tier,
    String? organizationId,
    bool identityConfirmed = false,
  }) async {
    await send('adminUserAction', {
      'id': userId,
      'action': action,
      'reason': reason,
      'days': days,
      if (role != null) 'role': role,
      if (tier != null) 'tier': tier,
      if (organizationId != null) 'organization_id': organizationId,
      if (identityConfirmed) 'identity_confirmed': true,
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

  Future<Uint8List> adminVerificationImage(String requestId) async {
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminVerificationFile', {'id': requestId}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<Uint8List> adminVerificationDocument(
    String requestId, {String type = 'registration'}) async {
    if (!const {'registration', 'authority'}.contains(type)) {
      throw const ApiException('د تایید سند ډول ناسم دی.');
    }
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminVerificationDocument', {'id': requestId, 'type': type}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<void> organizationSponsorBadge({
    required String organizationId, required bool enabled,
  }) async {
    await send('organizationSponsorBadge', {
      'organization_id': organizationId, 'enabled': enabled,
    });
  }

  Future<Uint8List> adminPaymentReceipt(
    String requestId, {
    String type = 'verification',
  }) async {
    if (!const {'verification', 'sponsored', 'creator_tip', 'creator_subscription'}.contains(type)) {
      throw const ApiException('د تادیې رسید ډول ناسم دی.');
    }
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminPaymentReceipt', {'id': requestId, 'type': type}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  String _rawImageUrl(String path) {
    final parsed = Uri.tryParse(path);
    if (parsed != null && parsed.hasScheme) return path;
    final base = Uri.parse(apiBaseUrl);
    return base.resolve(path.startsWith('/') ? path.substring(1) : path).toString();
  }

  String imageUrl(String? path, {int maxWidth = 1080}) {
    if (path == null || path.trim().isEmpty) return '';
    final raw = path.trim();
    final resolved = optimizeNawaCloudinaryUrl(_rawImageUrl(raw), maxWidth: maxWidth);
    final version = _imageVersions[raw];
    if (version == null) return resolved;
    final uri = Uri.tryParse(resolved);
    if (uri == null) return resolved;
    final query = Map<String, String>.from(uri.queryParameters)
      ..['nawa_image_v'] = version.toString();
    return uri.replace(queryParameters: query).toString();
  }

  String avatarUrl(String? path) => imageUrl(path, maxWidth: 200);

  /// Evict the previous URL and give overwritten media a fresh URL immediately.
  Future<void> invalidateProfileImages(Iterable<String?> paths) async {
    final unique = paths
        .whereType<String>()
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet();
    for (final path in unique) {
      final previousUrl = _rawImageUrl(path);
      _imageVersions[path] = DateTime.now().microsecondsSinceEpoch;
      final refreshedUrl = imageUrl(path);
      await Future.wait([
        invalidateDiskCachedImage(previousUrl),
        invalidateDiskCachedImage(refreshedUrl),
      ]);
    }
  }

  String videoUrl(String? path) => resolveVideoUrl(path);

  static String resolveVideoUrl(String? path) {
    final value = path?.trim() ?? '';
    if (value.isEmpty) return '';
    final parsed = Uri.tryParse(value);
    final base = Uri.parse(apiBaseUrl);
    if (parsed != null && parsed.hasScheme) {
      // Some shared hosts return their own HTTP URL behind an HTTPS proxy.
      // Upgrade same-host media URLs so Android does not reject cleartext.
      if (parsed.scheme.toLowerCase() == 'http' &&
          parsed.host.toLowerCase() == base.host.toLowerCase()) {
        return parsed.replace(scheme: 'https').toString();
      }
      return value;
    }
    return base.resolve(value.startsWith('/') ? value.substring(1) : value).toString();
  }

  Future<Map<String, String>> videoHeaders(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return const <String, String>{};
    }
    final base = Uri.tryParse(apiBaseUrl);
    final sameOrigin = base != null &&
        uri.host.toLowerCase() == base.host.toLowerCase() &&
        uri.port == base.port;
    try {
      final cookies = sameOrigin
          ? await _cookies.loadForRequest(uri)
          : const <Cookie>[];
      return {
        'User-Agent': userAgent,
        'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
        // Keep byte-range requests uncompressed for ExoPlayer/AVPlayer.
        'Accept-Encoding': 'identity',
        if (sameOrigin)
          'Referer': base.replace(path: '/', query: null, fragment: null).toString(),
        if (sameOrigin && cookies.isNotEmpty)
          'Cookie': cookies.map((cookie) => '${cookie.name}=${cookie.value}').join('; '),
      };
    } catch (_) {
      return {
        'User-Agent': userAgent,
        'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
        'Accept-Encoding': 'identity',
      };
    }
  }

  Future<File> downloadVideoToCache(String url) async {
    final uri = Uri.parse(url);
    final dir = await getTemporaryDirectory();
    final cacheDir = Directory('${dir.path}/nawa_video_cache');
    await cacheDir.create(recursive: true);
    final key = uri.toString().hashCode.toUnsigned(32).toRadixString(16);
    final ext = uri.path.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4';
    final file = File('${cacheDir.path}/vid_$key.$ext');
    if (await file.exists() && await file.length() > 1024) {
      return file;
    }
    final response = await _dio.getUri<List<int>>(
      uri,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 60),
        headers: {
          'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
          'Accept-Encoding': 'identity',
        },
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.length < 256) {
      throw const ApiException('د ویډیو فایل خالي یا ناسم دی.');
    }
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<File> downloadAudioToCache(String url) async {
    final uri = Uri.parse(url);
    final dir = await getTemporaryDirectory();
    final cacheDir = Directory('${dir.path}/nawa_audio_cache');
    await cacheDir.create(recursive: true);
    final key = uri.toString().hashCode.toUnsigned(32).toRadixString(16);
    final lower = uri.path.toLowerCase();
    final ext = lower.endsWith('.aac')
        ? 'aac'
        : lower.endsWith('.mp3')
            ? 'mp3'
            : lower.endsWith('.ogg')
                ? 'ogg'
                : lower.endsWith('.wav')
                    ? 'wav'
                    : 'm4a';
    final file = File('${cacheDir.path}/aud_$key.$ext');
    if (await file.exists() && await file.length() > 128) {
      return file;
    }
    final response = await _dio.getUri<List<int>>(
      uri,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 45),
        headers: {
          'Accept': 'audio/*,*/*;q=0.8',
          'Accept-Encoding': 'identity',
        },
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.length < 128) {
      throw const ApiException('غږیز فایل خالي یا ناسم دی.');
    }
    final head = utf8.decode(bytes.take(200).toList(), allowMalformed: true).toLowerCase();
    if (head.contains('<html') || head.contains('slowaes.decrypt')) {
      throw const ApiException('سرور غږیز فایل ته مستقیم لاسرسی نه ورکوي.');
    }
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  void close() => _dio.close(force: true);

  String? _serverErrorMessage(dynamic value, [int depth = 0]) {
    if (value == null || depth > 4) return null;
    final decoded = decodeResponse(value);
    if (decoded is String) {
      final message = decoded.trim();
      if (message.isEmpty || message.startsWith('<')) return null;
      return message;
    }
    if (decoded is List) {
      for (final item in decoded) {
        final message = _serverErrorMessage(item, depth + 1);
        if (message != null) return message;
      }
      return null;
    }
    if (decoded is Map) {
      final serverError = decoded['error'];
      if (serverError is Map) {
        for (final key in const ['message', 'detail', 'description', 'reason']) {
          final message = _serverErrorMessage(serverError[key], depth + 1);
          if (message != null) return message;
        }
      }
      for (final key in const ['detail', 'description', 'error_description', 'message', 'reason']) {
        final message = _serverErrorMessage(decoded[key], depth + 1);
        if (message != null) return message;
      }
      if (serverError is String && serverError.trim().isNotEmpty) {
        return serverError.trim();
      }
      final nested = _serverErrorMessage(serverError, depth + 1);
      if (nested != null) return nested;
      final errors = _serverErrorMessage(decoded['errors'], depth + 1);
      if (errors != null) return errors;
    }
    return null;
  }

  ApiException _error(DioException error) {
    final status = error.response?.statusCode;
    final body = decodeResponse(error.response?.data);
    final serverMessage = _serverErrorMessage(body);
    if (serverMessage != null) {
      return ApiException(serverMessage, statusCode: status);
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
      if (RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(token)) {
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


String? _solveInfinityFreeTestCookie(String html) {
  final matches = RegExp(
    r'toNumbers\("([0-9a-fA-F]{32})"\)',
  ).allMatches(html).toList();
  if (matches.length < 3) return null;
  final key = _hexToBytes(matches[0].group(1)!);
  final iv = _hexToBytes(matches[1].group(1)!);
  final cipher = _hexToBytes(matches[2].group(1)!);
  return _aes128CbcDecryptHex(cipher, key, iv);
}

List<int> _hexToBytes(String hex) => [
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
];

String _aes128CbcDecryptHex(List<int> cipher, List<int> key, List<int> iv) {
  const sbox = <int>[
    0x63,0x7c,0x77,0x7b,0xf2,0x6b,0x6f,0xc5,0x30,0x01,0x67,0x2b,0xfe,0xd7,0xab,0x76,
    0xca,0x82,0xc9,0x7d,0xfa,0x59,0x47,0xf0,0xad,0xd4,0xa2,0xaf,0x9c,0xa4,0x72,0xc0,
    0xb7,0xfd,0x93,0x26,0x36,0x3f,0xf7,0xcc,0x34,0xa5,0xe5,0xf1,0x71,0xd8,0x31,0x15,
    0x04,0xc7,0x23,0xc3,0x18,0x96,0x05,0x9a,0x07,0x12,0x80,0xe2,0xeb,0x27,0xb2,0x75,
    0x09,0x83,0x2c,0x1a,0x1b,0x6e,0x5a,0xa0,0x52,0x3b,0xd6,0xb3,0x29,0xe3,0x2f,0x84,
    0x53,0xd1,0x00,0xed,0x20,0xfc,0xb1,0x5b,0x6a,0xcb,0xbe,0x39,0x4a,0x4c,0x58,0xcf,
    0xd0,0xef,0xaa,0xfb,0x43,0x4d,0x33,0x85,0x45,0xf9,0x02,0x7f,0x50,0x3c,0x9f,0xa8,
    0x51,0xa3,0x40,0x8f,0x92,0x9d,0x38,0xf5,0xbc,0xb6,0xda,0x21,0x10,0xff,0xf3,0xd2,
    0xcd,0x0c,0x13,0xec,0x5f,0x97,0x44,0x17,0xc4,0xa7,0x7e,0x3d,0x64,0x5d,0x19,0x73,
    0x60,0x81,0x4f,0xdc,0x22,0x2a,0x90,0x88,0x46,0xee,0xb8,0x14,0xde,0x5e,0x0b,0xdb,
    0xe0,0x32,0x3a,0x0a,0x49,0x06,0x24,0x5c,0xc2,0xd3,0xac,0x62,0x91,0x95,0xe4,0x79,
    0xe7,0xc8,0x37,0x6d,0x8d,0xd5,0x4e,0xa9,0x6c,0x56,0xf4,0xea,0x65,0x7a,0xae,0x08,
    0xba,0x78,0x25,0x2e,0x1c,0xa6,0xb4,0xc6,0xe8,0xdd,0x74,0x1f,0x4b,0xbd,0x8b,0x8a,
    0x70,0x3e,0xb5,0x66,0x48,0x03,0xf6,0x0e,0x61,0x35,0x57,0xb9,0x86,0xc1,0x1d,0x9e,
    0xe1,0xf8,0x98,0x11,0x69,0xd9,0x8e,0x94,0x9b,0x1e,0x87,0xe9,0xce,0x55,0x28,0xdf,
    0x8c,0xa1,0x89,0x0d,0xbf,0xe6,0x42,0x68,0x41,0x99,0x2d,0x0f,0xb0,0x54,0xbb,0x16,
  ];
  final invSbox = List<int>.filled(256, 0);
  for (var i = 0; i < 256; i++) {
    invSbox[sbox[i]] = i;
  }
  int gmul(int a, int b) {
    var p = 0;
    for (var i = 0; i < 8; i++) {
      if ((b & 1) != 0) p ^= a;
      final hi = a & 0x80;
      a = (a << 1) & 0xff;
      if (hi != 0) a ^= 0x1b;
      b >>= 1;
    }
    return p;
  }
  const rcon = [0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1b, 0x36];
  final w = List<int>.from(key);
  for (var i = 4; i < 44; i++) {
    var t = w.sublist((i - 1) * 4, i * 4);
    if (i % 4 == 0) {
      t = [sbox[t[1]] ^ rcon[i ~/ 4 - 1], sbox[t[2]], sbox[t[3]], sbox[t[0]]];
    }
    for (var j = 0; j < 4; j++) {
      w.add(w[(i - 4) * 4 + j] ^ t[j]);
    }
  }
  final s = List<int>.from(cipher);
  for (var j = 0; j < 16; j++) {
    s[j] ^= w[160 + j];
  }
  for (var r = 9; r > 0; r--) {
    final t1 = s[13]; s[13] = s[9]; s[9] = s[5]; s[5] = s[1]; s[1] = t1;
    var t2 = s[2]; s[2] = s[10]; s[10] = t2;
    t2 = s[6]; s[6] = s[14]; s[14] = t2;
    final t3 = s[3]; s[3] = s[7]; s[7] = s[11]; s[11] = s[15]; s[15] = t3;
    for (var j = 0; j < 16; j++) {
      s[j] = invSbox[s[j]] ^ w[r * 16 + j];
    }
    for (var c = 0; c < 4; c++) {
      final i = c * 4;
      final a0 = s[i], a1 = s[i + 1], a2 = s[i + 2], a3 = s[i + 3];
      s[i] = gmul(a0, 14) ^ gmul(a1, 11) ^ gmul(a2, 13) ^ gmul(a3, 9);
      s[i + 1] = gmul(a0, 9) ^ gmul(a1, 14) ^ gmul(a2, 11) ^ gmul(a3, 13);
      s[i + 2] = gmul(a0, 13) ^ gmul(a1, 9) ^ gmul(a2, 14) ^ gmul(a3, 11);
      s[i + 3] = gmul(a0, 11) ^ gmul(a1, 13) ^ gmul(a2, 9) ^ gmul(a3, 14);
    }
  }
  final t1 = s[13]; s[13] = s[9]; s[9] = s[5]; s[5] = s[1]; s[1] = t1;
  var t2 = s[2]; s[2] = s[10]; s[10] = t2;
  t2 = s[6]; s[6] = s[14]; s[14] = t2;
  final t3 = s[3]; s[3] = s[7]; s[7] = s[11]; s[11] = s[15]; s[15] = t3;
  final out = StringBuffer();
  for (var j = 0; j < 16; j++) {
    final plainByte = invSbox[s[j]] ^ w[j] ^ iv[j];
    out.write(plainByte.toRadixString(16).padLeft(2, '0'));
  }
  return out.toString();
}
, caseSensitive: false).firstMatch(raw);
  if (match == null) return raw;
  final isVideo = (match.group(2) ?? '').toLowerCase() == 'video';
  final limit = maxWidth.clamp(1, isVideo ? 720 : 1600);
  final segments = (match.group(3) ?? '').split('/');
  bool isTransformSegment(String part) => RegExp(r'^(c_|w_|h_|q_|f_|dpr_|g_|ar_|b_|e_|fl_|vc_|ac_|du_|br_|sp_|fps_|so_|eo_|af_|cs_|dn_|l_|t_|r_|a_|z_)', caseSensitive: false).hasMatch(part);
  var count=0;while(count<segments.length&&isTransformSegment(segments[count])){count++;}
  if(count==0){segments.insert(0,'c_limit,w_$limit,q_auto:eco,f_auto');}
  else{
    final tokens=segments.first.split(',');
    var quality=false,format=false,hasWidth=false,hasCrop=false;
    for(var i=0;i<tokens.length;i++){
      final token=tokens[i];
      if(RegExp(r'^q_',caseSensitive:false).hasMatch(token))quality=true;
      if(RegExp(r'^f_auto
final Map<String, _GuardedActionRequest> _guardedActionRequests = <String, _GuardedActionRequest>{};

String? _guardedActionKey(String route, dynamic body) {
  final data = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
  String value(List<String> keys) {
    for (final key in keys) {
      final item = data[key];
      if (item != null && '$item'.isNotEmpty) return '$item';
    }
    return '';
  }
  String? action;
  switch (route) {
    case 'react':
      final kind = value(['kind']);
      if (kind == 'like' || kind == 'rt' || kind == 'bm') action = kind;
      break;
    case 'follow': action = 'follow'; break;
    case 'boostPost': action = 'boost-post'; break;
    case 'adminVerificationAction': action = 'admin-verification'; break;
    case 'adminSponsoredAction': action = 'admin-sponsored'; break;
    default:
      if (route.toLowerCase().contains('bookmark')) action = 'bm';
  }
  if (action == null) return null;
  final id = value(['pid', 'post_id', 'id', 'request_id']);
  final actionValue = value(['action', 'mode']);
  return '$action:$id:$actionValue';
}

class RasanayApi {
  static const String userAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';
  static const String forcedUpdateFallbackUrl =
      'https://nawaaf.com/apk';
  static void Function(Map<String, dynamic> update)? onForcedUpdateRequired;

  static Map<String, String> appClientHeaders(String buildNumber) => {
        'X-Nawa-Client': 'android',
        'X-Nawa-App-Version': buildNumber,
      };

  static Map<String, dynamic>? forcedUpdatePayload(
    int? statusCode,
    dynamic responseBody,
  ) {
    final decoded = decodeResponse(responseBody);
    final isForcedUpdate = statusCode == 426 ||
        (decoded is Map && decoded['code']?.toString() == 'APP_UPDATE_REQUIRED');
    if (!isForcedUpdate) return null;
    final payload = map(decoded);
    payload['code'] = 'APP_UPDATE_REQUIRED';
    final downloadUrl = str(payload['apk_download_url']).trim();
    payload['apk_download_url'] =
        downloadUrl.isEmpty ? forcedUpdateFallbackUrl : downloadUrl;
    return payload;
  }

  RasanayApi._(this._dio, this._cookies, this.accountKey);

  final Dio _dio;
  final PersistCookieJar _cookies;
  final String accountKey;
  String? _csrf;
  final Map<String, int> _imageVersions = <String, int>{};

  static Future<RasanayApi> create({String accountKey = 'default'}) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final dir = await getApplicationSupportDirectory();
    final safeKey = accountKey.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    final cookiePath = safeKey == 'default'
        ? '${dir.path}/rasanay-session-cookies'
        : '${dir.path}/rasanay-session-cookies-$safeKey';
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
      headers: {
        'Accept': 'application/json',
        'X-Requested-With': 'fetch',
        'User-Agent': userAgent,
        'Accept-Encoding': 'gzip',
        ...appClientHeaders(packageInfo.buildNumber),
      },
      responseType: ResponseType.plain,
    ));
    dio.interceptors.add(CookieManager(jar));
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) async {
          final body = response.data;
          final opts = response.requestOptions;
          if (body is String &&
              body.contains('slowAES.decrypt(') &&
              opts.extra['_if_retried'] != true) {
            final cookieValue = _solveInfinityFreeTestCookie(body);
            if (cookieValue != null) {
              await jar.saveFromResponse(opts.uri, [
                Cookie('__test', cookieValue)..path = '/',
              ]);
              opts.extra['_if_retried'] = true;
              try {
                final retried = await dio.fetch<dynamic>(opts);
                return handler.resolve(retried);
              } on DioException catch (err) {
                return handler.reject(err);
              }
            }
          }
          return handler.next(response);
        },
        onError: (error, handler) {
          final update = forcedUpdatePayload(
            error.response?.statusCode,
            error.response?.data,
          );
          if (update != null) {
            try {
              onForcedUpdateRequired?.call(update);
            } catch (_) {
              // UI notification must never replace the original HTTP error.
            }
          }
          handler.next(error);
        },
      ),
    );
    return RasanayApi._(dio, jar, safeKey);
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

  /// In-memory stale-while-revalidate store; cleared when the account changes.
  final Map<String, dynamic> swr = {};

  int swrEpoch = 0;
  String? _owner;
  void clearSwr() {
    swr.clear();
    swrEpoch++;
  }

  /// Remember posts seen in lists so detail/profile pages can paint at once.
  void _seed(dynamic v) {
    if (v is Map) {
      for (final x in v.values) {
        if (x is List) _seed(x);
      }
    } else if (v is List) {
      for (final e in v) {
        if (e is Map && e['id'] != null && e['user'] is Map) {
          swr['seed:${e['id']}'] = e;
          swr['user:${e['user']['h']}'] = e['user'];
        }
      }
    }
  }

  Future<dynamic> get(String route, [Map<String, dynamic>? query]) async {
    try {
      final response = await _dio.getUri<dynamic>(_url(route, query));
      final result = decodeResponse(response.data);
      if (route == 'session') {
        final id = result is Map ? '${result['id']}' : '';
        if (_owner != null && _owner != id) clearSwr();
        _owner = id;
      }
      _seed(result);
      return result;
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<Map<String, dynamic>> _post(String route, [Map<String, dynamic>? body]) async =>
      map(await send(route, body));

  Future<dynamic> send(String route, [dynamic body]) {
    final key = _guardedActionKey(route, body);
    if (key == null) return _sendUnGuarded(route, body);
    final now = DateTime.now().millisecondsSinceEpoch;
    final previous = _guardedActionRequests[key];
    if (previous != null && now - previous.at < 350) return previous.future;
    final future = _sendUnGuarded(route, body);
    final entry = _GuardedActionRequest(now, future);
    _guardedActionRequests[key] = entry;
    _guardedActionRequests.removeWhere((_, request) => now - request.at > 5000);
    return future;
  }

  Future<dynamic> _sendUnGuarded(String route, [dynamic body]) async {
    if (RegExp('login|logout|switch|account|signup|block|mute', caseSensitive: false)
        .hasMatch(route)) {
      clearSwr();
    }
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
            'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
            if (body is! FormData) 'Content-Type': 'application/json',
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
  Future<Map<String, dynamic>> googleConfig() async =>
      map(await get('googleConfig'));
  Future<dynamic> googleAuth(
    String idToken, {
    String code = '',
    String birthDate = '',
    bool termsAccepted = false,
  }) => send('google_auth', {
    'id_token': idToken,
    if (code.isNotEmpty) 'code': code,
    if (birthDate.isNotEmpty) 'dob': birthDate,
    'terms_accepted': termsAccepted,
  });
  Future<RasanayApi> copySessionToAccount(String handle) async {
    final target = await RasanayApi.create(accountKey: handle);
    try {
      final uri = _url('session');
      final sessionCookies = await _cookies.loadForRequest(uri);
      if (sessionCookies.isEmpty) {
        throw const ApiException('د ګوګل ناسته خوندي نه شوه؛ بیا ننوتل وازمویئ.');
      }
      await target._cookies.saveFromResponse(uri, sessionCookies);
      target._csrf = _csrf;
      return target;
    } catch (_) {
      target.close();
      rethrow;
    }
  }
  Future<dynamic> login(String handle, String password, [String code = '']) =>
      send('login', {'h': handle, 'pw': password, 'code': code});

  Future<bool> twoFactor() async => map(await get('get2fa'))['enabled'] == true;
  Future<void> setTwoFactor(bool enabled, String password) async {
    await send('set2fa', {'enabled': enabled, 'password': password});
  }

  Future<dynamic> sendSignupCode({
    required String name,
    required String handle,
    required String email,
    required String password,
    required bool termsAccepted,
    required String birthDate,
  }) =>
      send('sendSignupCode', {
        'n': name,
        'h': handle,
        'email': email,
        'pw': password,
        'dob': birthDate,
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

  Future<void> savePushToken(String token, {String platform = 'android'}) async {
    final clean = token.trim();
    if (clean.isEmpty) return;
    await send('savePushToken', {'token': clean, 'platform': platform});
  }

  Future<void> removePushToken([String? token]) async {
    await send('removePushToken', {
      if (token != null && token.trim().isNotEmpty) 'token': token.trim(),
    });
  }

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
    List<String>? topics,
    String? topic,
    bool includeMuted = false,
  }) async =>
      map(await get('feedPage', {
        'tab': tab,
        'cursor': cursor,
        if (topic != null) 'topic': topic,
        if (includeMuted) 'include_muted': '1',
        if (topics != null && topics.isNotEmpty) 'topics': topics.join(','),
      }));

  Future<Map<String, dynamic>> feedNew({
    required String tab,
    required int since,
  }) async =>
      map(await get('feed_new', {'tab': tab, 'since': since}));

  Future<Map<String, dynamic>> notificationPoll({
    int afterNotificationId = 0,
    int afterMessageId = 0,
  }) async => map(await get('notificationPoll', {
    'after_notification_id': afterNotificationId,
    'after_message_id': afterMessageId,
  }));

  Future<Map<String, dynamic>> reels() async =>
      map(await get('reels'));

  Future<Map<String, dynamic>> uploadVideo(String filePath, String text, {String replyPolicy = 'everyone', int? durationSeconds, List<String>? taggedUserIds, bool aiGenerated = false, void Function(int sent, int total)? onProgress, CancelToken? cancelToken}) async {
    try {
      final sign = await _post('videoUploadSign', <String, dynamic>{});
      if (sign['configured'] == true && sign['cloud_name'] != null) {
        final cloudName = sign['cloud_name'].toString();
        final form = FormData.fromMap({
          'file': await MultipartFile.fromFile(filePath, filename: filePath.split('/').last),
          'api_key': sign['api_key'].toString(),
          'timestamp': sign['timestamp'].toString(),
          'folder': sign['folder'].toString(),
          'public_id': sign['public_id'].toString(),
          'signature': sign['signature'].toString(),
        });
        final cldRes = await Dio().post<dynamic>(
          'https://api.cloudinary.com/v1_1/$cloudName/video/upload',
          data: form,
          cancelToken: cancelToken,
          onSendProgress: onProgress,
          options: Options(sendTimeout: const Duration(minutes: 5), receiveTimeout: const Duration(minutes: 5)),
        );
        final cldMap = map(decodeResponse(cldRes.data));
        final secureUrl = (cldMap['secure_url'] ?? '').toString();
        if (secureUrl.isNotEmpty) {
          return await _post('postVideoUrl', <String, dynamic>{
            'video_url': secureUrl,
            'text': text,
            'reply_policy': replyPolicy,
            if (aiGenerated) 'content_disclosure': {'ai_generated': true},
            'duration': durationSeconds ?? ((cldMap['duration'] is num) ? (cldMap['duration'] as num).round() : 0),
            if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
          });
        }
      } else if (sign['max_bytes'] is num) {
        final maxB = (sign['max_bytes'] as num).toInt();
        final fileLen = await File(filePath).length();
        if (maxB > 0 && fileLen > maxB) {
          throw ApiException('ویډیو تر ${maxB ~/ (1024 * 1024)} MB لویه ده (د سرور حد).');
        }
      }
    } on ApiException {
      rethrow;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
    } catch (_) {
      // Fall back to standard PHP upload if direct Cloudinary signing fails
    }
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await csrfToken();
      try {
        final form = FormData.fromMap({
          'text': text,
          'reply_policy': replyPolicy,
          'ai_generated': aiGenerated ? '1' : '0',
          if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': jsonEncode(taggedUserIds),
          'video': await MultipartFile.fromFile(
            filePath,
            filename: filePath.split('/').last,
          ),
        });
        final response = await _dio.postUri<dynamic>(
          _url('uploadVideo'),
          data: form,
          cancelToken: cancelToken,
          onSendProgress: onProgress,
          options: Options(
            sendTimeout: const Duration(minutes: 3),
            receiveTimeout: const Duration(minutes: 3),
            headers: {
              'X-Requested-With': 'fetch',
              'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
            },
          ),
        );
        return map(decodeResponse(response.data));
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
        if (error.response?.statusCode == 401) _csrf = null;
        throw _error(error);
      }
    }
    throw const ApiException('د امنیت نښه تازه نه شوه؛ بیا هڅه وکړئ.');
  }

  Future<Map<String, dynamic>> appUpdateInfo() async =>
      map(await get('appUpdateInfo'));

  Future<Map<String, dynamic>> adminAppUpdate() async =>
      map(await get('adminAppUpdate'));

  Future<void> saveAdminAppUpdate(Map<String, dynamic> settings) async {
    await send('adminAppUpdateSave', settings);
  }

  Future<Map<String, dynamic>> createPost(
    String text,
    List<String> images, {
    String? replyPolicy,
    String? topic,
    String? locationName,
    List<String>? taggedUserIds,
    Map<String, dynamic>? contentDisclosure,
    List<String>? altText,
    List<String>? pollOptions,
    int pollDurationSeconds = 86400,
  }) async =>
      map(await send('post', {
        'text': text,
        if (topic != null && topic.isNotEmpty) 'topic': topic,
        'images': images,
        if (replyPolicy != null && replyPolicy.isNotEmpty) 'reply_policy': replyPolicy,
        if (locationName != null && locationName.isNotEmpty) 'location_name': locationName,
        if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
        if (contentDisclosure != null && contentDisclosure.isNotEmpty) 'content_disclosure': contentDisclosure,
        if (altText != null && altText.any((value) => value.trim().isNotEmpty)) 'alt_text': altText,
        if (pollOptions != null && pollOptions.isNotEmpty) 'poll_options': pollOptions,
        if (pollOptions != null && pollOptions.isNotEmpty) 'poll_duration': pollDurationSeconds,
      }));

  Future<Map<String, dynamic>> votePoll(String postId, String optionId) async =>
      map(await send('pollVote', {'post_id': postId, 'option_id': optionId}));

  Future<Map<String, dynamic>> pollResults(String postId) async =>
      map(await get('pollResults', {'id': postId}));

  Future<Map<String, dynamic>> react(String postId, String kind) async =>
      map(await send('react', {'pid': postId, 'kind': kind}));

  Future<Map<String, dynamic>> mushairaChains({String? cursor}) async =>
      map(await get('mushairaChains', {if (cursor != null) 'cursor': cursor}));
  Future<Map<String, dynamic>> mushairaChain(String id) async =>
      map(await get('mushairaChain', {'id': id}));
  Future<Map<String, dynamic>> mushairaCreate({
    required String title, required String language, required String line,
  }) async => map(await send('mushairaCreate', {
        'title': title, 'language': language, 'line': line,
      }));
  Future<Map<String, dynamic>> mushairaAppend(String chainId, String text) async =>
      map(await send('mushairaAppend', {'chain_id': chainId, 'text': text}));
  Future<Map<String, dynamic>> mushairaLike(String lineId) async =>
      map(await send('mushairaLike', {'line_id': lineId}));

  Future<Map<String, dynamic>> todayPackPreview() async =>
      map(await get('todayPackPreview'));
  Future<Map<String, dynamic>> todayPackDownload() async =>
      map(await get('todayPackDownload'));
  Future<Map<String, dynamic>> offlineActionsSync(
    List<Map<String, dynamic>> actions,
  ) async => map(await send('offlineActionsSync', {'actions': actions}));
  Future<Map<String, dynamic>> pocketCandidates({String source = 'public'}) async =>
      map(await get('pocketCandidates', {'source': source}));
  Future<Map<String, dynamic>> pocketExport(
    List<String> ids, {String source = 'public'}
  ) async => map(await send('pocketExport', {'ids': ids, 'source': source}));

  Future<Map<String, dynamic>> solvedLibrary({
    String query = '', String category = 'all', String status = 'all', String? cursor,
  }) async => map(await get('solvedLibrary', {
        if (query.isNotEmpty) 'q': query,
        if (category != 'all') 'category': category,
        if (status != 'all') 'status': status,
        if (cursor != null) 'cursor': cursor,
      }));
  Future<Map<String, dynamic>> solvedQuestion(String postId) async =>
      map(await get('solvedQuestion', {'post_id': postId}));
  Future<Map<String, dynamic>> questionCreate({
    required String title, required String body, required String category,
  }) async => map(await send('questionCreate', {
        'title': title, 'body': body, 'category': category,
      }));
  Future<Map<String, dynamic>> questionSolve(String postId, String commentId) async =>
      map(await send('questionSolve', {'post_id': postId, 'comment_id': commentId}));
  Future<Map<String, dynamic>> questionReport(
    String postId, {String reason = 'other', String note = ''}
  ) async => map(await send('questionReport', {
        'post_id': postId, 'reason': reason, 'note': note,
      }));


  Future<Map<String, String>> appFonts() async {
    final res = map(await get('appFonts'));
    final raw = map(res['fonts']);
    return raw.map((k, v) => MapEntry(k, (v ?? '').toString()));
  }

  Future<Map<String, String>> adminSaveAppFont(String lang, String fontFamily) async {
    final res = map(await send('adminSaveAppFont', {'lang': lang, 'font_family': fontFamily}));
    final raw = map(res['fonts']);
    return raw.map((k, v) => MapEntry(k, (v ?? '').toString()));
  }

  Future<Map<String, dynamic>?> exploreAd() async {
    final res = map(await get('exploreAd'));
    final ad = res['ad'];
    return ad is Map ? Map<String, dynamic>.from(ad) : null;
  }

  Future<List<dynamic>> adminExploreAds() async =>
      list(map(await get('adminExploreAds'))['items']);

  Future<Map<String, dynamic>> adminSaveExploreAd(
    Map<String, dynamic> fields, {
    String? imagePath,
    String? videoPath,
    void Function(int sent, int total)? onProgress,
  }) async {
    final hasImg = imagePath != null && imagePath.trim().isNotEmpty;
    final hasVid = videoPath != null && videoPath.trim().isNotEmpty;
    final payload = Map<String, dynamic>.from(fields);
    if (hasVid) {
      final ext = videoPath.split('.').last.toLowerCase();
      if (!const ['mp4', 'mov', 'webm', 'm4v'].contains(ext)) {
        throw const ApiException('د اعلان ویډیو باید MP4، MOV، WEBM یا M4V وي.');
      }
      final byteLength = await File(videoPath).length();
      // Video files are sent directly to the signed Cloudinary endpoint below.
      // Never send a video file through InfinityFree PHP multipart uploads,
      // especially above the shared-host 8 MB request limit.
      final signed = map(await get('adminExploreAdVideoUploadSign'));
      final maxBytes = signed['max_bytes'] is num
          ? (signed['max_bytes'] as num).toInt()
          : 50 * 1024 * 1024;
      if (byteLength < 1 || byteLength > maxBytes) {
        final maxMb = (maxBytes / (1024 * 1024)).floor();
        throw ApiException('د اعلان ویډیو تر ' + maxMb.toString() +
            ' MB کوچنۍ وټاکئ، یا د ویډیو لینک وکاروئ.');
      }
      final cloudName = (signed['cloud_name'] ?? '').toString().trim();
      final apiKey = (signed['api_key'] ?? '').toString().trim();
      final folder = (signed['folder'] ?? '').toString().trim();
      final publicId = (signed['public_id'] ?? '').toString().trim();
      final signature = (signed['signature'] ?? '').toString().trim();
      final timestamp = (signed['timestamp'] ?? '').toString().trim();
      if (cloudName.isEmpty ||
          apiKey.isEmpty ||
          folder != 'afghan_rasanay_ads' ||
          !RegExp(r'^video_[a-f0-9]{24}$').hasMatch(publicId) ||
          signature.isEmpty ||
          timestamp.isEmpty) {
        throw const ApiException('د اعلان خوندي اپلوډ لاسلیک ناسم دی؛ بیا هڅه وکړئ.');
      }

      final uploadDio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(minutes: 4),
        receiveTimeout: const Duration(minutes: 3),
        responseType: ResponseType.json,
        headers: const {'Accept': 'application/json'},
      ));
      try {
        final upload = FormData.fromMap({
          'file': await MultipartFile.fromFile(
            videoPath,
            filename: videoPath.split('/').last,
          ),
          'api_key': apiKey,
          'timestamp': timestamp,
          'folder': folder,
          'public_id': publicId,
          'signature': signature,
        });
        final response = await uploadDio.post<dynamic>(
          'https://api.cloudinary.com/v1_1/$cloudName/video/upload',
          data: upload,
          onSendProgress: onProgress,
        );
        final uploaded = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        final secureUrl = (uploaded['secure_url'] ?? '').toString().trim();
        final uri = Uri.tryParse(secureUrl);
        final pathParts = uri?.pathSegments ?? const <String>[];
        var folderIndex = 3;
        if (pathParts.length > 3 && RegExp(r'^v[0-9]+$').hasMatch(pathParts[3])) {
          folderIndex = 4;
        }
        if (uri == null ||
            uri.scheme != 'https' ||
            uri.host.toLowerCase() != 'res.cloudinary.com' ||
            pathParts.length <= folderIndex + 1 ||
            pathParts[0] != cloudName ||
            pathParts[1] != 'video' ||
            pathParts[2] != 'upload' ||
            pathParts[folderIndex] != folder ||
            pathParts[folderIndex + 1].split('.').first != publicId) {
          throw const ApiException('Cloudinary د اعلان خوندي ویډیو URL بېرته ورنه کړ.');
        }
        payload['video_url'] = secureUrl;
        onProgress?.call(byteLength, byteLength);
      } on DioException catch (error) {
        var detail = _serverErrorMessage(error.response?.data) ?? '';
        if (detail.trim().isEmpty) {
          if (error.response?.statusCode == 413) {
            detail = 'Cloudinary د فایل د اندازې حد رد کړ (HTTP 413).';
          } else if (error.response?.statusCode == 415) {
            detail = 'Cloudinary د ویډیو بڼه نه مني (HTTP 415).';
          } else if (error.type == DioExceptionType.sendTimeout ||
              error.type == DioExceptionType.receiveTimeout) {
            detail = 'د Cloudinary اپلوډ وخت پای ته ورسېد؛ اړیکه وګورئ او بیا هڅه وکړئ.';
          } else if (error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout) {
            detail = 'Cloudinary ته اړیکه جوړه نه شوه؛ انټرنېټ وګورئ.';
          } else {
            detail = error.message ?? 'Cloudinary د ویډیو اپلوډ ناکام کړ.';
          }
        }
        throw ApiException('د اعلان ویډیو اپلوډ ناکام شو: ' + detail,
            statusCode: error.response?.statusCode);
      } finally {
        uploadDio.close(force: true);
      }
    }
    if (hasImg) {
      final form = FormData.fromMap({
        ...payload,
        'image': await MultipartFile.fromFile(
          imagePath,
          filename: imagePath.split('/').last,
        ),
      });
      return map(await send('adminSaveExploreAd', form));
    }
    return map(await send('adminSaveExploreAd', payload));
  }

  Future<void> adminDeleteExploreAd(int id) async {
    await send('adminDeleteExploreAd', {'id': id});
  }

  Future<Map<String, dynamic>> reactComment(String commentId, String kind) async =>
      map(await send('reactComment', {'id': commentId, 'kind': kind}));

  Future<List<dynamic>> postHistory(String postId) async =>
      (map(await get('postHistory', {'pid': postId}))['items'] as List?) ?? const [];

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

  Future<Map<String, dynamic>> comment(
    String postId,
    String text, {
    String? parentId,
    String? img,
  }) async =>
      map(await send('comment', {
        'pid': postId,
        'text': text,
        if (parentId != null) 'parent_id': parentId,
        if (img != null && img.isNotEmpty) 'img': img,
      }));

  Future<void> deleteComment(String id) async {
    await send('deleteComment', {'id': id});
  }

  Future<Map<String, dynamic>> profile(String handle) async =>
      map(await get('profile', {'h': handle}));

  Future<Map<String, dynamic>> profileTab(
    String handle,
    String tab, {
    String? cursor,
  }) async =>
      map(await get('profileTab', {
        'h': handle,
        'tab': tab,
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      }));


  Future<Map<String, dynamic>> mutedWords() async =>
      map(await get('mutedWords'));
  Future<void> saveMutedWords(List<String> words) async {
    await send('saveMutedWords', {'words': words});
  }
  Future<Map<String, dynamic>> starterPacks() async =>
      map(await get('starterPacks'));
  Future<Map<String, dynamic>> followStarterPack(String packId) async =>
      map(await send('followStarterPack', {'pack_id': packId}));
  Future<void> hideReply(String id) async {
    await send('hideReply', {'id': id});
  }
  Future<Map<String, dynamic>> revealReply(String id) async =>
      map(await get('revealReply', {'id': id}));
  Future<Map<String, dynamic>> organizationJobs(String organizationId) async =>
      map(await get('organizationJobs', {'organization_id': organizationId}));
  Future<Map<String, dynamic>> organizationJobSave(Map<String, dynamic> data) async =>
      map(await send('organizationJobSave', data));
  Future<void> organizationJobDelete(String organizationId, String id) async {
    await send('organizationJobDelete', {'organization_id': organizationId, 'id': id});
  }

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

  Future<Map<String, dynamic>> linkPreview(String url) async =>
      map(await get('linkPreview', {'url': url}));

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

  Future<List<dynamic>> bookmarks([int folder = 0]) async =>
      list(await get('bookmarks', {'folder': folder}));
  Future<Map<String, dynamic>> bookmarkFolderInfo() async =>
      map(await get('bookmarkFolders'));
  Future<List<dynamic>> bookmarkFolders() async =>
      list((await bookmarkFolderInfo())['items']);
  Future<void> createFolder(String name) async {
    await send('folderCreate', {'name': name});
  }
  Future<void> setFolder(String postId, int folder) async {
    await send('folderSet', {'pid': postId, 'folder': folder});
  }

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


  Future<List<dynamic>> sponsoredAds() async =>
      list(await get('sponsoredAds'));

  Future<void> boostPost({required String postId, required String paymentReceipt}) async {
    if (paymentReceipt.isEmpty) throw const ApiException('د پوسټ د سپانسر لپاره بانکي رسید اړین دی.');
    await send('boostPost', {'pid': postId, 'target_region': 'افغانستان', 'period': 'month', 'payment_receipt': paymentReceipt});
  }

  Future<Map<String, dynamic>> mentionBoostPost({
    required String postId,
    required String organizationId,
  }) async => map(await send('boostPost', {
        'pid': postId,
        'mode': 'mention',
        'organization_id': organizationId,
      }));

  Future<void> submitSponsoredAd({
    required String text,
    required String paymentReceipt,
    String image = '',
    String linkUrl = '',
  }) async {
    if (paymentReceipt.isEmpty) {
      throw const ApiException('د اعلان لپاره د بانکي تادیې رسید اړین دی.');
    }
    await send('submitSponsoredAd', {
      'text': text,
      'payment_receipt': paymentReceipt,
      if (image.isNotEmpty) 'image': image,
      'link_url': linkUrl,
    });
  }


  Future<Map<String, dynamic>> startLiveSession({
    required String type,
    required String title,
    String description = '',
  }) async => map(await send('startLiveSession', {
    'type': type, 'title': title, 'description': description,
  }));

  Future<List<dynamic>> liveSessions() async => list(await get('liveSessions'));

  Future<Map<String, dynamic>> liveSessionDetail(String id) async =>
      map(await get('liveSessionDetail', {'id': id}));

  Future<Map<String, dynamic>> joinLiveSession(
    String id, {bool anonymous = false}
  ) async => map(await send('joinLiveSession', {
    'id': id, 'anonymous': anonymous,
  }));

  Future<Map<String, dynamic>> requestLiveSessionMic(String id) async =>
      map(await send('requestLiveSessionMic', {'id': id}));

  Future<Map<String, dynamic>> setLiveSessionRole(
    String id, String userId, String role,
  ) async => map(await send('setLiveSessionRole', {
    'id': id, 'user_id': userId, 'role': role,
  }));

  Future<void> setLiveSessionMic(String id, bool enabled) async =>
      send('setLiveSessionMic', {'id': id, 'enabled': enabled});

  Future<void> leaveLiveSession(String id) async =>
      send('leaveLiveSession', {'id': id});

  Future<void> endLiveSession(String id) async =>
      send('endLiveSession', {'id': id});

  Future<List<dynamic>> lists() async => list(await get('lists'));

  Future<Map<String, dynamic>> createList({
    required String name,
    String description = '',
    String visibility = 'private',
  }) async => map(await send('listCreate', {
    'name': name, 'description': description, 'visibility': visibility,
  }));

  Future<void> updateList({
    required String id,
    required String name,
    String description = '',
    String visibility = 'private',
  }) async {
    await send('listUpdate', {
      'id': id, 'name': name, 'description': description, 'visibility': visibility,
    });
  }

  Future<void> deleteList(String id) async =>
      send('listDelete', {'id': id});

  Future<void> pinList(String id, bool pinned) async =>
      send('listPin', {'id': id, 'pinned': pinned});

  Future<List<dynamic>> listMembers(String id) async =>
      list(await get('listMembers', {'id': id}));

  Future<void> addListMember(String id, String handle) async =>
      send('listMemberAdd', {'id': id, 'handle': handle});

  Future<void> removeListMember(String id, String memberId) async =>
      send('listMemberRemove', {'id': id, 'member_id': memberId});

  Future<Map<String, dynamic>> listTimeline(String id, {String? cursor}) async =>
      map(await get('listTimeline', {'id': id, 'cursor': cursor}));


  Future<List<dynamic>> communityMembers(String id) async =>
      list(await get('communityMembers', {'id': id}));

  Future<List<dynamic>> communityBannedMembers(String id) async =>
      list(await get('communityBannedMembers', {'id': id}));

  Future<List<dynamic>> communityJoinRequests(String id) async =>
      list(await get('communityJoinRequests', {'id': id}));

  Future<void> setCommunityJoinApproval(String id, bool enabled) async =>
      send('communityJoinApproval', {'id': id, 'enabled': enabled});

  Future<void> updateCommunityRules(String id, String rules) async =>
      send('communityRulesUpdate', {'id': id, 'rules': rules});

  Future<void> setCommunityRole(String id, String userId, String role) async =>
      send('communityRoleSet', {'id': id, 'user_id': userId, 'role': role});

  Future<void> pinCommunityPost(String id, String postId, bool pinned) async =>
      send('communityPinPost', {'id': id, 'post_id': postId, 'pinned': pinned});

  Future<void> deleteCommunityPost(String id, String postId) async =>
      send('communityPostDelete', {'id': id, 'post_id': postId});

  Future<void> banCommunityMember(String id, String userId, {String reason = ''}) async =>
      send('communityMemberBan', {'id': id, 'user_id': userId, 'reason': reason});

  Future<void> unbanCommunityMember(String id, String userId) async =>
      send('communityMemberUnban', {'id': id, 'user_id': userId});

  Future<void> reviewCommunityJoinRequest(String id, String userId, String decision) async =>
      send('communityJoinRequestReview', {'id': id, 'user_id': userId, 'decision': decision});

  Future<void> moderateSpaceMember(String id, String userId, String action) async =>
      send('spaceModerateMember', {'id': id, 'user_id': userId, 'action': action});

  Future<void> spaceReaction(String id, String emoji) async =>
      send('spaceReaction', {'id': id, 'emoji': emoji});

  Future<List<dynamic>> communities({String query = ''}) async =>
      list(await get('communities', {'q': query}));

  Future<Map<String, dynamic>> createCommunity({
    required String name,
    String description = '',
    String rules = '',
    String visibility = 'public',
    String avatar = '',
    String banner = '',
  }) async => map(await send('createCommunity', {
    'name': name, 'description': description, 'rules': rules,
    'visibility': visibility, 'avatar': avatar, 'banner': banner,
  }));

  Future<void> joinCommunity(String id) async =>
      send('joinCommunity', {'id': id});

  Future<void> leaveCommunity(String id) async =>
      send('leaveCommunity', {'id': id});

  Future<Map<String, dynamic>> communityTimeline(String id, {String? cursor}) async =>
      map(await get('communityTimeline', {'id': id, 'cursor': cursor}));

  Future<void> communityPost(String id, String text) async =>
      send('communityPost', {'id': id, 'text': text});

  Future<Map<String, dynamic>> unreadCounts() async =>
      map(await get('unreadCounts'));

  Future<void> markMessagesRead() async {
    await send('markMessagesRead');
  }

  Future<List<dynamic>> groupChats() async => list(await get('groupChats'));

  Future<Map<String, dynamic>> createGroup({
    required String title,
    required List<String> memberIds,
  }) async => map(await send('groupCreate', {
    'title': title,
    'member_ids': memberIds,
  }));

  Future<Map<String, dynamic>> groupThread(String groupId, {int limit = 100}) async =>
      map(await get('groupThread', {'id': groupId, 'limit': limit.toString()}));

  Future<Map<String, dynamic>> groupSend(
    String groupId,
    String text, {
    String? replyToId,
    Map<String, String>? encryptedFor,
  }) async => map(await send('groupSend', {
    'group_id': groupId,
    'text': text,
    if (replyToId != null && replyToId.isNotEmpty) 'reply_to_id': replyToId,
    if (encryptedFor != null) 'encrypted_for': encryptedFor,
  }));

  Future<void> groupAddMember(String groupId, String userId) async =>
      send('groupAddMember', {'group_id': groupId, 'user_id': userId});

  Future<void> groupRemoveMember(String groupId, String userId) async =>
      send('groupRemoveMember', {'group_id': groupId, 'user_id': userId});

  Future<void> groupLeave(String groupId) async =>
      send('groupLeave', {'group_id': groupId});

  Future<void> groupTransferOwnership(String groupId, String userId) async =>
      send('groupTransferOwnership', {'group_id': groupId, 'user_id': userId});

  Future<void> groupRename(String groupId, String title) async =>
      send('groupRename', {'group_id': groupId, 'title': title});

  Future<Map<String, dynamic>> groupReactMessage(String messageId, String emoji) async =>
      map(await send('groupReactMessage', {'message_id': messageId, 'emoji': emoji}));

  Future<void> groupDeleteMessage(String messageId) async =>
      send('groupDeleteMessage', {'message_id': messageId});

  Future<Map<String, dynamic>> groupE2eeStatus(String groupId) async =>
      map(await get('groupE2eeStatus', {'id': groupId}));

  Future<void> groupSetE2ee(String groupId, bool enabled) async =>
      send('groupE2eeSet', {'group_id': groupId, 'enabled': enabled});

  Future<Map<String, dynamic>> saveDmPublicKey(String publicKey) async =>
      map(await send('dmPublicKeySave', {'public_key': publicKey}));

  Future<Map<String, dynamic>> dmE2eeStatus(String userId) async =>
      map(await get('dmE2eeStatus', {'uid': userId}));

  Future<Map<String, dynamic>> setDmE2ee(String userId, bool enabled) async =>
      map(await send('dmE2eeSet', {'uid': userId, 'enabled': enabled}));

  Future<List<dynamic>> chats() async => list(await get('chats'));

  Future<Map<String, dynamic>> thread(String userId, {int? limit}) async =>
      map(await get('thread', {
        'uid': userId,
        if (limit != null) 'limit': limit.toString(),
      }));

  Future<Map<String, dynamic>> accountNotificationPreference(String accountId) async =>
      map(await get('getAccountNotificationPref', {'account_id': accountId}));

  Future<void> setAccountNotificationPreference(
    String accountId,
    String preference,
  ) async {
    await send('setAccountNotificationPref', {
      'account_id': accountId,
      'preference': preference,
    });
  }

  Future<Map<String, dynamic>> schedulePost({
    required String text,
    required List<String> images,
    required DateTime scheduledAt,
    String? replyPolicy,
    String? topic,
    String? locationName,
    List<String>? taggedUserIds,
    Map<String, dynamic>? contentDisclosure,
    List<String>? altText,
  }) async => map(await send('schedulePost', {
    'text': text,
    'images': images,
    'scheduled_at': scheduledAt.millisecondsSinceEpoch,
    if (topic != null && topic.isNotEmpty) 'topic': topic,
    if (replyPolicy != null && replyPolicy.isNotEmpty) 'reply_policy': replyPolicy,
    if (locationName != null && locationName.isNotEmpty) 'location_name': locationName,
    if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
    if (contentDisclosure != null && contentDisclosure.isNotEmpty) 'content_disclosure': contentDisclosure,
    if (altText != null && altText.any((value) => value.trim().isNotEmpty)) 'alt_text': altText,
  }));

  Future<List<dynamic>> scheduledPosts() async =>
      list(map(await get('listScheduledPosts'))['items']);

  Future<void> deleteScheduledPost(String id) async {
    await send('deleteScheduledPost', {'id': id});
  }

  Future<Map<String, dynamic>> dmPinHash() async =>
      map(await get('getDmPinHash'));

  Future<void> setDmPinHash(String hash) async {
    await send('setDmPinHash', {'dm_pin_hash': hash});
  }

  Future<Map<String, dynamic>> sendDmPinResetCode() async =>
      map(await send('sendDmPinResetCode'));

  Future<void> resetDmPinWithCode(String code, String hash) async {
    await send('resetDmPinWithCode', {'code': code, 'dm_pin_hash': hash});
  }

  Future<Map<String, dynamic>> uploadDmAudio(
    String filePath,
    int durationSeconds,
  ) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await csrfToken();
      try {
        final form = FormData.fromMap({
          'duration': durationSeconds,
          'audio': await MultipartFile.fromFile(
            filePath,
            filename: filePath.split('/').last,
          ),
        });
        final response = await _dio.postUri<dynamic>(
          _url('uploadDmAudio'),
          data: form,
          options: Options(headers: {
            'X-Requested-With': 'fetch',
            'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
          }),
        );
        return map(decodeResponse(response.data));
      } on DioException catch (error) {
        final responseBody = decodeResponse(error.response?.data);
        final serverMessage = responseBody is Map
            ? responseBody['error']?.toString() ?? ''
            : '';
        final staleCsrf = error.response?.statusCode == 403 &&
            (serverMessage.contains('امنیت نښه') || serverMessage.contains('CSRF'));
        if (attempt == 0 && staleCsrf) {
          _csrf = null;
          continue;
        }
        if (error.response?.statusCode == 401) _csrf = null;
        throw _error(error);
      }
    }
    throw const ApiException('د امنیت نښه تازه نه شوه؛ بیا هڅه وکړئ.');
  }

  Future<void> sendVoiceMessage(
    String userId,
    String filePath,
    int durationSeconds,
  ) async {
    final audio = await uploadDmAudio(filePath, durationSeconds);
    final audioUrl = str(audio['audio_url']);
    if (audioUrl.isEmpty) throw const ApiException('غږیز فایل په سرور کې ونه ساتل شو.');
    await send('send', {
      'uid': userId,
      'text': '',
      'audio_url': audioUrl,
      'audio_duration': integer(audio['audio_duration']),
    });
  }

  Future<void> sendMessage(String userId, String text, {String? replyToId}) async {
    await send('send', {
      'uid': userId,
      'text': text,
      if (replyToId != null && replyToId.isNotEmpty) 'reply_to_id': replyToId,
    });
  }

  Future<Map<String, dynamic>> reactMessage(String messageId, String emoji) async =>
      map(await send('reactMessage', {'id': messageId, 'emoji': emoji}));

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

  Future<Map<String, dynamic>> accountData(String password) async =>
      map(await send('accountData', {'password': password}));

  Future<Map<String, dynamic>> deactivateAccount(String password) async =>
      map(await send('deactivateAccount', {
        'password': password,
        'confirm': 'DEACTIVATE',
      }));

  Future<void> relevanceFeedback(String postId, bool relevant) async {
    await send('relevanceFeedback', {
      'post_id': postId,
      'relevant': relevant,
    });
  }

  Future<Map<String, dynamic>> updateProfile(
    Map<String, dynamic> values,
  ) async {
    final result = map(await send('update', values));
    clearSwr();
    return result;
  }

  Future<Map<String, dynamic>> updateAccount({
    required String name,
    required String handle,
    String? email,
    bool clearEmail = false,
    String? currentPassword,
  }) async =>
      map(await send('updateAccount', {
        'name': name,
        'handle': handle,
        if (email != null) 'email': email,
        'clear_email': clearEmail,
        if (currentPassword != null && currentPassword.isNotEmpty)
          'current_password': currentPassword,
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


  Future<Map<String, dynamic>> organizationAffiliations() async =>
      map(await get('organizationAffiliations'));

  Future<Map<String, dynamic>> organizationBenefits({String? organizationId}) async =>
      map(await get('orgBenefits', {
        if (organizationId != null && organizationId.trim().isNotEmpty)
          'organization_id': organizationId.trim(),
      }));

  Future<Map<String, dynamic>> organizationHandleRequest({
    required String organizationId,
    required String requestedHandle,
    String note = '',
  }) async => map(await send('orgHandleRequest', {
        'organization_id': organizationId,
        'requested_handle': requestedHandle.trim().replaceFirst(RegExp(r'^@'), ''),
        'note': note,
      }));

  Future<Map<String, dynamic>> organizationImpersonationReport({
    required String organizationId,
    required String targetHandle,
    String note = '',
  }) async => map(await send('orgImpersonationReport', {
        'organization_id': organizationId,
        'target_handle': targetHandle.trim().replaceFirst(RegExp(r'^@'), ''),
        'note': note,
      }));

  Future<Map<String, dynamic>> adminOrganizationBenefitsList() async =>
      map(await get('adminOrgBenefitsList'));

  Future<void> adminOrganizationBenefitsUpdate(Map<String, dynamic> values) async =>
      send('adminOrgBenefitsUpdate', values);

  Future<List<dynamic>> adminOrganizationReReviews() async =>
      list(await get('adminOrganizationReReviews'));

  Future<void> adminOrganizationReReviewAction({
    required String userId,
    required String action,
    String note = '',
  }) async => send('adminOrganizationReReviewAction', {
        'user_id': userId,
        'action': action,
        'note': note,
      });

  Future<List<dynamic>> adminOrganizationImpersonationReports() async =>
      list(await get('adminOrgImpersonationReports'));

  Future<void> adminOrganizationImpersonationAction({
    required String id,
    required String action,
    String note = '',
  }) async => send('adminOrgImpersonationAction', {
        'id': id,
        'action': action,
        'note': note,
      });

  Future<List<dynamic>> adminOrganizationHandleRequests() async =>
      list(await get('adminOrgHandleRequests'));

  Future<void> adminOrganizationHandleAction({
    required String id,
    required String action,
    String note = '',
  }) async => send('adminOrgHandleAction', {
        'id': id,
        'action': action,
        'note': note,
      });

  Future<void> setIdVerificationOptIn(bool enabled) async =>
      send('idVerificationOptIn', {'enabled': enabled});

  Future<Map<String, dynamic>> organizationAffiliationHistory({
    required String organizationId,
    String? userId,
  }) async => map(await get('organizationAffiliationHistory', {
        'organization_id': organizationId,
        if (userId != null && userId.trim().isNotEmpty) 'user_id': userId.trim(),
      }));

  Future<Map<String, dynamic>> organizationInvite({
    required String organizationId,
    required String handle,
    String note = '',
  }) async => map(await send('organizationInvite', {
        'organization_id': organizationId,
        'handle': handle,
        'note': note,
      }));

  Future<void> organizationInviteDecision({
    required String id,
    required String decision,
  }) async => send('organizationInviteDecision', {
        'id': id,
        'decision': decision,
      });

  Future<void> organizationInviteCancel(String id) async =>
      send('organizationInviteCancel', {'id': id});

  Future<void> organizationAffiliateRemove({
    required String organizationId,
    required String userId,
  }) async => send('organizationAffiliateRemove', {
        'organization_id': organizationId,
        'user_id': userId,
      });

  Future<void> organizationLeave() async => send('organizationLeave', {});

  Future<void> organizationMemberRole({
    required String organizationId,
    required String userId,
    required String role,
  }) async => send('organizationMemberRole', {
        'organization_id': organizationId,
        'user_id': userId,
        'role': role,
      });

  Future<Map<String, dynamic>> creatorReadiness() async =>
      map(await get('creatorReadiness'));

  Future<Map<String, dynamic>> creatorDashboard() async =>
      map(await get('creatorDashboard'));

  Future<Map<String, dynamic>> creatorTip({
    required String creatorId, required int amountAfN,
    required String receiptDataUri, String note = '',
  }) async => map(await send('creatorTip', {
    'creator_id': creatorId, 'amount_afn': amountAfN,
    'payment_receipt': receiptDataUri, 'note': note,
  }));

  Future<Map<String, dynamic>> creatorSubscribe({
    required String creatorId, required String plan, required int amountAfN,
    required String receiptDataUri,
  }) async => map(await send('creatorSubscribe', {
    'creator_id': creatorId, 'plan': plan, 'amount_afn': amountAfN,
    'payment_receipt': receiptDataUri,
  }));

  Future<Map<String, dynamic>> creatorPayoutRequest({
    required int amountAfN, required String method, required String destinationDetails,
  }) async => map(await send('creatorPayoutRequest', {
    'amount_afn': amountAfN, 'method': method, 'destination_details': destinationDetails,
  }));

  Future<Map<String, dynamic>> adminCreatorQueue() async =>
      map(await get('adminCreatorQueue'));

  Future<void> reviewCreatorPayment({
    required String type, required String id, required String decision, String note = '',
  }) async => send('creatorPaymentReview', {
    'type': type, 'id': id, 'decision': decision, 'note': note,
  });

  Future<void> reviewCreatorPayout({
    required String id, required String action, String note = '',
  }) async => send('creatorPayoutReview', {
    'id': id, 'action': action, 'note': note,
  });

  Future<dynamic> verificationStatus() => get('verificationStatus');

  Future<Map<String, dynamic>> myAppeal() async => map(await get('myAppeal'));

  Future<void> submitAppeal(
    String text, {
    String? username,
    String? email,
    String? idImage,
  }) async {
    await send('submitAppeal', {
      'text': text,
      if (username != null && username.trim().isNotEmpty)
        'username': username.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (idImage != null && idImage.isNotEmpty) 'id_image': idImage,
    });
  }

  Future<void> requestVerification(
    String name,
    String category,
    String links, {
    String details = '',
    String tier = 'blue',
    String period = 'month',
    String? paymentReceipt,
    String? idImage,
    String? registrationDocument,
    String? authorityDocument,
    String organizationEmail = '',
    String websiteUrl = '',
    String parentOrganizationHandle = '',
    bool idVerificationOptIn = false,
  }) async {
    if (!const {'blue', 'gold', 'gray'}.contains(tier)) {
      throw const ApiException('د تایید نښې کچه ناسم انتخاب شوی.');
    }
    if (tier != 'blue' && (paymentReceipt == null || paymentReceipt.isEmpty)) {
      throw const ApiException('د Gold/Gray تایید لپاره د بانکي تادیې رسید اړین دی.');
    }
    if (tier != 'blue' && (idImage == null || idImage.isEmpty || authorityDocument == null || authorityDocument.isEmpty)) {
      throw const ApiException('د استازي پېژندپاڼه او د صلاحیت سند اړین دي.');
    }
    if ((tier == 'gold' && category == 'organization' ||
            tier == 'gray' && const {'government_organization','multilateral_organization'}.contains(category)) &&
        (registrationDocument == null || registrationDocument.isEmpty)) {
      throw const ApiException('د سازمان د ثبت یا جواز سند اړین دی.');
    }
    if (tier != 'blue' && (organizationEmail.trim().isEmpty || websiteUrl.trim().isEmpty)) {
      throw const ApiException('د سازمان رسمي برېښنالیک او وېبپاڼه ولیکئ.');
    }
    await send('requestVerification', {
      'full_name': name,
      'category': category,
      'proof_links': links,
      'details': details,
      'tier': tier,
      'period': period,
      'organization_email': organizationEmail.trim(),
      'website_url': websiteUrl.trim(),
      'parent_organization_handle': parentOrganizationHandle.trim(),
      'id_verification_opt_in': idVerificationOptIn,
      if (paymentReceipt != null && paymentReceipt.isNotEmpty)
        'payment_receipt': paymentReceipt,
      if (idImage != null && idImage.isNotEmpty) 'id_image': idImage,
      if (registrationDocument != null && registrationDocument.isNotEmpty)
        'registration_document': registrationDocument,
      if (authorityDocument != null && authorityDocument.isNotEmpty)
        'authority_document': authorityDocument,
    });
  }

  /// Admin lists show decided items older than 7 days when this is on.
  bool adminArchived = false;
  /// Topic for the video being published.
  String pendingTopic = '';
  Map<String, String> get _archiveQuery => adminArchived ? {'archived': '1'} : {};

  Future<List<dynamic>> adminReports() async =>
      list(await get('adminReports', _archiveQuery));

  Future<List<dynamic>> adminAppeals() async =>
      list(await get('adminAppeals', _archiveQuery));

  Future<void> adminAppealAction({
    required String id,
    required String action,
    String note = '',
  }) async {
    await send('adminAppealAction', {'id': id, 'action': action, 'note': note});
  }

  Future<List<dynamic>> adminUsers(String query) async =>
      list(await get('adminUsers', {'q': query}));

  Future<List<dynamic>> adminVerifications() async =>
      list(await get('adminVerifications', _archiveQuery));

  Future<List<dynamic>> adminDeletionRequests() async =>
      list(await get('adminDeletionRequests'));

  Future<List<dynamic>> adminSponsoredAds() async =>
      list(await get('adminSponsoredAds', _archiveQuery));

  Future<void> adminDeletionAction({
    required String id,
    required String action,
    String reason = '',
    bool identityConfirmed = false,
  }) async {
    await send('adminDeletionAction', {
      'id': id,
      'action': action,
      'reason': reason,
      'identity_confirmed': identityConfirmed,
    });
  }

  Future<void> adminSponsoredAction({
    required String id,
    required String action,
    String note = '',
  }) async {
    await send('adminSponsoredAction', {
      'id': id,
      'action': action,
      'note': note,
    });
  }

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
    String? tier,
    String? organizationId,
    bool identityConfirmed = false,
  }) async {
    await send('adminUserAction', {
      'id': userId,
      'action': action,
      'reason': reason,
      'days': days,
      if (role != null) 'role': role,
      if (tier != null) 'tier': tier,
      if (organizationId != null) 'organization_id': organizationId,
      if (identityConfirmed) 'identity_confirmed': true,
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

  Future<Uint8List> adminVerificationImage(String requestId) async {
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminVerificationFile', {'id': requestId}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<Uint8List> adminVerificationDocument(
    String requestId, {String type = 'registration'}) async {
    if (!const {'registration', 'authority'}.contains(type)) {
      throw const ApiException('د تایید سند ډول ناسم دی.');
    }
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminVerificationDocument', {'id': requestId, 'type': type}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<void> organizationSponsorBadge({
    required String organizationId, required bool enabled,
  }) async {
    await send('organizationSponsorBadge', {
      'organization_id': organizationId, 'enabled': enabled,
    });
  }

  Future<Uint8List> adminPaymentReceipt(
    String requestId, {
    String type = 'verification',
  }) async {
    if (!const {'verification', 'sponsored', 'creator_tip', 'creator_subscription'}.contains(type)) {
      throw const ApiException('د تادیې رسید ډول ناسم دی.');
    }
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminPaymentReceipt', {'id': requestId, 'type': type}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  String _rawImageUrl(String path) {
    final parsed = Uri.tryParse(path);
    if (parsed != null && parsed.hasScheme) return path;
    final base = Uri.parse(apiBaseUrl);
    return base.resolve(path.startsWith('/') ? path.substring(1) : path).toString();
  }

  String imageUrl(String? path) {
    if (path == null || path.trim().isEmpty) return '';
    final raw = path.trim();
    final resolved = _rawImageUrl(raw);
    final version = _imageVersions[raw];
    if (version == null) return resolved;
    final uri = Uri.tryParse(resolved);
    if (uri == null) return resolved;
    final query = Map<String, String>.from(uri.queryParameters)
      ..['nawa_image_v'] = version.toString();
    return uri.replace(queryParameters: query).toString();
  }

  /// Evict the previous URL and give overwritten media a fresh URL immediately.
  Future<void> invalidateProfileImages(Iterable<String?> paths) async {
    final unique = paths
        .whereType<String>()
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet();
    for (final path in unique) {
      final previousUrl = _rawImageUrl(path);
      _imageVersions[path] = DateTime.now().microsecondsSinceEpoch;
      final refreshedUrl = imageUrl(path);
      await Future.wait([
        invalidateDiskCachedImage(previousUrl),
        invalidateDiskCachedImage(refreshedUrl),
      ]);
    }
  }

  String videoUrl(String? path) => resolveVideoUrl(path);

  static String resolveVideoUrl(String? path) {
    final value = path?.trim() ?? '';
    if (value.isEmpty) return '';
    final parsed = Uri.tryParse(value);
    final base = Uri.parse(apiBaseUrl);
    if (parsed != null && parsed.hasScheme) {
      // Some shared hosts return their own HTTP URL behind an HTTPS proxy.
      // Upgrade same-host media URLs so Android does not reject cleartext.
      if (parsed.scheme.toLowerCase() == 'http' &&
          parsed.host.toLowerCase() == base.host.toLowerCase()) {
        return parsed.replace(scheme: 'https').toString();
      }
      return value;
    }
    return base.resolve(value.startsWith('/') ? value.substring(1) : value).toString();
  }

  Future<Map<String, String>> videoHeaders(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return const <String, String>{};
    }
    final base = Uri.tryParse(apiBaseUrl);
    final sameOrigin = base != null &&
        uri.host.toLowerCase() == base.host.toLowerCase() &&
        uri.port == base.port;
    try {
      final cookies = sameOrigin
          ? await _cookies.loadForRequest(uri)
          : const <Cookie>[];
      return {
        'User-Agent': userAgent,
        'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
        // Keep byte-range requests uncompressed for ExoPlayer/AVPlayer.
        'Accept-Encoding': 'identity',
        if (sameOrigin)
          'Referer': base.replace(path: '/', query: null, fragment: null).toString(),
        if (sameOrigin && cookies.isNotEmpty)
          'Cookie': cookies.map((cookie) => '${cookie.name}=${cookie.value}').join('; '),
      };
    } catch (_) {
      return {
        'User-Agent': userAgent,
        'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
        'Accept-Encoding': 'identity',
      };
    }
  }

  Future<File> downloadVideoToCache(String url) async {
    final uri = Uri.parse(url);
    final dir = await getTemporaryDirectory();
    final cacheDir = Directory('${dir.path}/nawa_video_cache');
    await cacheDir.create(recursive: true);
    final key = uri.toString().hashCode.toUnsigned(32).toRadixString(16);
    final ext = uri.path.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4';
    final file = File('${cacheDir.path}/vid_$key.$ext');
    if (await file.exists() && await file.length() > 1024) {
      return file;
    }
    final response = await _dio.getUri<List<int>>(
      uri,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 60),
        headers: {
          'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
          'Accept-Encoding': 'identity',
        },
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.length < 256) {
      throw const ApiException('د ویډیو فایل خالي یا ناسم دی.');
    }
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<File> downloadAudioToCache(String url) async {
    final uri = Uri.parse(url);
    final dir = await getTemporaryDirectory();
    final cacheDir = Directory('${dir.path}/nawa_audio_cache');
    await cacheDir.create(recursive: true);
    final key = uri.toString().hashCode.toUnsigned(32).toRadixString(16);
    final lower = uri.path.toLowerCase();
    final ext = lower.endsWith('.aac')
        ? 'aac'
        : lower.endsWith('.mp3')
            ? 'mp3'
            : lower.endsWith('.ogg')
                ? 'ogg'
                : lower.endsWith('.wav')
                    ? 'wav'
                    : 'm4a';
    final file = File('${cacheDir.path}/aud_$key.$ext');
    if (await file.exists() && await file.length() > 128) {
      return file;
    }
    final response = await _dio.getUri<List<int>>(
      uri,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 45),
        headers: {
          'Accept': 'audio/*,*/*;q=0.8',
          'Accept-Encoding': 'identity',
        },
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.length < 128) {
      throw const ApiException('غږیز فایل خالي یا ناسم دی.');
    }
    final head = utf8.decode(bytes.take(200).toList(), allowMalformed: true).toLowerCase();
    if (head.contains('<html') || head.contains('slowaes.decrypt')) {
      throw const ApiException('سرور غږیز فایل ته مستقیم لاسرسی نه ورکوي.');
    }
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  void close() => _dio.close(force: true);

  String? _serverErrorMessage(dynamic value, [int depth = 0]) {
    if (value == null || depth > 4) return null;
    final decoded = decodeResponse(value);
    if (decoded is String) {
      final message = decoded.trim();
      if (message.isEmpty || message.startsWith('<')) return null;
      return message;
    }
    if (decoded is List) {
      for (final item in decoded) {
        final message = _serverErrorMessage(item, depth + 1);
        if (message != null) return message;
      }
      return null;
    }
    if (decoded is Map) {
      final serverError = decoded['error'];
      if (serverError is Map) {
        for (final key in const ['message', 'detail', 'description', 'reason']) {
          final message = _serverErrorMessage(serverError[key], depth + 1);
          if (message != null) return message;
        }
      }
      for (final key in const ['detail', 'description', 'error_description', 'message', 'reason']) {
        final message = _serverErrorMessage(decoded[key], depth + 1);
        if (message != null) return message;
      }
      if (serverError is String && serverError.trim().isNotEmpty) {
        return serverError.trim();
      }
      final nested = _serverErrorMessage(serverError, depth + 1);
      if (nested != null) return nested;
      final errors = _serverErrorMessage(decoded['errors'], depth + 1);
      if (errors != null) return errors;
    }
    return null;
  }

  ApiException _error(DioException error) {
    final status = error.response?.statusCode;
    final body = decodeResponse(error.response?.data);
    final serverMessage = _serverErrorMessage(body);
    if (serverMessage != null) {
      return ApiException(serverMessage, statusCode: status);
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
      if (RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(token)) {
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


String? _solveInfinityFreeTestCookie(String html) {
  final matches = RegExp(
    r'toNumbers\("([0-9a-fA-F]{32})"\)',
  ).allMatches(html).toList();
  if (matches.length < 3) return null;
  final key = _hexToBytes(matches[0].group(1)!);
  final iv = _hexToBytes(matches[1].group(1)!);
  final cipher = _hexToBytes(matches[2].group(1)!);
  return _aes128CbcDecryptHex(cipher, key, iv);
}

List<int> _hexToBytes(String hex) => [
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
];

String _aes128CbcDecryptHex(List<int> cipher, List<int> key, List<int> iv) {
  const sbox = <int>[
    0x63,0x7c,0x77,0x7b,0xf2,0x6b,0x6f,0xc5,0x30,0x01,0x67,0x2b,0xfe,0xd7,0xab,0x76,
    0xca,0x82,0xc9,0x7d,0xfa,0x59,0x47,0xf0,0xad,0xd4,0xa2,0xaf,0x9c,0xa4,0x72,0xc0,
    0xb7,0xfd,0x93,0x26,0x36,0x3f,0xf7,0xcc,0x34,0xa5,0xe5,0xf1,0x71,0xd8,0x31,0x15,
    0x04,0xc7,0x23,0xc3,0x18,0x96,0x05,0x9a,0x07,0x12,0x80,0xe2,0xeb,0x27,0xb2,0x75,
    0x09,0x83,0x2c,0x1a,0x1b,0x6e,0x5a,0xa0,0x52,0x3b,0xd6,0xb3,0x29,0xe3,0x2f,0x84,
    0x53,0xd1,0x00,0xed,0x20,0xfc,0xb1,0x5b,0x6a,0xcb,0xbe,0x39,0x4a,0x4c,0x58,0xcf,
    0xd0,0xef,0xaa,0xfb,0x43,0x4d,0x33,0x85,0x45,0xf9,0x02,0x7f,0x50,0x3c,0x9f,0xa8,
    0x51,0xa3,0x40,0x8f,0x92,0x9d,0x38,0xf5,0xbc,0xb6,0xda,0x21,0x10,0xff,0xf3,0xd2,
    0xcd,0x0c,0x13,0xec,0x5f,0x97,0x44,0x17,0xc4,0xa7,0x7e,0x3d,0x64,0x5d,0x19,0x73,
    0x60,0x81,0x4f,0xdc,0x22,0x2a,0x90,0x88,0x46,0xee,0xb8,0x14,0xde,0x5e,0x0b,0xdb,
    0xe0,0x32,0x3a,0x0a,0x49,0x06,0x24,0x5c,0xc2,0xd3,0xac,0x62,0x91,0x95,0xe4,0x79,
    0xe7,0xc8,0x37,0x6d,0x8d,0xd5,0x4e,0xa9,0x6c,0x56,0xf4,0xea,0x65,0x7a,0xae,0x08,
    0xba,0x78,0x25,0x2e,0x1c,0xa6,0xb4,0xc6,0xe8,0xdd,0x74,0x1f,0x4b,0xbd,0x8b,0x8a,
    0x70,0x3e,0xb5,0x66,0x48,0x03,0xf6,0x0e,0x61,0x35,0x57,0xb9,0x86,0xc1,0x1d,0x9e,
    0xe1,0xf8,0x98,0x11,0x69,0xd9,0x8e,0x94,0x9b,0x1e,0x87,0xe9,0xce,0x55,0x28,0xdf,
    0x8c,0xa1,0x89,0x0d,0xbf,0xe6,0x42,0x68,0x41,0x99,0x2d,0x0f,0xb0,0x54,0xbb,0x16,
  ];
  final invSbox = List<int>.filled(256, 0);
  for (var i = 0; i < 256; i++) {
    invSbox[sbox[i]] = i;
  }
  int gmul(int a, int b) {
    var p = 0;
    for (var i = 0; i < 8; i++) {
      if ((b & 1) != 0) p ^= a;
      final hi = a & 0x80;
      a = (a << 1) & 0xff;
      if (hi != 0) a ^= 0x1b;
      b >>= 1;
    }
    return p;
  }
  const rcon = [0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1b, 0x36];
  final w = List<int>.from(key);
  for (var i = 4; i < 44; i++) {
    var t = w.sublist((i - 1) * 4, i * 4);
    if (i % 4 == 0) {
      t = [sbox[t[1]] ^ rcon[i ~/ 4 - 1], sbox[t[2]], sbox[t[3]], sbox[t[0]]];
    }
    for (var j = 0; j < 4; j++) {
      w.add(w[(i - 4) * 4 + j] ^ t[j]);
    }
  }
  final s = List<int>.from(cipher);
  for (var j = 0; j < 16; j++) {
    s[j] ^= w[160 + j];
  }
  for (var r = 9; r > 0; r--) {
    final t1 = s[13]; s[13] = s[9]; s[9] = s[5]; s[5] = s[1]; s[1] = t1;
    var t2 = s[2]; s[2] = s[10]; s[10] = t2;
    t2 = s[6]; s[6] = s[14]; s[14] = t2;
    final t3 = s[3]; s[3] = s[7]; s[7] = s[11]; s[11] = s[15]; s[15] = t3;
    for (var j = 0; j < 16; j++) {
      s[j] = invSbox[s[j]] ^ w[r * 16 + j];
    }
    for (var c = 0; c < 4; c++) {
      final i = c * 4;
      final a0 = s[i], a1 = s[i + 1], a2 = s[i + 2], a3 = s[i + 3];
      s[i] = gmul(a0, 14) ^ gmul(a1, 11) ^ gmul(a2, 13) ^ gmul(a3, 9);
      s[i + 1] = gmul(a0, 9) ^ gmul(a1, 14) ^ gmul(a2, 11) ^ gmul(a3, 13);
      s[i + 2] = gmul(a0, 13) ^ gmul(a1, 9) ^ gmul(a2, 14) ^ gmul(a3, 11);
      s[i + 3] = gmul(a0, 11) ^ gmul(a1, 13) ^ gmul(a2, 9) ^ gmul(a3, 14);
    }
  }
  final t1 = s[13]; s[13] = s[9]; s[9] = s[5]; s[5] = s[1]; s[1] = t1;
  var t2 = s[2]; s[2] = s[10]; s[10] = t2;
  t2 = s[6]; s[6] = s[14]; s[14] = t2;
  final t3 = s[3]; s[3] = s[7]; s[7] = s[11]; s[11] = s[15]; s[15] = t3;
  final out = StringBuffer();
  for (var j = 0; j < 16; j++) {
    final plainByte = invSbox[s[j]] ^ w[j] ^ iv[j];
    out.write(plainByte.toRadixString(16).padLeft(2, '0'));
  }
  return out.toString();
}
,caseSensitive:false).hasMatch(token))format=true;
      if(RegExp(r'^c_',caseSensitive:false).hasMatch(token))hasCrop=true;
      final width=RegExp(r'^w_(\\d+)
final Map<String, _GuardedActionRequest> _guardedActionRequests = <String, _GuardedActionRequest>{};

String? _guardedActionKey(String route, dynamic body) {
  final data = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
  String value(List<String> keys) {
    for (final key in keys) {
      final item = data[key];
      if (item != null && '$item'.isNotEmpty) return '$item';
    }
    return '';
  }
  String? action;
  switch (route) {
    case 'react':
      final kind = value(['kind']);
      if (kind == 'like' || kind == 'rt' || kind == 'bm') action = kind;
      break;
    case 'follow': action = 'follow'; break;
    case 'boostPost': action = 'boost-post'; break;
    case 'adminVerificationAction': action = 'admin-verification'; break;
    case 'adminSponsoredAction': action = 'admin-sponsored'; break;
    default:
      if (route.toLowerCase().contains('bookmark')) action = 'bm';
  }
  if (action == null) return null;
  final id = value(['pid', 'post_id', 'id', 'request_id']);
  final actionValue = value(['action', 'mode']);
  return '$action:$id:$actionValue';
}

class RasanayApi {
  static const String userAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';
  static const String forcedUpdateFallbackUrl =
      'https://nawaaf.com/apk';
  static void Function(Map<String, dynamic> update)? onForcedUpdateRequired;

  static Map<String, String> appClientHeaders(String buildNumber) => {
        'X-Nawa-Client': 'android',
        'X-Nawa-App-Version': buildNumber,
      };

  static Map<String, dynamic>? forcedUpdatePayload(
    int? statusCode,
    dynamic responseBody,
  ) {
    final decoded = decodeResponse(responseBody);
    final isForcedUpdate = statusCode == 426 ||
        (decoded is Map && decoded['code']?.toString() == 'APP_UPDATE_REQUIRED');
    if (!isForcedUpdate) return null;
    final payload = map(decoded);
    payload['code'] = 'APP_UPDATE_REQUIRED';
    final downloadUrl = str(payload['apk_download_url']).trim();
    payload['apk_download_url'] =
        downloadUrl.isEmpty ? forcedUpdateFallbackUrl : downloadUrl;
    return payload;
  }

  RasanayApi._(this._dio, this._cookies, this.accountKey);

  final Dio _dio;
  final PersistCookieJar _cookies;
  final String accountKey;
  String? _csrf;
  final Map<String, int> _imageVersions = <String, int>{};

  static Future<RasanayApi> create({String accountKey = 'default'}) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final dir = await getApplicationSupportDirectory();
    final safeKey = accountKey.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    final cookiePath = safeKey == 'default'
        ? '${dir.path}/rasanay-session-cookies'
        : '${dir.path}/rasanay-session-cookies-$safeKey';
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
      headers: {
        'Accept': 'application/json',
        'X-Requested-With': 'fetch',
        'User-Agent': userAgent,
        'Accept-Encoding': 'gzip',
        ...appClientHeaders(packageInfo.buildNumber),
      },
      responseType: ResponseType.plain,
    ));
    dio.interceptors.add(CookieManager(jar));
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) async {
          final body = response.data;
          final opts = response.requestOptions;
          if (body is String &&
              body.contains('slowAES.decrypt(') &&
              opts.extra['_if_retried'] != true) {
            final cookieValue = _solveInfinityFreeTestCookie(body);
            if (cookieValue != null) {
              await jar.saveFromResponse(opts.uri, [
                Cookie('__test', cookieValue)..path = '/',
              ]);
              opts.extra['_if_retried'] = true;
              try {
                final retried = await dio.fetch<dynamic>(opts);
                return handler.resolve(retried);
              } on DioException catch (err) {
                return handler.reject(err);
              }
            }
          }
          return handler.next(response);
        },
        onError: (error, handler) {
          final update = forcedUpdatePayload(
            error.response?.statusCode,
            error.response?.data,
          );
          if (update != null) {
            try {
              onForcedUpdateRequired?.call(update);
            } catch (_) {
              // UI notification must never replace the original HTTP error.
            }
          }
          handler.next(error);
        },
      ),
    );
    return RasanayApi._(dio, jar, safeKey);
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

  /// In-memory stale-while-revalidate store; cleared when the account changes.
  final Map<String, dynamic> swr = {};

  int swrEpoch = 0;
  String? _owner;
  void clearSwr() {
    swr.clear();
    swrEpoch++;
  }

  /// Remember posts seen in lists so detail/profile pages can paint at once.
  void _seed(dynamic v) {
    if (v is Map) {
      for (final x in v.values) {
        if (x is List) _seed(x);
      }
    } else if (v is List) {
      for (final e in v) {
        if (e is Map && e['id'] != null && e['user'] is Map) {
          swr['seed:${e['id']}'] = e;
          swr['user:${e['user']['h']}'] = e['user'];
        }
      }
    }
  }

  Future<dynamic> get(String route, [Map<String, dynamic>? query]) async {
    try {
      final response = await _dio.getUri<dynamic>(_url(route, query));
      final result = decodeResponse(response.data);
      if (route == 'session') {
        final id = result is Map ? '${result['id']}' : '';
        if (_owner != null && _owner != id) clearSwr();
        _owner = id;
      }
      _seed(result);
      return result;
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<Map<String, dynamic>> _post(String route, [Map<String, dynamic>? body]) async =>
      map(await send(route, body));

  Future<dynamic> send(String route, [dynamic body]) {
    final key = _guardedActionKey(route, body);
    if (key == null) return _sendUnGuarded(route, body);
    final now = DateTime.now().millisecondsSinceEpoch;
    final previous = _guardedActionRequests[key];
    if (previous != null && now - previous.at < 350) return previous.future;
    final future = _sendUnGuarded(route, body);
    final entry = _GuardedActionRequest(now, future);
    _guardedActionRequests[key] = entry;
    _guardedActionRequests.removeWhere((_, request) => now - request.at > 5000);
    return future;
  }

  Future<dynamic> _sendUnGuarded(String route, [dynamic body]) async {
    if (RegExp('login|logout|switch|account|signup|block|mute', caseSensitive: false)
        .hasMatch(route)) {
      clearSwr();
    }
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
            'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
            if (body is! FormData) 'Content-Type': 'application/json',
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
  Future<Map<String, dynamic>> googleConfig() async =>
      map(await get('googleConfig'));
  Future<dynamic> googleAuth(
    String idToken, {
    String code = '',
    String birthDate = '',
    bool termsAccepted = false,
  }) => send('google_auth', {
    'id_token': idToken,
    if (code.isNotEmpty) 'code': code,
    if (birthDate.isNotEmpty) 'dob': birthDate,
    'terms_accepted': termsAccepted,
  });
  Future<RasanayApi> copySessionToAccount(String handle) async {
    final target = await RasanayApi.create(accountKey: handle);
    try {
      final uri = _url('session');
      final sessionCookies = await _cookies.loadForRequest(uri);
      if (sessionCookies.isEmpty) {
        throw const ApiException('د ګوګل ناسته خوندي نه شوه؛ بیا ننوتل وازمویئ.');
      }
      await target._cookies.saveFromResponse(uri, sessionCookies);
      target._csrf = _csrf;
      return target;
    } catch (_) {
      target.close();
      rethrow;
    }
  }
  Future<dynamic> login(String handle, String password, [String code = '']) =>
      send('login', {'h': handle, 'pw': password, 'code': code});

  Future<bool> twoFactor() async => map(await get('get2fa'))['enabled'] == true;
  Future<void> setTwoFactor(bool enabled, String password) async {
    await send('set2fa', {'enabled': enabled, 'password': password});
  }

  Future<dynamic> sendSignupCode({
    required String name,
    required String handle,
    required String email,
    required String password,
    required bool termsAccepted,
    required String birthDate,
  }) =>
      send('sendSignupCode', {
        'n': name,
        'h': handle,
        'email': email,
        'pw': password,
        'dob': birthDate,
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

  Future<void> savePushToken(String token, {String platform = 'android'}) async {
    final clean = token.trim();
    if (clean.isEmpty) return;
    await send('savePushToken', {'token': clean, 'platform': platform});
  }

  Future<void> removePushToken([String? token]) async {
    await send('removePushToken', {
      if (token != null && token.trim().isNotEmpty) 'token': token.trim(),
    });
  }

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
    List<String>? topics,
    String? topic,
    bool includeMuted = false,
  }) async =>
      map(await get('feedPage', {
        'tab': tab,
        'cursor': cursor,
        if (topic != null) 'topic': topic,
        if (includeMuted) 'include_muted': '1',
        if (topics != null && topics.isNotEmpty) 'topics': topics.join(','),
      }));

  Future<Map<String, dynamic>> feedNew({
    required String tab,
    required int since,
  }) async =>
      map(await get('feed_new', {'tab': tab, 'since': since}));

  Future<Map<String, dynamic>> notificationPoll({
    int afterNotificationId = 0,
    int afterMessageId = 0,
  }) async => map(await get('notificationPoll', {
    'after_notification_id': afterNotificationId,
    'after_message_id': afterMessageId,
  }));

  Future<Map<String, dynamic>> reels() async =>
      map(await get('reels'));

  Future<Map<String, dynamic>> uploadVideo(String filePath, String text, {String replyPolicy = 'everyone', int? durationSeconds, List<String>? taggedUserIds, bool aiGenerated = false, void Function(int sent, int total)? onProgress, CancelToken? cancelToken}) async {
    try {
      final sign = await _post('videoUploadSign', <String, dynamic>{});
      if (sign['configured'] == true && sign['cloud_name'] != null) {
        final cloudName = sign['cloud_name'].toString();
        final form = FormData.fromMap({
          'file': await MultipartFile.fromFile(filePath, filename: filePath.split('/').last),
          'api_key': sign['api_key'].toString(),
          'timestamp': sign['timestamp'].toString(),
          'folder': sign['folder'].toString(),
          'public_id': sign['public_id'].toString(),
          'signature': sign['signature'].toString(),
        });
        final cldRes = await Dio().post<dynamic>(
          'https://api.cloudinary.com/v1_1/$cloudName/video/upload',
          data: form,
          cancelToken: cancelToken,
          onSendProgress: onProgress,
          options: Options(sendTimeout: const Duration(minutes: 5), receiveTimeout: const Duration(minutes: 5)),
        );
        final cldMap = map(decodeResponse(cldRes.data));
        final secureUrl = (cldMap['secure_url'] ?? '').toString();
        if (secureUrl.isNotEmpty) {
          return await _post('postVideoUrl', <String, dynamic>{
            'video_url': secureUrl,
            'text': text,
            'reply_policy': replyPolicy,
            if (aiGenerated) 'content_disclosure': {'ai_generated': true},
            'duration': durationSeconds ?? ((cldMap['duration'] is num) ? (cldMap['duration'] as num).round() : 0),
            if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
          });
        }
      } else if (sign['max_bytes'] is num) {
        final maxB = (sign['max_bytes'] as num).toInt();
        final fileLen = await File(filePath).length();
        if (maxB > 0 && fileLen > maxB) {
          throw ApiException('ویډیو تر ${maxB ~/ (1024 * 1024)} MB لویه ده (د سرور حد).');
        }
      }
    } on ApiException {
      rethrow;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
    } catch (_) {
      // Fall back to standard PHP upload if direct Cloudinary signing fails
    }
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await csrfToken();
      try {
        final form = FormData.fromMap({
          'text': text,
          'reply_policy': replyPolicy,
          'ai_generated': aiGenerated ? '1' : '0',
          if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': jsonEncode(taggedUserIds),
          'video': await MultipartFile.fromFile(
            filePath,
            filename: filePath.split('/').last,
          ),
        });
        final response = await _dio.postUri<dynamic>(
          _url('uploadVideo'),
          data: form,
          cancelToken: cancelToken,
          onSendProgress: onProgress,
          options: Options(
            sendTimeout: const Duration(minutes: 3),
            receiveTimeout: const Duration(minutes: 3),
            headers: {
              'X-Requested-With': 'fetch',
              'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
            },
          ),
        );
        return map(decodeResponse(response.data));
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
        if (error.response?.statusCode == 401) _csrf = null;
        throw _error(error);
      }
    }
    throw const ApiException('د امنیت نښه تازه نه شوه؛ بیا هڅه وکړئ.');
  }

  Future<Map<String, dynamic>> appUpdateInfo() async =>
      map(await get('appUpdateInfo'));

  Future<Map<String, dynamic>> adminAppUpdate() async =>
      map(await get('adminAppUpdate'));

  Future<void> saveAdminAppUpdate(Map<String, dynamic> settings) async {
    await send('adminAppUpdateSave', settings);
  }

  Future<Map<String, dynamic>> createPost(
    String text,
    List<String> images, {
    String? replyPolicy,
    String? topic,
    String? locationName,
    List<String>? taggedUserIds,
    Map<String, dynamic>? contentDisclosure,
    List<String>? altText,
    List<String>? pollOptions,
    int pollDurationSeconds = 86400,
  }) async =>
      map(await send('post', {
        'text': text,
        if (topic != null && topic.isNotEmpty) 'topic': topic,
        'images': images,
        if (replyPolicy != null && replyPolicy.isNotEmpty) 'reply_policy': replyPolicy,
        if (locationName != null && locationName.isNotEmpty) 'location_name': locationName,
        if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
        if (contentDisclosure != null && contentDisclosure.isNotEmpty) 'content_disclosure': contentDisclosure,
        if (altText != null && altText.any((value) => value.trim().isNotEmpty)) 'alt_text': altText,
        if (pollOptions != null && pollOptions.isNotEmpty) 'poll_options': pollOptions,
        if (pollOptions != null && pollOptions.isNotEmpty) 'poll_duration': pollDurationSeconds,
      }));

  Future<Map<String, dynamic>> votePoll(String postId, String optionId) async =>
      map(await send('pollVote', {'post_id': postId, 'option_id': optionId}));

  Future<Map<String, dynamic>> pollResults(String postId) async =>
      map(await get('pollResults', {'id': postId}));

  Future<Map<String, dynamic>> react(String postId, String kind) async =>
      map(await send('react', {'pid': postId, 'kind': kind}));

  Future<Map<String, dynamic>> mushairaChains({String? cursor}) async =>
      map(await get('mushairaChains', {if (cursor != null) 'cursor': cursor}));
  Future<Map<String, dynamic>> mushairaChain(String id) async =>
      map(await get('mushairaChain', {'id': id}));
  Future<Map<String, dynamic>> mushairaCreate({
    required String title, required String language, required String line,
  }) async => map(await send('mushairaCreate', {
        'title': title, 'language': language, 'line': line,
      }));
  Future<Map<String, dynamic>> mushairaAppend(String chainId, String text) async =>
      map(await send('mushairaAppend', {'chain_id': chainId, 'text': text}));
  Future<Map<String, dynamic>> mushairaLike(String lineId) async =>
      map(await send('mushairaLike', {'line_id': lineId}));

  Future<Map<String, dynamic>> todayPackPreview() async =>
      map(await get('todayPackPreview'));
  Future<Map<String, dynamic>> todayPackDownload() async =>
      map(await get('todayPackDownload'));
  Future<Map<String, dynamic>> offlineActionsSync(
    List<Map<String, dynamic>> actions,
  ) async => map(await send('offlineActionsSync', {'actions': actions}));
  Future<Map<String, dynamic>> pocketCandidates({String source = 'public'}) async =>
      map(await get('pocketCandidates', {'source': source}));
  Future<Map<String, dynamic>> pocketExport(
    List<String> ids, {String source = 'public'}
  ) async => map(await send('pocketExport', {'ids': ids, 'source': source}));

  Future<Map<String, dynamic>> solvedLibrary({
    String query = '', String category = 'all', String status = 'all', String? cursor,
  }) async => map(await get('solvedLibrary', {
        if (query.isNotEmpty) 'q': query,
        if (category != 'all') 'category': category,
        if (status != 'all') 'status': status,
        if (cursor != null) 'cursor': cursor,
      }));
  Future<Map<String, dynamic>> solvedQuestion(String postId) async =>
      map(await get('solvedQuestion', {'post_id': postId}));
  Future<Map<String, dynamic>> questionCreate({
    required String title, required String body, required String category,
  }) async => map(await send('questionCreate', {
        'title': title, 'body': body, 'category': category,
      }));
  Future<Map<String, dynamic>> questionSolve(String postId, String commentId) async =>
      map(await send('questionSolve', {'post_id': postId, 'comment_id': commentId}));
  Future<Map<String, dynamic>> questionReport(
    String postId, {String reason = 'other', String note = ''}
  ) async => map(await send('questionReport', {
        'post_id': postId, 'reason': reason, 'note': note,
      }));


  Future<Map<String, String>> appFonts() async {
    final res = map(await get('appFonts'));
    final raw = map(res['fonts']);
    return raw.map((k, v) => MapEntry(k, (v ?? '').toString()));
  }

  Future<Map<String, String>> adminSaveAppFont(String lang, String fontFamily) async {
    final res = map(await send('adminSaveAppFont', {'lang': lang, 'font_family': fontFamily}));
    final raw = map(res['fonts']);
    return raw.map((k, v) => MapEntry(k, (v ?? '').toString()));
  }

  Future<Map<String, dynamic>?> exploreAd() async {
    final res = map(await get('exploreAd'));
    final ad = res['ad'];
    return ad is Map ? Map<String, dynamic>.from(ad) : null;
  }

  Future<List<dynamic>> adminExploreAds() async =>
      list(map(await get('adminExploreAds'))['items']);

  Future<Map<String, dynamic>> adminSaveExploreAd(
    Map<String, dynamic> fields, {
    String? imagePath,
    String? videoPath,
    void Function(int sent, int total)? onProgress,
  }) async {
    final hasImg = imagePath != null && imagePath.trim().isNotEmpty;
    final hasVid = videoPath != null && videoPath.trim().isNotEmpty;
    final payload = Map<String, dynamic>.from(fields);
    if (hasVid) {
      final ext = videoPath.split('.').last.toLowerCase();
      if (!const ['mp4', 'mov', 'webm', 'm4v'].contains(ext)) {
        throw const ApiException('د اعلان ویډیو باید MP4، MOV، WEBM یا M4V وي.');
      }
      final byteLength = await File(videoPath).length();
      // Video files are sent directly to the signed Cloudinary endpoint below.
      // Never send a video file through InfinityFree PHP multipart uploads,
      // especially above the shared-host 8 MB request limit.
      final signed = map(await get('adminExploreAdVideoUploadSign'));
      final maxBytes = signed['max_bytes'] is num
          ? (signed['max_bytes'] as num).toInt()
          : 50 * 1024 * 1024;
      if (byteLength < 1 || byteLength > maxBytes) {
        final maxMb = (maxBytes / (1024 * 1024)).floor();
        throw ApiException('د اعلان ویډیو تر ' + maxMb.toString() +
            ' MB کوچنۍ وټاکئ، یا د ویډیو لینک وکاروئ.');
      }
      final cloudName = (signed['cloud_name'] ?? '').toString().trim();
      final apiKey = (signed['api_key'] ?? '').toString().trim();
      final folder = (signed['folder'] ?? '').toString().trim();
      final publicId = (signed['public_id'] ?? '').toString().trim();
      final signature = (signed['signature'] ?? '').toString().trim();
      final timestamp = (signed['timestamp'] ?? '').toString().trim();
      if (cloudName.isEmpty ||
          apiKey.isEmpty ||
          folder != 'afghan_rasanay_ads' ||
          !RegExp(r'^video_[a-f0-9]{24}$').hasMatch(publicId) ||
          signature.isEmpty ||
          timestamp.isEmpty) {
        throw const ApiException('د اعلان خوندي اپلوډ لاسلیک ناسم دی؛ بیا هڅه وکړئ.');
      }

      final uploadDio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(minutes: 4),
        receiveTimeout: const Duration(minutes: 3),
        responseType: ResponseType.json,
        headers: const {'Accept': 'application/json'},
      ));
      try {
        final upload = FormData.fromMap({
          'file': await MultipartFile.fromFile(
            videoPath,
            filename: videoPath.split('/').last,
          ),
          'api_key': apiKey,
          'timestamp': timestamp,
          'folder': folder,
          'public_id': publicId,
          'signature': signature,
        });
        final response = await uploadDio.post<dynamic>(
          'https://api.cloudinary.com/v1_1/$cloudName/video/upload',
          data: upload,
          onSendProgress: onProgress,
        );
        final uploaded = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        final secureUrl = (uploaded['secure_url'] ?? '').toString().trim();
        final uri = Uri.tryParse(secureUrl);
        final pathParts = uri?.pathSegments ?? const <String>[];
        var folderIndex = 3;
        if (pathParts.length > 3 && RegExp(r'^v[0-9]+$').hasMatch(pathParts[3])) {
          folderIndex = 4;
        }
        if (uri == null ||
            uri.scheme != 'https' ||
            uri.host.toLowerCase() != 'res.cloudinary.com' ||
            pathParts.length <= folderIndex + 1 ||
            pathParts[0] != cloudName ||
            pathParts[1] != 'video' ||
            pathParts[2] != 'upload' ||
            pathParts[folderIndex] != folder ||
            pathParts[folderIndex + 1].split('.').first != publicId) {
          throw const ApiException('Cloudinary د اعلان خوندي ویډیو URL بېرته ورنه کړ.');
        }
        payload['video_url'] = secureUrl;
        onProgress?.call(byteLength, byteLength);
      } on DioException catch (error) {
        var detail = _serverErrorMessage(error.response?.data) ?? '';
        if (detail.trim().isEmpty) {
          if (error.response?.statusCode == 413) {
            detail = 'Cloudinary د فایل د اندازې حد رد کړ (HTTP 413).';
          } else if (error.response?.statusCode == 415) {
            detail = 'Cloudinary د ویډیو بڼه نه مني (HTTP 415).';
          } else if (error.type == DioExceptionType.sendTimeout ||
              error.type == DioExceptionType.receiveTimeout) {
            detail = 'د Cloudinary اپلوډ وخت پای ته ورسېد؛ اړیکه وګورئ او بیا هڅه وکړئ.';
          } else if (error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout) {
            detail = 'Cloudinary ته اړیکه جوړه نه شوه؛ انټرنېټ وګورئ.';
          } else {
            detail = error.message ?? 'Cloudinary د ویډیو اپلوډ ناکام کړ.';
          }
        }
        throw ApiException('د اعلان ویډیو اپلوډ ناکام شو: ' + detail,
            statusCode: error.response?.statusCode);
      } finally {
        uploadDio.close(force: true);
      }
    }
    if (hasImg) {
      final form = FormData.fromMap({
        ...payload,
        'image': await MultipartFile.fromFile(
          imagePath,
          filename: imagePath.split('/').last,
        ),
      });
      return map(await send('adminSaveExploreAd', form));
    }
    return map(await send('adminSaveExploreAd', payload));
  }

  Future<void> adminDeleteExploreAd(int id) async {
    await send('adminDeleteExploreAd', {'id': id});
  }

  Future<Map<String, dynamic>> reactComment(String commentId, String kind) async =>
      map(await send('reactComment', {'id': commentId, 'kind': kind}));

  Future<List<dynamic>> postHistory(String postId) async =>
      (map(await get('postHistory', {'pid': postId}))['items'] as List?) ?? const [];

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

  Future<Map<String, dynamic>> comment(
    String postId,
    String text, {
    String? parentId,
    String? img,
  }) async =>
      map(await send('comment', {
        'pid': postId,
        'text': text,
        if (parentId != null) 'parent_id': parentId,
        if (img != null && img.isNotEmpty) 'img': img,
      }));

  Future<void> deleteComment(String id) async {
    await send('deleteComment', {'id': id});
  }

  Future<Map<String, dynamic>> profile(String handle) async =>
      map(await get('profile', {'h': handle}));

  Future<Map<String, dynamic>> profileTab(
    String handle,
    String tab, {
    String? cursor,
  }) async =>
      map(await get('profileTab', {
        'h': handle,
        'tab': tab,
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      }));


  Future<Map<String, dynamic>> mutedWords() async =>
      map(await get('mutedWords'));
  Future<void> saveMutedWords(List<String> words) async {
    await send('saveMutedWords', {'words': words});
  }
  Future<Map<String, dynamic>> starterPacks() async =>
      map(await get('starterPacks'));
  Future<Map<String, dynamic>> followStarterPack(String packId) async =>
      map(await send('followStarterPack', {'pack_id': packId}));
  Future<void> hideReply(String id) async {
    await send('hideReply', {'id': id});
  }
  Future<Map<String, dynamic>> revealReply(String id) async =>
      map(await get('revealReply', {'id': id}));
  Future<Map<String, dynamic>> organizationJobs(String organizationId) async =>
      map(await get('organizationJobs', {'organization_id': organizationId}));
  Future<Map<String, dynamic>> organizationJobSave(Map<String, dynamic> data) async =>
      map(await send('organizationJobSave', data));
  Future<void> organizationJobDelete(String organizationId, String id) async {
    await send('organizationJobDelete', {'organization_id': organizationId, 'id': id});
  }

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

  Future<Map<String, dynamic>> linkPreview(String url) async =>
      map(await get('linkPreview', {'url': url}));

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

  Future<List<dynamic>> bookmarks([int folder = 0]) async =>
      list(await get('bookmarks', {'folder': folder}));
  Future<Map<String, dynamic>> bookmarkFolderInfo() async =>
      map(await get('bookmarkFolders'));
  Future<List<dynamic>> bookmarkFolders() async =>
      list((await bookmarkFolderInfo())['items']);
  Future<void> createFolder(String name) async {
    await send('folderCreate', {'name': name});
  }
  Future<void> setFolder(String postId, int folder) async {
    await send('folderSet', {'pid': postId, 'folder': folder});
  }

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


  Future<List<dynamic>> sponsoredAds() async =>
      list(await get('sponsoredAds'));

  Future<void> boostPost({required String postId, required String paymentReceipt}) async {
    if (paymentReceipt.isEmpty) throw const ApiException('د پوسټ د سپانسر لپاره بانکي رسید اړین دی.');
    await send('boostPost', {'pid': postId, 'target_region': 'افغانستان', 'period': 'month', 'payment_receipt': paymentReceipt});
  }

  Future<Map<String, dynamic>> mentionBoostPost({
    required String postId,
    required String organizationId,
  }) async => map(await send('boostPost', {
        'pid': postId,
        'mode': 'mention',
        'organization_id': organizationId,
      }));

  Future<void> submitSponsoredAd({
    required String text,
    required String paymentReceipt,
    String image = '',
    String linkUrl = '',
  }) async {
    if (paymentReceipt.isEmpty) {
      throw const ApiException('د اعلان لپاره د بانکي تادیې رسید اړین دی.');
    }
    await send('submitSponsoredAd', {
      'text': text,
      'payment_receipt': paymentReceipt,
      if (image.isNotEmpty) 'image': image,
      'link_url': linkUrl,
    });
  }


  Future<Map<String, dynamic>> startLiveSession({
    required String type,
    required String title,
    String description = '',
  }) async => map(await send('startLiveSession', {
    'type': type, 'title': title, 'description': description,
  }));

  Future<List<dynamic>> liveSessions() async => list(await get('liveSessions'));

  Future<Map<String, dynamic>> liveSessionDetail(String id) async =>
      map(await get('liveSessionDetail', {'id': id}));

  Future<Map<String, dynamic>> joinLiveSession(
    String id, {bool anonymous = false}
  ) async => map(await send('joinLiveSession', {
    'id': id, 'anonymous': anonymous,
  }));

  Future<Map<String, dynamic>> requestLiveSessionMic(String id) async =>
      map(await send('requestLiveSessionMic', {'id': id}));

  Future<Map<String, dynamic>> setLiveSessionRole(
    String id, String userId, String role,
  ) async => map(await send('setLiveSessionRole', {
    'id': id, 'user_id': userId, 'role': role,
  }));

  Future<void> setLiveSessionMic(String id, bool enabled) async =>
      send('setLiveSessionMic', {'id': id, 'enabled': enabled});

  Future<void> leaveLiveSession(String id) async =>
      send('leaveLiveSession', {'id': id});

  Future<void> endLiveSession(String id) async =>
      send('endLiveSession', {'id': id});

  Future<List<dynamic>> lists() async => list(await get('lists'));

  Future<Map<String, dynamic>> createList({
    required String name,
    String description = '',
    String visibility = 'private',
  }) async => map(await send('listCreate', {
    'name': name, 'description': description, 'visibility': visibility,
  }));

  Future<void> updateList({
    required String id,
    required String name,
    String description = '',
    String visibility = 'private',
  }) async {
    await send('listUpdate', {
      'id': id, 'name': name, 'description': description, 'visibility': visibility,
    });
  }

  Future<void> deleteList(String id) async =>
      send('listDelete', {'id': id});

  Future<void> pinList(String id, bool pinned) async =>
      send('listPin', {'id': id, 'pinned': pinned});

  Future<List<dynamic>> listMembers(String id) async =>
      list(await get('listMembers', {'id': id}));

  Future<void> addListMember(String id, String handle) async =>
      send('listMemberAdd', {'id': id, 'handle': handle});

  Future<void> removeListMember(String id, String memberId) async =>
      send('listMemberRemove', {'id': id, 'member_id': memberId});

  Future<Map<String, dynamic>> listTimeline(String id, {String? cursor}) async =>
      map(await get('listTimeline', {'id': id, 'cursor': cursor}));


  Future<List<dynamic>> communityMembers(String id) async =>
      list(await get('communityMembers', {'id': id}));

  Future<List<dynamic>> communityBannedMembers(String id) async =>
      list(await get('communityBannedMembers', {'id': id}));

  Future<List<dynamic>> communityJoinRequests(String id) async =>
      list(await get('communityJoinRequests', {'id': id}));

  Future<void> setCommunityJoinApproval(String id, bool enabled) async =>
      send('communityJoinApproval', {'id': id, 'enabled': enabled});

  Future<void> updateCommunityRules(String id, String rules) async =>
      send('communityRulesUpdate', {'id': id, 'rules': rules});

  Future<void> setCommunityRole(String id, String userId, String role) async =>
      send('communityRoleSet', {'id': id, 'user_id': userId, 'role': role});

  Future<void> pinCommunityPost(String id, String postId, bool pinned) async =>
      send('communityPinPost', {'id': id, 'post_id': postId, 'pinned': pinned});

  Future<void> deleteCommunityPost(String id, String postId) async =>
      send('communityPostDelete', {'id': id, 'post_id': postId});

  Future<void> banCommunityMember(String id, String userId, {String reason = ''}) async =>
      send('communityMemberBan', {'id': id, 'user_id': userId, 'reason': reason});

  Future<void> unbanCommunityMember(String id, String userId) async =>
      send('communityMemberUnban', {'id': id, 'user_id': userId});

  Future<void> reviewCommunityJoinRequest(String id, String userId, String decision) async =>
      send('communityJoinRequestReview', {'id': id, 'user_id': userId, 'decision': decision});

  Future<void> moderateSpaceMember(String id, String userId, String action) async =>
      send('spaceModerateMember', {'id': id, 'user_id': userId, 'action': action});

  Future<void> spaceReaction(String id, String emoji) async =>
      send('spaceReaction', {'id': id, 'emoji': emoji});

  Future<List<dynamic>> communities({String query = ''}) async =>
      list(await get('communities', {'q': query}));

  Future<Map<String, dynamic>> createCommunity({
    required String name,
    String description = '',
    String rules = '',
    String visibility = 'public',
    String avatar = '',
    String banner = '',
  }) async => map(await send('createCommunity', {
    'name': name, 'description': description, 'rules': rules,
    'visibility': visibility, 'avatar': avatar, 'banner': banner,
  }));

  Future<void> joinCommunity(String id) async =>
      send('joinCommunity', {'id': id});

  Future<void> leaveCommunity(String id) async =>
      send('leaveCommunity', {'id': id});

  Future<Map<String, dynamic>> communityTimeline(String id, {String? cursor}) async =>
      map(await get('communityTimeline', {'id': id, 'cursor': cursor}));

  Future<void> communityPost(String id, String text) async =>
      send('communityPost', {'id': id, 'text': text});

  Future<Map<String, dynamic>> unreadCounts() async =>
      map(await get('unreadCounts'));

  Future<void> markMessagesRead() async {
    await send('markMessagesRead');
  }

  Future<List<dynamic>> groupChats() async => list(await get('groupChats'));

  Future<Map<String, dynamic>> createGroup({
    required String title,
    required List<String> memberIds,
  }) async => map(await send('groupCreate', {
    'title': title,
    'member_ids': memberIds,
  }));

  Future<Map<String, dynamic>> groupThread(String groupId, {int limit = 100}) async =>
      map(await get('groupThread', {'id': groupId, 'limit': limit.toString()}));

  Future<Map<String, dynamic>> groupSend(
    String groupId,
    String text, {
    String? replyToId,
    Map<String, String>? encryptedFor,
  }) async => map(await send('groupSend', {
    'group_id': groupId,
    'text': text,
    if (replyToId != null && replyToId.isNotEmpty) 'reply_to_id': replyToId,
    if (encryptedFor != null) 'encrypted_for': encryptedFor,
  }));

  Future<void> groupAddMember(String groupId, String userId) async =>
      send('groupAddMember', {'group_id': groupId, 'user_id': userId});

  Future<void> groupRemoveMember(String groupId, String userId) async =>
      send('groupRemoveMember', {'group_id': groupId, 'user_id': userId});

  Future<void> groupLeave(String groupId) async =>
      send('groupLeave', {'group_id': groupId});

  Future<void> groupTransferOwnership(String groupId, String userId) async =>
      send('groupTransferOwnership', {'group_id': groupId, 'user_id': userId});

  Future<void> groupRename(String groupId, String title) async =>
      send('groupRename', {'group_id': groupId, 'title': title});

  Future<Map<String, dynamic>> groupReactMessage(String messageId, String emoji) async =>
      map(await send('groupReactMessage', {'message_id': messageId, 'emoji': emoji}));

  Future<void> groupDeleteMessage(String messageId) async =>
      send('groupDeleteMessage', {'message_id': messageId});

  Future<Map<String, dynamic>> groupE2eeStatus(String groupId) async =>
      map(await get('groupE2eeStatus', {'id': groupId}));

  Future<void> groupSetE2ee(String groupId, bool enabled) async =>
      send('groupE2eeSet', {'group_id': groupId, 'enabled': enabled});

  Future<Map<String, dynamic>> saveDmPublicKey(String publicKey) async =>
      map(await send('dmPublicKeySave', {'public_key': publicKey}));

  Future<Map<String, dynamic>> dmE2eeStatus(String userId) async =>
      map(await get('dmE2eeStatus', {'uid': userId}));

  Future<Map<String, dynamic>> setDmE2ee(String userId, bool enabled) async =>
      map(await send('dmE2eeSet', {'uid': userId, 'enabled': enabled}));

  Future<List<dynamic>> chats() async => list(await get('chats'));

  Future<Map<String, dynamic>> thread(String userId, {int? limit}) async =>
      map(await get('thread', {
        'uid': userId,
        if (limit != null) 'limit': limit.toString(),
      }));

  Future<Map<String, dynamic>> accountNotificationPreference(String accountId) async =>
      map(await get('getAccountNotificationPref', {'account_id': accountId}));

  Future<void> setAccountNotificationPreference(
    String accountId,
    String preference,
  ) async {
    await send('setAccountNotificationPref', {
      'account_id': accountId,
      'preference': preference,
    });
  }

  Future<Map<String, dynamic>> schedulePost({
    required String text,
    required List<String> images,
    required DateTime scheduledAt,
    String? replyPolicy,
    String? topic,
    String? locationName,
    List<String>? taggedUserIds,
    Map<String, dynamic>? contentDisclosure,
    List<String>? altText,
  }) async => map(await send('schedulePost', {
    'text': text,
    'images': images,
    'scheduled_at': scheduledAt.millisecondsSinceEpoch,
    if (topic != null && topic.isNotEmpty) 'topic': topic,
    if (replyPolicy != null && replyPolicy.isNotEmpty) 'reply_policy': replyPolicy,
    if (locationName != null && locationName.isNotEmpty) 'location_name': locationName,
    if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
    if (contentDisclosure != null && contentDisclosure.isNotEmpty) 'content_disclosure': contentDisclosure,
    if (altText != null && altText.any((value) => value.trim().isNotEmpty)) 'alt_text': altText,
  }));

  Future<List<dynamic>> scheduledPosts() async =>
      list(map(await get('listScheduledPosts'))['items']);

  Future<void> deleteScheduledPost(String id) async {
    await send('deleteScheduledPost', {'id': id});
  }

  Future<Map<String, dynamic>> dmPinHash() async =>
      map(await get('getDmPinHash'));

  Future<void> setDmPinHash(String hash) async {
    await send('setDmPinHash', {'dm_pin_hash': hash});
  }

  Future<Map<String, dynamic>> sendDmPinResetCode() async =>
      map(await send('sendDmPinResetCode'));

  Future<void> resetDmPinWithCode(String code, String hash) async {
    await send('resetDmPinWithCode', {'code': code, 'dm_pin_hash': hash});
  }

  Future<Map<String, dynamic>> uploadDmAudio(
    String filePath,
    int durationSeconds,
  ) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await csrfToken();
      try {
        final form = FormData.fromMap({
          'duration': durationSeconds,
          'audio': await MultipartFile.fromFile(
            filePath,
            filename: filePath.split('/').last,
          ),
        });
        final response = await _dio.postUri<dynamic>(
          _url('uploadDmAudio'),
          data: form,
          options: Options(headers: {
            'X-Requested-With': 'fetch',
            'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
          }),
        );
        return map(decodeResponse(response.data));
      } on DioException catch (error) {
        final responseBody = decodeResponse(error.response?.data);
        final serverMessage = responseBody is Map
            ? responseBody['error']?.toString() ?? ''
            : '';
        final staleCsrf = error.response?.statusCode == 403 &&
            (serverMessage.contains('امنیت نښه') || serverMessage.contains('CSRF'));
        if (attempt == 0 && staleCsrf) {
          _csrf = null;
          continue;
        }
        if (error.response?.statusCode == 401) _csrf = null;
        throw _error(error);
      }
    }
    throw const ApiException('د امنیت نښه تازه نه شوه؛ بیا هڅه وکړئ.');
  }

  Future<void> sendVoiceMessage(
    String userId,
    String filePath,
    int durationSeconds,
  ) async {
    final audio = await uploadDmAudio(filePath, durationSeconds);
    final audioUrl = str(audio['audio_url']);
    if (audioUrl.isEmpty) throw const ApiException('غږیز فایل په سرور کې ونه ساتل شو.');
    await send('send', {
      'uid': userId,
      'text': '',
      'audio_url': audioUrl,
      'audio_duration': integer(audio['audio_duration']),
    });
  }

  Future<void> sendMessage(String userId, String text, {String? replyToId}) async {
    await send('send', {
      'uid': userId,
      'text': text,
      if (replyToId != null && replyToId.isNotEmpty) 'reply_to_id': replyToId,
    });
  }

  Future<Map<String, dynamic>> reactMessage(String messageId, String emoji) async =>
      map(await send('reactMessage', {'id': messageId, 'emoji': emoji}));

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

  Future<Map<String, dynamic>> accountData(String password) async =>
      map(await send('accountData', {'password': password}));

  Future<Map<String, dynamic>> deactivateAccount(String password) async =>
      map(await send('deactivateAccount', {
        'password': password,
        'confirm': 'DEACTIVATE',
      }));

  Future<void> relevanceFeedback(String postId, bool relevant) async {
    await send('relevanceFeedback', {
      'post_id': postId,
      'relevant': relevant,
    });
  }

  Future<Map<String, dynamic>> updateProfile(
    Map<String, dynamic> values,
  ) async {
    final result = map(await send('update', values));
    clearSwr();
    return result;
  }

  Future<Map<String, dynamic>> updateAccount({
    required String name,
    required String handle,
    String? email,
    bool clearEmail = false,
    String? currentPassword,
  }) async =>
      map(await send('updateAccount', {
        'name': name,
        'handle': handle,
        if (email != null) 'email': email,
        'clear_email': clearEmail,
        if (currentPassword != null && currentPassword.isNotEmpty)
          'current_password': currentPassword,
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


  Future<Map<String, dynamic>> organizationAffiliations() async =>
      map(await get('organizationAffiliations'));

  Future<Map<String, dynamic>> organizationBenefits({String? organizationId}) async =>
      map(await get('orgBenefits', {
        if (organizationId != null && organizationId.trim().isNotEmpty)
          'organization_id': organizationId.trim(),
      }));

  Future<Map<String, dynamic>> organizationHandleRequest({
    required String organizationId,
    required String requestedHandle,
    String note = '',
  }) async => map(await send('orgHandleRequest', {
        'organization_id': organizationId,
        'requested_handle': requestedHandle.trim().replaceFirst(RegExp(r'^@'), ''),
        'note': note,
      }));

  Future<Map<String, dynamic>> organizationImpersonationReport({
    required String organizationId,
    required String targetHandle,
    String note = '',
  }) async => map(await send('orgImpersonationReport', {
        'organization_id': organizationId,
        'target_handle': targetHandle.trim().replaceFirst(RegExp(r'^@'), ''),
        'note': note,
      }));

  Future<Map<String, dynamic>> adminOrganizationBenefitsList() async =>
      map(await get('adminOrgBenefitsList'));

  Future<void> adminOrganizationBenefitsUpdate(Map<String, dynamic> values) async =>
      send('adminOrgBenefitsUpdate', values);

  Future<List<dynamic>> adminOrganizationReReviews() async =>
      list(await get('adminOrganizationReReviews'));

  Future<void> adminOrganizationReReviewAction({
    required String userId,
    required String action,
    String note = '',
  }) async => send('adminOrganizationReReviewAction', {
        'user_id': userId,
        'action': action,
        'note': note,
      });

  Future<List<dynamic>> adminOrganizationImpersonationReports() async =>
      list(await get('adminOrgImpersonationReports'));

  Future<void> adminOrganizationImpersonationAction({
    required String id,
    required String action,
    String note = '',
  }) async => send('adminOrgImpersonationAction', {
        'id': id,
        'action': action,
        'note': note,
      });

  Future<List<dynamic>> adminOrganizationHandleRequests() async =>
      list(await get('adminOrgHandleRequests'));

  Future<void> adminOrganizationHandleAction({
    required String id,
    required String action,
    String note = '',
  }) async => send('adminOrgHandleAction', {
        'id': id,
        'action': action,
        'note': note,
      });

  Future<void> setIdVerificationOptIn(bool enabled) async =>
      send('idVerificationOptIn', {'enabled': enabled});

  Future<Map<String, dynamic>> organizationAffiliationHistory({
    required String organizationId,
    String? userId,
  }) async => map(await get('organizationAffiliationHistory', {
        'organization_id': organizationId,
        if (userId != null && userId.trim().isNotEmpty) 'user_id': userId.trim(),
      }));

  Future<Map<String, dynamic>> organizationInvite({
    required String organizationId,
    required String handle,
    String note = '',
  }) async => map(await send('organizationInvite', {
        'organization_id': organizationId,
        'handle': handle,
        'note': note,
      }));

  Future<void> organizationInviteDecision({
    required String id,
    required String decision,
  }) async => send('organizationInviteDecision', {
        'id': id,
        'decision': decision,
      });

  Future<void> organizationInviteCancel(String id) async =>
      send('organizationInviteCancel', {'id': id});

  Future<void> organizationAffiliateRemove({
    required String organizationId,
    required String userId,
  }) async => send('organizationAffiliateRemove', {
        'organization_id': organizationId,
        'user_id': userId,
      });

  Future<void> organizationLeave() async => send('organizationLeave', {});

  Future<void> organizationMemberRole({
    required String organizationId,
    required String userId,
    required String role,
  }) async => send('organizationMemberRole', {
        'organization_id': organizationId,
        'user_id': userId,
        'role': role,
      });

  Future<Map<String, dynamic>> creatorReadiness() async =>
      map(await get('creatorReadiness'));

  Future<Map<String, dynamic>> creatorDashboard() async =>
      map(await get('creatorDashboard'));

  Future<Map<String, dynamic>> creatorTip({
    required String creatorId, required int amountAfN,
    required String receiptDataUri, String note = '',
  }) async => map(await send('creatorTip', {
    'creator_id': creatorId, 'amount_afn': amountAfN,
    'payment_receipt': receiptDataUri, 'note': note,
  }));

  Future<Map<String, dynamic>> creatorSubscribe({
    required String creatorId, required String plan, required int amountAfN,
    required String receiptDataUri,
  }) async => map(await send('creatorSubscribe', {
    'creator_id': creatorId, 'plan': plan, 'amount_afn': amountAfN,
    'payment_receipt': receiptDataUri,
  }));

  Future<Map<String, dynamic>> creatorPayoutRequest({
    required int amountAfN, required String method, required String destinationDetails,
  }) async => map(await send('creatorPayoutRequest', {
    'amount_afn': amountAfN, 'method': method, 'destination_details': destinationDetails,
  }));

  Future<Map<String, dynamic>> adminCreatorQueue() async =>
      map(await get('adminCreatorQueue'));

  Future<void> reviewCreatorPayment({
    required String type, required String id, required String decision, String note = '',
  }) async => send('creatorPaymentReview', {
    'type': type, 'id': id, 'decision': decision, 'note': note,
  });

  Future<void> reviewCreatorPayout({
    required String id, required String action, String note = '',
  }) async => send('creatorPayoutReview', {
    'id': id, 'action': action, 'note': note,
  });

  Future<dynamic> verificationStatus() => get('verificationStatus');

  Future<Map<String, dynamic>> myAppeal() async => map(await get('myAppeal'));

  Future<void> submitAppeal(
    String text, {
    String? username,
    String? email,
    String? idImage,
  }) async {
    await send('submitAppeal', {
      'text': text,
      if (username != null && username.trim().isNotEmpty)
        'username': username.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (idImage != null && idImage.isNotEmpty) 'id_image': idImage,
    });
  }

  Future<void> requestVerification(
    String name,
    String category,
    String links, {
    String details = '',
    String tier = 'blue',
    String period = 'month',
    String? paymentReceipt,
    String? idImage,
    String? registrationDocument,
    String? authorityDocument,
    String organizationEmail = '',
    String websiteUrl = '',
    String parentOrganizationHandle = '',
    bool idVerificationOptIn = false,
  }) async {
    if (!const {'blue', 'gold', 'gray'}.contains(tier)) {
      throw const ApiException('د تایید نښې کچه ناسم انتخاب شوی.');
    }
    if (tier != 'blue' && (paymentReceipt == null || paymentReceipt.isEmpty)) {
      throw const ApiException('د Gold/Gray تایید لپاره د بانکي تادیې رسید اړین دی.');
    }
    if (tier != 'blue' && (idImage == null || idImage.isEmpty || authorityDocument == null || authorityDocument.isEmpty)) {
      throw const ApiException('د استازي پېژندپاڼه او د صلاحیت سند اړین دي.');
    }
    if ((tier == 'gold' && category == 'organization' ||
            tier == 'gray' && const {'government_organization','multilateral_organization'}.contains(category)) &&
        (registrationDocument == null || registrationDocument.isEmpty)) {
      throw const ApiException('د سازمان د ثبت یا جواز سند اړین دی.');
    }
    if (tier != 'blue' && (organizationEmail.trim().isEmpty || websiteUrl.trim().isEmpty)) {
      throw const ApiException('د سازمان رسمي برېښنالیک او وېبپاڼه ولیکئ.');
    }
    await send('requestVerification', {
      'full_name': name,
      'category': category,
      'proof_links': links,
      'details': details,
      'tier': tier,
      'period': period,
      'organization_email': organizationEmail.trim(),
      'website_url': websiteUrl.trim(),
      'parent_organization_handle': parentOrganizationHandle.trim(),
      'id_verification_opt_in': idVerificationOptIn,
      if (paymentReceipt != null && paymentReceipt.isNotEmpty)
        'payment_receipt': paymentReceipt,
      if (idImage != null && idImage.isNotEmpty) 'id_image': idImage,
      if (registrationDocument != null && registrationDocument.isNotEmpty)
        'registration_document': registrationDocument,
      if (authorityDocument != null && authorityDocument.isNotEmpty)
        'authority_document': authorityDocument,
    });
  }

  /// Admin lists show decided items older than 7 days when this is on.
  bool adminArchived = false;
  /// Topic for the video being published.
  String pendingTopic = '';
  Map<String, String> get _archiveQuery => adminArchived ? {'archived': '1'} : {};

  Future<List<dynamic>> adminReports() async =>
      list(await get('adminReports', _archiveQuery));

  Future<List<dynamic>> adminAppeals() async =>
      list(await get('adminAppeals', _archiveQuery));

  Future<void> adminAppealAction({
    required String id,
    required String action,
    String note = '',
  }) async {
    await send('adminAppealAction', {'id': id, 'action': action, 'note': note});
  }

  Future<List<dynamic>> adminUsers(String query) async =>
      list(await get('adminUsers', {'q': query}));

  Future<List<dynamic>> adminVerifications() async =>
      list(await get('adminVerifications', _archiveQuery));

  Future<List<dynamic>> adminDeletionRequests() async =>
      list(await get('adminDeletionRequests'));

  Future<List<dynamic>> adminSponsoredAds() async =>
      list(await get('adminSponsoredAds', _archiveQuery));

  Future<void> adminDeletionAction({
    required String id,
    required String action,
    String reason = '',
    bool identityConfirmed = false,
  }) async {
    await send('adminDeletionAction', {
      'id': id,
      'action': action,
      'reason': reason,
      'identity_confirmed': identityConfirmed,
    });
  }

  Future<void> adminSponsoredAction({
    required String id,
    required String action,
    String note = '',
  }) async {
    await send('adminSponsoredAction', {
      'id': id,
      'action': action,
      'note': note,
    });
  }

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
    String? tier,
    String? organizationId,
    bool identityConfirmed = false,
  }) async {
    await send('adminUserAction', {
      'id': userId,
      'action': action,
      'reason': reason,
      'days': days,
      if (role != null) 'role': role,
      if (tier != null) 'tier': tier,
      if (organizationId != null) 'organization_id': organizationId,
      if (identityConfirmed) 'identity_confirmed': true,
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

  Future<Uint8List> adminVerificationImage(String requestId) async {
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminVerificationFile', {'id': requestId}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<Uint8List> adminVerificationDocument(
    String requestId, {String type = 'registration'}) async {
    if (!const {'registration', 'authority'}.contains(type)) {
      throw const ApiException('د تایید سند ډول ناسم دی.');
    }
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminVerificationDocument', {'id': requestId, 'type': type}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<void> organizationSponsorBadge({
    required String organizationId, required bool enabled,
  }) async {
    await send('organizationSponsorBadge', {
      'organization_id': organizationId, 'enabled': enabled,
    });
  }

  Future<Uint8List> adminPaymentReceipt(
    String requestId, {
    String type = 'verification',
  }) async {
    if (!const {'verification', 'sponsored', 'creator_tip', 'creator_subscription'}.contains(type)) {
      throw const ApiException('د تادیې رسید ډول ناسم دی.');
    }
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminPaymentReceipt', {'id': requestId, 'type': type}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  String _rawImageUrl(String path) {
    final parsed = Uri.tryParse(path);
    if (parsed != null && parsed.hasScheme) return path;
    final base = Uri.parse(apiBaseUrl);
    return base.resolve(path.startsWith('/') ? path.substring(1) : path).toString();
  }

  String imageUrl(String? path) {
    if (path == null || path.trim().isEmpty) return '';
    final raw = path.trim();
    final resolved = _rawImageUrl(raw);
    final version = _imageVersions[raw];
    if (version == null) return resolved;
    final uri = Uri.tryParse(resolved);
    if (uri == null) return resolved;
    final query = Map<String, String>.from(uri.queryParameters)
      ..['nawa_image_v'] = version.toString();
    return uri.replace(queryParameters: query).toString();
  }

  /// Evict the previous URL and give overwritten media a fresh URL immediately.
  Future<void> invalidateProfileImages(Iterable<String?> paths) async {
    final unique = paths
        .whereType<String>()
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet();
    for (final path in unique) {
      final previousUrl = _rawImageUrl(path);
      _imageVersions[path] = DateTime.now().microsecondsSinceEpoch;
      final refreshedUrl = imageUrl(path);
      await Future.wait([
        invalidateDiskCachedImage(previousUrl),
        invalidateDiskCachedImage(refreshedUrl),
      ]);
    }
  }

  String videoUrl(String? path) => resolveVideoUrl(path);

  static String resolveVideoUrl(String? path) {
    final value = path?.trim() ?? '';
    if (value.isEmpty) return '';
    final parsed = Uri.tryParse(value);
    final base = Uri.parse(apiBaseUrl);
    if (parsed != null && parsed.hasScheme) {
      // Some shared hosts return their own HTTP URL behind an HTTPS proxy.
      // Upgrade same-host media URLs so Android does not reject cleartext.
      if (parsed.scheme.toLowerCase() == 'http' &&
          parsed.host.toLowerCase() == base.host.toLowerCase()) {
        return parsed.replace(scheme: 'https').toString();
      }
      return value;
    }
    return base.resolve(value.startsWith('/') ? value.substring(1) : value).toString();
  }

  Future<Map<String, String>> videoHeaders(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return const <String, String>{};
    }
    final base = Uri.tryParse(apiBaseUrl);
    final sameOrigin = base != null &&
        uri.host.toLowerCase() == base.host.toLowerCase() &&
        uri.port == base.port;
    try {
      final cookies = sameOrigin
          ? await _cookies.loadForRequest(uri)
          : const <Cookie>[];
      return {
        'User-Agent': userAgent,
        'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
        // Keep byte-range requests uncompressed for ExoPlayer/AVPlayer.
        'Accept-Encoding': 'identity',
        if (sameOrigin)
          'Referer': base.replace(path: '/', query: null, fragment: null).toString(),
        if (sameOrigin && cookies.isNotEmpty)
          'Cookie': cookies.map((cookie) => '${cookie.name}=${cookie.value}').join('; '),
      };
    } catch (_) {
      return {
        'User-Agent': userAgent,
        'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
        'Accept-Encoding': 'identity',
      };
    }
  }

  Future<File> downloadVideoToCache(String url) async {
    final uri = Uri.parse(url);
    final dir = await getTemporaryDirectory();
    final cacheDir = Directory('${dir.path}/nawa_video_cache');
    await cacheDir.create(recursive: true);
    final key = uri.toString().hashCode.toUnsigned(32).toRadixString(16);
    final ext = uri.path.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4';
    final file = File('${cacheDir.path}/vid_$key.$ext');
    if (await file.exists() && await file.length() > 1024) {
      return file;
    }
    final response = await _dio.getUri<List<int>>(
      uri,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 60),
        headers: {
          'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
          'Accept-Encoding': 'identity',
        },
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.length < 256) {
      throw const ApiException('د ویډیو فایل خالي یا ناسم دی.');
    }
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<File> downloadAudioToCache(String url) async {
    final uri = Uri.parse(url);
    final dir = await getTemporaryDirectory();
    final cacheDir = Directory('${dir.path}/nawa_audio_cache');
    await cacheDir.create(recursive: true);
    final key = uri.toString().hashCode.toUnsigned(32).toRadixString(16);
    final lower = uri.path.toLowerCase();
    final ext = lower.endsWith('.aac')
        ? 'aac'
        : lower.endsWith('.mp3')
            ? 'mp3'
            : lower.endsWith('.ogg')
                ? 'ogg'
                : lower.endsWith('.wav')
                    ? 'wav'
                    : 'm4a';
    final file = File('${cacheDir.path}/aud_$key.$ext');
    if (await file.exists() && await file.length() > 128) {
      return file;
    }
    final response = await _dio.getUri<List<int>>(
      uri,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 45),
        headers: {
          'Accept': 'audio/*,*/*;q=0.8',
          'Accept-Encoding': 'identity',
        },
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.length < 128) {
      throw const ApiException('غږیز فایل خالي یا ناسم دی.');
    }
    final head = utf8.decode(bytes.take(200).toList(), allowMalformed: true).toLowerCase();
    if (head.contains('<html') || head.contains('slowaes.decrypt')) {
      throw const ApiException('سرور غږیز فایل ته مستقیم لاسرسی نه ورکوي.');
    }
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  void close() => _dio.close(force: true);

  String? _serverErrorMessage(dynamic value, [int depth = 0]) {
    if (value == null || depth > 4) return null;
    final decoded = decodeResponse(value);
    if (decoded is String) {
      final message = decoded.trim();
      if (message.isEmpty || message.startsWith('<')) return null;
      return message;
    }
    if (decoded is List) {
      for (final item in decoded) {
        final message = _serverErrorMessage(item, depth + 1);
        if (message != null) return message;
      }
      return null;
    }
    if (decoded is Map) {
      final serverError = decoded['error'];
      if (serverError is Map) {
        for (final key in const ['message', 'detail', 'description', 'reason']) {
          final message = _serverErrorMessage(serverError[key], depth + 1);
          if (message != null) return message;
        }
      }
      for (final key in const ['detail', 'description', 'error_description', 'message', 'reason']) {
        final message = _serverErrorMessage(decoded[key], depth + 1);
        if (message != null) return message;
      }
      if (serverError is String && serverError.trim().isNotEmpty) {
        return serverError.trim();
      }
      final nested = _serverErrorMessage(serverError, depth + 1);
      if (nested != null) return nested;
      final errors = _serverErrorMessage(decoded['errors'], depth + 1);
      if (errors != null) return errors;
    }
    return null;
  }

  ApiException _error(DioException error) {
    final status = error.response?.statusCode;
    final body = decodeResponse(error.response?.data);
    final serverMessage = _serverErrorMessage(body);
    if (serverMessage != null) {
      return ApiException(serverMessage, statusCode: status);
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
      if (RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(token)) {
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


String? _solveInfinityFreeTestCookie(String html) {
  final matches = RegExp(
    r'toNumbers\("([0-9a-fA-F]{32})"\)',
  ).allMatches(html).toList();
  if (matches.length < 3) return null;
  final key = _hexToBytes(matches[0].group(1)!);
  final iv = _hexToBytes(matches[1].group(1)!);
  final cipher = _hexToBytes(matches[2].group(1)!);
  return _aes128CbcDecryptHex(cipher, key, iv);
}

List<int> _hexToBytes(String hex) => [
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
];

String _aes128CbcDecryptHex(List<int> cipher, List<int> key, List<int> iv) {
  const sbox = <int>[
    0x63,0x7c,0x77,0x7b,0xf2,0x6b,0x6f,0xc5,0x30,0x01,0x67,0x2b,0xfe,0xd7,0xab,0x76,
    0xca,0x82,0xc9,0x7d,0xfa,0x59,0x47,0xf0,0xad,0xd4,0xa2,0xaf,0x9c,0xa4,0x72,0xc0,
    0xb7,0xfd,0x93,0x26,0x36,0x3f,0xf7,0xcc,0x34,0xa5,0xe5,0xf1,0x71,0xd8,0x31,0x15,
    0x04,0xc7,0x23,0xc3,0x18,0x96,0x05,0x9a,0x07,0x12,0x80,0xe2,0xeb,0x27,0xb2,0x75,
    0x09,0x83,0x2c,0x1a,0x1b,0x6e,0x5a,0xa0,0x52,0x3b,0xd6,0xb3,0x29,0xe3,0x2f,0x84,
    0x53,0xd1,0x00,0xed,0x20,0xfc,0xb1,0x5b,0x6a,0xcb,0xbe,0x39,0x4a,0x4c,0x58,0xcf,
    0xd0,0xef,0xaa,0xfb,0x43,0x4d,0x33,0x85,0x45,0xf9,0x02,0x7f,0x50,0x3c,0x9f,0xa8,
    0x51,0xa3,0x40,0x8f,0x92,0x9d,0x38,0xf5,0xbc,0xb6,0xda,0x21,0x10,0xff,0xf3,0xd2,
    0xcd,0x0c,0x13,0xec,0x5f,0x97,0x44,0x17,0xc4,0xa7,0x7e,0x3d,0x64,0x5d,0x19,0x73,
    0x60,0x81,0x4f,0xdc,0x22,0x2a,0x90,0x88,0x46,0xee,0xb8,0x14,0xde,0x5e,0x0b,0xdb,
    0xe0,0x32,0x3a,0x0a,0x49,0x06,0x24,0x5c,0xc2,0xd3,0xac,0x62,0x91,0x95,0xe4,0x79,
    0xe7,0xc8,0x37,0x6d,0x8d,0xd5,0x4e,0xa9,0x6c,0x56,0xf4,0xea,0x65,0x7a,0xae,0x08,
    0xba,0x78,0x25,0x2e,0x1c,0xa6,0xb4,0xc6,0xe8,0xdd,0x74,0x1f,0x4b,0xbd,0x8b,0x8a,
    0x70,0x3e,0xb5,0x66,0x48,0x03,0xf6,0x0e,0x61,0x35,0x57,0xb9,0x86,0xc1,0x1d,0x9e,
    0xe1,0xf8,0x98,0x11,0x69,0xd9,0x8e,0x94,0x9b,0x1e,0x87,0xe9,0xce,0x55,0x28,0xdf,
    0x8c,0xa1,0x89,0x0d,0xbf,0xe6,0x42,0x68,0x41,0x99,0x2d,0x0f,0xb0,0x54,0xbb,0x16,
  ];
  final invSbox = List<int>.filled(256, 0);
  for (var i = 0; i < 256; i++) {
    invSbox[sbox[i]] = i;
  }
  int gmul(int a, int b) {
    var p = 0;
    for (var i = 0; i < 8; i++) {
      if ((b & 1) != 0) p ^= a;
      final hi = a & 0x80;
      a = (a << 1) & 0xff;
      if (hi != 0) a ^= 0x1b;
      b >>= 1;
    }
    return p;
  }
  const rcon = [0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1b, 0x36];
  final w = List<int>.from(key);
  for (var i = 4; i < 44; i++) {
    var t = w.sublist((i - 1) * 4, i * 4);
    if (i % 4 == 0) {
      t = [sbox[t[1]] ^ rcon[i ~/ 4 - 1], sbox[t[2]], sbox[t[3]], sbox[t[0]]];
    }
    for (var j = 0; j < 4; j++) {
      w.add(w[(i - 4) * 4 + j] ^ t[j]);
    }
  }
  final s = List<int>.from(cipher);
  for (var j = 0; j < 16; j++) {
    s[j] ^= w[160 + j];
  }
  for (var r = 9; r > 0; r--) {
    final t1 = s[13]; s[13] = s[9]; s[9] = s[5]; s[5] = s[1]; s[1] = t1;
    var t2 = s[2]; s[2] = s[10]; s[10] = t2;
    t2 = s[6]; s[6] = s[14]; s[14] = t2;
    final t3 = s[3]; s[3] = s[7]; s[7] = s[11]; s[11] = s[15]; s[15] = t3;
    for (var j = 0; j < 16; j++) {
      s[j] = invSbox[s[j]] ^ w[r * 16 + j];
    }
    for (var c = 0; c < 4; c++) {
      final i = c * 4;
      final a0 = s[i], a1 = s[i + 1], a2 = s[i + 2], a3 = s[i + 3];
      s[i] = gmul(a0, 14) ^ gmul(a1, 11) ^ gmul(a2, 13) ^ gmul(a3, 9);
      s[i + 1] = gmul(a0, 9) ^ gmul(a1, 14) ^ gmul(a2, 11) ^ gmul(a3, 13);
      s[i + 2] = gmul(a0, 13) ^ gmul(a1, 9) ^ gmul(a2, 14) ^ gmul(a3, 11);
      s[i + 3] = gmul(a0, 11) ^ gmul(a1, 13) ^ gmul(a2, 9) ^ gmul(a3, 14);
    }
  }
  final t1 = s[13]; s[13] = s[9]; s[9] = s[5]; s[5] = s[1]; s[1] = t1;
  var t2 = s[2]; s[2] = s[10]; s[10] = t2;
  t2 = s[6]; s[6] = s[14]; s[14] = t2;
  final t3 = s[3]; s[3] = s[7]; s[7] = s[11]; s[11] = s[15]; s[15] = t3;
  final out = StringBuffer();
  for (var j = 0; j < 16; j++) {
    final plainByte = invSbox[s[j]] ^ w[j] ^ iv[j];
    out.write(plainByte.toRadixString(16).padLeft(2, '0'));
  }
  return out.toString();
}
,caseSensitive:false).firstMatch(token);
      if(width!=null){hasWidth=true;if((int.tryParse(width.group(1)??'')??limit)>limit)tokens[i]='w_$limit';}
    }
    for(var i=1;i<count;i++){if(segments[i].split(',').any((token)=>RegExp(r'^c_',caseSensitive:false).hasMatch(token)))hasCrop=true;}
    if(!hasWidth)tokens.add('${hasCrop?'':'c_limit,'}w_$limit');
    if(!quality)tokens.add('q_auto:eco');
    if(!format)tokens.add('f_auto');
    segments[0]=tokens.join(',');
  }
  return '${match.group(1)}${segments.join('/')}';
}

class _GuardedActionRequest {
  _GuardedActionRequest(this.future);
  final Future<dynamic> future;
}
final Map<String, _GuardedActionRequest> _guardedActionRequests = <String, _GuardedActionRequest>{};

String? _guardedActionKey(String route, dynamic body) {
  final data = body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
  String value(List<String> keys) {
    for (final key in keys) {
      final item = data[key];
      if (item != null && '$item'.isNotEmpty) return '$item';
    }
    return '';
  }
  String? action;
  switch (route) {
    case 'react':
      final kind = value(['kind']);
      if (kind == 'like' || kind == 'rt' || kind == 'bm') action = kind;
      break;
    case 'follow': action = 'follow'; break;
    case 'boostPost': action = 'boost-post'; break;
    case 'adminVerificationAction': action = 'admin-verification'; break;
    case 'adminSponsoredAction': action = 'admin-sponsored'; break;
    default:
      if (route.toLowerCase().contains('bookmark')) action = 'bm';
  }
  if (action == null) return null;
  final id = value(['pid', 'post_id', 'id', 'request_id']);
  final actionValue = value(['action', 'mode']);
  return '$action:$id:$actionValue';
}

class RasanayApi {
  static const String userAgent =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';
  static const String forcedUpdateFallbackUrl =
      'https://nawaaf.com/apk';
  static void Function(Map<String, dynamic> update)? onForcedUpdateRequired;

  static Map<String, String> appClientHeaders(String buildNumber) => {
        'X-Nawa-Client': 'android',
        'X-Nawa-App-Version': buildNumber,
      };

  static Map<String, dynamic>? forcedUpdatePayload(
    int? statusCode,
    dynamic responseBody,
  ) {
    final decoded = decodeResponse(responseBody);
    final isForcedUpdate = statusCode == 426 ||
        (decoded is Map && decoded['code']?.toString() == 'APP_UPDATE_REQUIRED');
    if (!isForcedUpdate) return null;
    final payload = map(decoded);
    payload['code'] = 'APP_UPDATE_REQUIRED';
    final downloadUrl = str(payload['apk_download_url']).trim();
    payload['apk_download_url'] =
        downloadUrl.isEmpty ? forcedUpdateFallbackUrl : downloadUrl;
    return payload;
  }

  RasanayApi._(this._dio, this._cookies, this.accountKey);

  final Dio _dio;
  final PersistCookieJar _cookies;
  final String accountKey;
  String? _csrf;
  final Map<String, int> _imageVersions = <String, int>{};

  static Future<RasanayApi> create({String accountKey = 'default'}) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final dir = await getApplicationSupportDirectory();
    final safeKey = accountKey.toLowerCase().replaceAll(RegExp(r'[^a-z0-9_]'), '_');
    final cookiePath = safeKey == 'default'
        ? '${dir.path}/rasanay-session-cookies'
        : '${dir.path}/rasanay-session-cookies-$safeKey';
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
      headers: {
        'Accept': 'application/json',
        'X-Requested-With': 'fetch',
        'User-Agent': userAgent,
        'Accept-Encoding': 'gzip',
        ...appClientHeaders(packageInfo.buildNumber),
      },
      responseType: ResponseType.plain,
    ));
    dio.interceptors.add(CookieManager(jar));
    dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) async {
          final body = response.data;
          final opts = response.requestOptions;
          if (body is String &&
              body.contains('slowAES.decrypt(') &&
              opts.extra['_if_retried'] != true) {
            final cookieValue = _solveInfinityFreeTestCookie(body);
            if (cookieValue != null) {
              await jar.saveFromResponse(opts.uri, [
                Cookie('__test', cookieValue)..path = '/',
              ]);
              opts.extra['_if_retried'] = true;
              try {
                final retried = await dio.fetch<dynamic>(opts);
                return handler.resolve(retried);
              } on DioException catch (err) {
                return handler.reject(err);
              }
            }
          }
          return handler.next(response);
        },
        onError: (error, handler) {
          final update = forcedUpdatePayload(
            error.response?.statusCode,
            error.response?.data,
          );
          if (update != null) {
            try {
              onForcedUpdateRequired?.call(update);
            } catch (_) {
              // UI notification must never replace the original HTTP error.
            }
          }
          handler.next(error);
        },
      ),
    );
    return RasanayApi._(dio, jar, safeKey);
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

  /// In-memory stale-while-revalidate store; cleared when the account changes.
  final Map<String, dynamic> swr = {};

  int swrEpoch = 0;
  String? _owner;
  void clearSwr() {
    swr.clear();
    swrEpoch++;
  }

  /// Remember posts seen in lists so detail/profile pages can paint at once.
  void _seed(dynamic v) {
    if (v is Map) {
      for (final x in v.values) {
        if (x is List) _seed(x);
      }
    } else if (v is List) {
      for (final e in v) {
        if (e is Map && e['id'] != null && e['user'] is Map) {
          swr['seed:${e['id']}'] = e;
          swr['user:${e['user']['h']}'] = e['user'];
        }
      }
    }
  }

  Future<dynamic> get(String route, [Map<String, dynamic>? query]) async {
    try {
      final response = await _dio.getUri<dynamic>(_url(route, query));
      final result = decodeResponse(response.data);
      if (route == 'session') {
        final id = result is Map ? '${result['id']}' : '';
        if (_owner != null && _owner != id) clearSwr();
        _owner = id;
      }
      _seed(result);
      return result;
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<Map<String, dynamic>> _post(String route, [Map<String, dynamic>? body]) async =>
      map(await send(route, body));

  Future<dynamic> send(String route, [dynamic body]) {
    final key = _guardedActionKey(route, body);
    if (key == null) return _sendUnGuarded(route, body);
    final now = DateTime.now().millisecondsSinceEpoch;
    final previous = _guardedActionRequests[key];
    if (previous != null && now - previous.at < 350) return previous.future;
    final future = _sendUnGuarded(route, body);
    final entry = _GuardedActionRequest(now, future);
    _guardedActionRequests[key] = entry;
    _guardedActionRequests.removeWhere((_, request) => now - request.at > 5000);
    return future;
  }

  Future<dynamic> _sendUnGuarded(String route, [dynamic body]) async {
    if (RegExp('login|logout|switch|account|signup|block|mute', caseSensitive: false)
        .hasMatch(route)) {
      clearSwr();
    }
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
            'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
            if (body is! FormData) 'Content-Type': 'application/json',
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
  Future<Map<String, dynamic>> googleConfig() async =>
      map(await get('googleConfig'));
  Future<dynamic> googleAuth(
    String idToken, {
    String code = '',
    String birthDate = '',
    bool termsAccepted = false,
  }) => send('google_auth', {
    'id_token': idToken,
    if (code.isNotEmpty) 'code': code,
    if (birthDate.isNotEmpty) 'dob': birthDate,
    'terms_accepted': termsAccepted,
  });
  Future<RasanayApi> copySessionToAccount(String handle) async {
    final target = await RasanayApi.create(accountKey: handle);
    try {
      final uri = _url('session');
      final sessionCookies = await _cookies.loadForRequest(uri);
      if (sessionCookies.isEmpty) {
        throw const ApiException('د ګوګل ناسته خوندي نه شوه؛ بیا ننوتل وازمویئ.');
      }
      await target._cookies.saveFromResponse(uri, sessionCookies);
      target._csrf = _csrf;
      return target;
    } catch (_) {
      target.close();
      rethrow;
    }
  }
  Future<dynamic> login(String handle, String password, [String code = '']) =>
      send('login', {'h': handle, 'pw': password, 'code': code});

  Future<bool> twoFactor() async => map(await get('get2fa'))['enabled'] == true;
  Future<void> setTwoFactor(bool enabled, String password) async {
    await send('set2fa', {'enabled': enabled, 'password': password});
  }

  Future<dynamic> sendSignupCode({
    required String name,
    required String handle,
    required String email,
    required String password,
    required bool termsAccepted,
    required String birthDate,
  }) =>
      send('sendSignupCode', {
        'n': name,
        'h': handle,
        'email': email,
        'pw': password,
        'dob': birthDate,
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

  Future<void> savePushToken(String token, {String platform = 'android'}) async {
    final clean = token.trim();
    if (clean.isEmpty) return;
    await send('savePushToken', {'token': clean, 'platform': platform});
  }

  Future<void> removePushToken([String? token]) async {
    await send('removePushToken', {
      if (token != null && token.trim().isNotEmpty) 'token': token.trim(),
    });
  }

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
    List<String>? topics,
    String? topic,
    bool includeMuted = false,
  }) async =>
      map(await get('feedPage', {
        'tab': tab,
        'cursor': cursor,
        if (topic != null) 'topic': topic,
        if (includeMuted) 'include_muted': '1',
        if (topics != null && topics.isNotEmpty) 'topics': topics.join(','),
      }));

  Future<Map<String, dynamic>> feedNew({
    required String tab,
    required int since,
  }) async =>
      map(await get('feed_new', {'tab': tab, 'since': since}));

  Future<Map<String, dynamic>> notificationPoll({
    int afterNotificationId = 0,
    int afterMessageId = 0,
  }) async => map(await get('notificationPoll', {
    'after_notification_id': afterNotificationId,
    'after_message_id': afterMessageId,
  }));

  Future<Map<String, dynamic>> reels() async =>
      map(await get('reels'));

  Future<Map<String, dynamic>> uploadVideo(String filePath, String text, {String replyPolicy = 'everyone', int? durationSeconds, List<String>? taggedUserIds, bool aiGenerated = false, void Function(int sent, int total)? onProgress, CancelToken? cancelToken}) async {
    try {
      final sign = await _post('videoUploadSign', <String, dynamic>{});
      if (sign['configured'] == true && sign['cloud_name'] != null) {
        final cloudName = sign['cloud_name'].toString();
        final form = FormData.fromMap({
          'file': await MultipartFile.fromFile(filePath, filename: filePath.split('/').last),
          'api_key': sign['api_key'].toString(),
          'timestamp': sign['timestamp'].toString(),
          'folder': sign['folder'].toString(),
          'public_id': sign['public_id'].toString(),
          'signature': sign['signature'].toString(),
        });
        final cldRes = await Dio().post<dynamic>(
          'https://api.cloudinary.com/v1_1/$cloudName/video/upload',
          data: form,
          cancelToken: cancelToken,
          onSendProgress: onProgress,
          options: Options(sendTimeout: const Duration(minutes: 5), receiveTimeout: const Duration(minutes: 5)),
        );
        final cldMap = map(decodeResponse(cldRes.data));
        final secureUrl = (cldMap['secure_url'] ?? '').toString();
        if (secureUrl.isNotEmpty) {
          return await _post('postVideoUrl', <String, dynamic>{
            'video_url': secureUrl,
            'text': text,
            'reply_policy': replyPolicy,
            if (aiGenerated) 'content_disclosure': {'ai_generated': true},
            'duration': durationSeconds ?? ((cldMap['duration'] is num) ? (cldMap['duration'] as num).round() : 0),
            if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
          });
        }
      } else if (sign['max_bytes'] is num) {
        final maxB = (sign['max_bytes'] as num).toInt();
        final fileLen = await File(filePath).length();
        if (maxB > 0 && fileLen > maxB) {
          throw ApiException('ویډیو تر ${maxB ~/ (1024 * 1024)} MB لویه ده (د سرور حد).');
        }
      }
    } on ApiException {
      rethrow;
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
    } catch (_) {
      // Fall back to standard PHP upload if direct Cloudinary signing fails
    }
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await csrfToken();
      try {
        final form = FormData.fromMap({
          'text': text,
          'reply_policy': replyPolicy,
          'ai_generated': aiGenerated ? '1' : '0',
          if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': jsonEncode(taggedUserIds),
          'video': await MultipartFile.fromFile(
            filePath,
            filename: filePath.split('/').last,
          ),
        });
        final response = await _dio.postUri<dynamic>(
          _url('uploadVideo'),
          data: form,
          cancelToken: cancelToken,
          onSendProgress: onProgress,
          options: Options(
            sendTimeout: const Duration(minutes: 3),
            receiveTimeout: const Duration(minutes: 3),
            headers: {
              'X-Requested-With': 'fetch',
              'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
            },
          ),
        );
        return map(decodeResponse(response.data));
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
        if (error.response?.statusCode == 401) _csrf = null;
        throw _error(error);
      }
    }
    throw const ApiException('د امنیت نښه تازه نه شوه؛ بیا هڅه وکړئ.');
  }

  Future<Map<String, dynamic>> appUpdateInfo() async =>
      map(await get('appUpdateInfo'));

  Future<Map<String, dynamic>> adminAppUpdate() async =>
      map(await get('adminAppUpdate'));

  Future<void> saveAdminAppUpdate(Map<String, dynamic> settings) async {
    await send('adminAppUpdateSave', settings);
  }

  Future<Map<String, dynamic>> createPost(
    String text,
    List<String> images, {
    String? replyPolicy,
    String? topic,
    String? locationName,
    List<String>? taggedUserIds,
    Map<String, dynamic>? contentDisclosure,
    List<String>? altText,
    List<String>? pollOptions,
    int pollDurationSeconds = 86400,
  }) async =>
      map(await send('post', {
        'text': text,
        if (topic != null && topic.isNotEmpty) 'topic': topic,
        'images': images,
        if (replyPolicy != null && replyPolicy.isNotEmpty) 'reply_policy': replyPolicy,
        if (locationName != null && locationName.isNotEmpty) 'location_name': locationName,
        if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
        if (contentDisclosure != null && contentDisclosure.isNotEmpty) 'content_disclosure': contentDisclosure,
        if (altText != null && altText.any((value) => value.trim().isNotEmpty)) 'alt_text': altText,
        if (pollOptions != null && pollOptions.isNotEmpty) 'poll_options': pollOptions,
        if (pollOptions != null && pollOptions.isNotEmpty) 'poll_duration': pollDurationSeconds,
      }));

  Future<Map<String, dynamic>> votePoll(String postId, String optionId) async =>
      map(await send('pollVote', {'post_id': postId, 'option_id': optionId}));

  Future<Map<String, dynamic>> pollResults(String postId) async =>
      map(await get('pollResults', {'id': postId}));

  Future<Map<String, dynamic>> react(String postId, String kind) async =>
      map(await send('react', {'pid': postId, 'kind': kind}));

  Future<Map<String, dynamic>> mushairaChains({String? cursor}) async =>
      map(await get('mushairaChains', {if (cursor != null) 'cursor': cursor}));
  Future<Map<String, dynamic>> mushairaChain(String id) async =>
      map(await get('mushairaChain', {'id': id}));
  Future<Map<String, dynamic>> mushairaCreate({
    required String title, required String language, required String line,
  }) async => map(await send('mushairaCreate', {
        'title': title, 'language': language, 'line': line,
      }));
  Future<Map<String, dynamic>> mushairaAppend(String chainId, String text) async =>
      map(await send('mushairaAppend', {'chain_id': chainId, 'text': text}));
  Future<Map<String, dynamic>> mushairaLike(String lineId) async =>
      map(await send('mushairaLike', {'line_id': lineId}));

  Future<Map<String, dynamic>> todayPackPreview() async =>
      map(await get('todayPackPreview'));
  Future<Map<String, dynamic>> todayPackDownload() async =>
      map(await get('todayPackDownload'));
  Future<Map<String, dynamic>> offlineActionsSync(
    List<Map<String, dynamic>> actions,
  ) async => map(await send('offlineActionsSync', {'actions': actions}));
  Future<Map<String, dynamic>> pocketCandidates({String source = 'public'}) async =>
      map(await get('pocketCandidates', {'source': source}));
  Future<Map<String, dynamic>> pocketExport(
    List<String> ids, {String source = 'public'}
  ) async => map(await send('pocketExport', {'ids': ids, 'source': source}));

  Future<Map<String, dynamic>> solvedLibrary({
    String query = '', String category = 'all', String status = 'all', String? cursor,
  }) async => map(await get('solvedLibrary', {
        if (query.isNotEmpty) 'q': query,
        if (category != 'all') 'category': category,
        if (status != 'all') 'status': status,
        if (cursor != null) 'cursor': cursor,
      }));
  Future<Map<String, dynamic>> solvedQuestion(String postId) async =>
      map(await get('solvedQuestion', {'post_id': postId}));
  Future<Map<String, dynamic>> questionCreate({
    required String title, required String body, required String category,
  }) async => map(await send('questionCreate', {
        'title': title, 'body': body, 'category': category,
      }));
  Future<Map<String, dynamic>> questionSolve(String postId, String commentId) async =>
      map(await send('questionSolve', {'post_id': postId, 'comment_id': commentId}));
  Future<Map<String, dynamic>> questionReport(
    String postId, {String reason = 'other', String note = ''}
  ) async => map(await send('questionReport', {
        'post_id': postId, 'reason': reason, 'note': note,
      }));


  Future<Map<String, String>> appFonts() async {
    final res = map(await get('appFonts'));
    final raw = map(res['fonts']);
    return raw.map((k, v) => MapEntry(k, (v ?? '').toString()));
  }

  Future<Map<String, String>> adminSaveAppFont(String lang, String fontFamily) async {
    final res = map(await send('adminSaveAppFont', {'lang': lang, 'font_family': fontFamily}));
    final raw = map(res['fonts']);
    return raw.map((k, v) => MapEntry(k, (v ?? '').toString()));
  }

  Future<Map<String, dynamic>?> exploreAd() async {
    final res = map(await get('exploreAd'));
    final ad = res['ad'];
    return ad is Map ? Map<String, dynamic>.from(ad) : null;
  }

  Future<List<dynamic>> adminExploreAds() async =>
      list(map(await get('adminExploreAds'))['items']);

  Future<Map<String, dynamic>> adminSaveExploreAd(
    Map<String, dynamic> fields, {
    String? imagePath,
    String? videoPath,
    void Function(int sent, int total)? onProgress,
  }) async {
    final hasImg = imagePath != null && imagePath.trim().isNotEmpty;
    final hasVid = videoPath != null && videoPath.trim().isNotEmpty;
    final payload = Map<String, dynamic>.from(fields);
    if (hasVid) {
      final ext = videoPath.split('.').last.toLowerCase();
      if (!const ['mp4', 'mov', 'webm', 'm4v'].contains(ext)) {
        throw const ApiException('د اعلان ویډیو باید MP4، MOV، WEBM یا M4V وي.');
      }
      final byteLength = await File(videoPath).length();
      // Video files are sent directly to the signed Cloudinary endpoint below.
      // Never send a video file through InfinityFree PHP multipart uploads,
      // especially above the shared-host 8 MB request limit.
      final signed = map(await get('adminExploreAdVideoUploadSign'));
      final maxBytes = signed['max_bytes'] is num
          ? (signed['max_bytes'] as num).toInt()
          : 50 * 1024 * 1024;
      if (byteLength < 1 || byteLength > maxBytes) {
        final maxMb = (maxBytes / (1024 * 1024)).floor();
        throw ApiException('د اعلان ویډیو تر ' + maxMb.toString() +
            ' MB کوچنۍ وټاکئ، یا د ویډیو لینک وکاروئ.');
      }
      final cloudName = (signed['cloud_name'] ?? '').toString().trim();
      final apiKey = (signed['api_key'] ?? '').toString().trim();
      final folder = (signed['folder'] ?? '').toString().trim();
      final publicId = (signed['public_id'] ?? '').toString().trim();
      final signature = (signed['signature'] ?? '').toString().trim();
      final timestamp = (signed['timestamp'] ?? '').toString().trim();
      if (cloudName.isEmpty ||
          apiKey.isEmpty ||
          folder != 'afghan_rasanay_ads' ||
          !RegExp(r'^video_[a-f0-9]{24}$').hasMatch(publicId) ||
          signature.isEmpty ||
          timestamp.isEmpty) {
        throw const ApiException('د اعلان خوندي اپلوډ لاسلیک ناسم دی؛ بیا هڅه وکړئ.');
      }

      final uploadDio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(minutes: 4),
        receiveTimeout: const Duration(minutes: 3),
        responseType: ResponseType.json,
        headers: const {'Accept': 'application/json'},
      ));
      try {
        final upload = FormData.fromMap({
          'file': await MultipartFile.fromFile(
            videoPath,
            filename: videoPath.split('/').last,
          ),
          'api_key': apiKey,
          'timestamp': timestamp,
          'folder': folder,
          'public_id': publicId,
          'signature': signature,
        });
        final response = await uploadDio.post<dynamic>(
          'https://api.cloudinary.com/v1_1/$cloudName/video/upload',
          data: upload,
          onSendProgress: onProgress,
        );
        final uploaded = response.data is Map
            ? Map<String, dynamic>.from(response.data as Map)
            : <String, dynamic>{};
        final secureUrl = (uploaded['secure_url'] ?? '').toString().trim();
        final uri = Uri.tryParse(secureUrl);
        final pathParts = uri?.pathSegments ?? const <String>[];
        var folderIndex = 3;
        if (pathParts.length > 3 && RegExp(r'^v[0-9]+$').hasMatch(pathParts[3])) {
          folderIndex = 4;
        }
        if (uri == null ||
            uri.scheme != 'https' ||
            uri.host.toLowerCase() != 'res.cloudinary.com' ||
            pathParts.length <= folderIndex + 1 ||
            pathParts[0] != cloudName ||
            pathParts[1] != 'video' ||
            pathParts[2] != 'upload' ||
            pathParts[folderIndex] != folder ||
            pathParts[folderIndex + 1].split('.').first != publicId) {
          throw const ApiException('Cloudinary د اعلان خوندي ویډیو URL بېرته ورنه کړ.');
        }
        payload['video_url'] = secureUrl;
        onProgress?.call(byteLength, byteLength);
      } on DioException catch (error) {
        var detail = _serverErrorMessage(error.response?.data) ?? '';
        if (detail.trim().isEmpty) {
          if (error.response?.statusCode == 413) {
            detail = 'Cloudinary د فایل د اندازې حد رد کړ (HTTP 413).';
          } else if (error.response?.statusCode == 415) {
            detail = 'Cloudinary د ویډیو بڼه نه مني (HTTP 415).';
          } else if (error.type == DioExceptionType.sendTimeout ||
              error.type == DioExceptionType.receiveTimeout) {
            detail = 'د Cloudinary اپلوډ وخت پای ته ورسېد؛ اړیکه وګورئ او بیا هڅه وکړئ.';
          } else if (error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout) {
            detail = 'Cloudinary ته اړیکه جوړه نه شوه؛ انټرنېټ وګورئ.';
          } else {
            detail = error.message ?? 'Cloudinary د ویډیو اپلوډ ناکام کړ.';
          }
        }
        throw ApiException('د اعلان ویډیو اپلوډ ناکام شو: ' + detail,
            statusCode: error.response?.statusCode);
      } finally {
        uploadDio.close(force: true);
      }
    }
    if (hasImg) {
      final form = FormData.fromMap({
        ...payload,
        'image': await MultipartFile.fromFile(
          imagePath,
          filename: imagePath.split('/').last,
        ),
      });
      return map(await send('adminSaveExploreAd', form));
    }
    return map(await send('adminSaveExploreAd', payload));
  }

  Future<void> adminDeleteExploreAd(int id) async {
    await send('adminDeleteExploreAd', {'id': id});
  }

  Future<Map<String, dynamic>> reactComment(String commentId, String kind) async =>
      map(await send('reactComment', {'id': commentId, 'kind': kind}));

  Future<List<dynamic>> postHistory(String postId) async =>
      (map(await get('postHistory', {'pid': postId}))['items'] as List?) ?? const [];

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

  Future<Map<String, dynamic>> comment(
    String postId,
    String text, {
    String? parentId,
    String? img,
  }) async =>
      map(await send('comment', {
        'pid': postId,
        'text': text,
        if (parentId != null) 'parent_id': parentId,
        if (img != null && img.isNotEmpty) 'img': img,
      }));

  Future<void> deleteComment(String id) async {
    await send('deleteComment', {'id': id});
  }

  Future<Map<String, dynamic>> profile(String handle) async =>
      map(await get('profile', {'h': handle}));

  Future<Map<String, dynamic>> profileTab(
    String handle,
    String tab, {
    String? cursor,
  }) async =>
      map(await get('profileTab', {
        'h': handle,
        'tab': tab,
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      }));


  Future<Map<String, dynamic>> mutedWords() async =>
      map(await get('mutedWords'));
  Future<void> saveMutedWords(List<String> words) async {
    await send('saveMutedWords', {'words': words});
  }
  Future<Map<String, dynamic>> starterPacks() async =>
      map(await get('starterPacks'));
  Future<Map<String, dynamic>> followStarterPack(String packId) async =>
      map(await send('followStarterPack', {'pack_id': packId}));
  Future<void> hideReply(String id) async {
    await send('hideReply', {'id': id});
  }
  Future<Map<String, dynamic>> revealReply(String id) async =>
      map(await get('revealReply', {'id': id}));
  Future<Map<String, dynamic>> organizationJobs(String organizationId) async =>
      map(await get('organizationJobs', {'organization_id': organizationId}));
  Future<Map<String, dynamic>> organizationJobSave(Map<String, dynamic> data) async =>
      map(await send('organizationJobSave', data));
  Future<void> organizationJobDelete(String organizationId, String id) async {
    await send('organizationJobDelete', {'organization_id': organizationId, 'id': id});
  }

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

  Future<Map<String, dynamic>> linkPreview(String url) async =>
      map(await get('linkPreview', {'url': url}));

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

  Future<List<dynamic>> bookmarks([int folder = 0]) async =>
      list(await get('bookmarks', {'folder': folder}));
  Future<Map<String, dynamic>> bookmarkFolderInfo() async =>
      map(await get('bookmarkFolders'));
  Future<List<dynamic>> bookmarkFolders() async =>
      list((await bookmarkFolderInfo())['items']);
  Future<void> createFolder(String name) async {
    await send('folderCreate', {'name': name});
  }
  Future<void> setFolder(String postId, int folder) async {
    await send('folderSet', {'pid': postId, 'folder': folder});
  }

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


  Future<List<dynamic>> sponsoredAds() async =>
      list(await get('sponsoredAds'));

  Future<void> boostPost({required String postId, required String paymentReceipt}) async {
    if (paymentReceipt.isEmpty) throw const ApiException('د پوسټ د سپانسر لپاره بانکي رسید اړین دی.');
    await send('boostPost', {'pid': postId, 'target_region': 'افغانستان', 'period': 'month', 'payment_receipt': paymentReceipt});
  }

  Future<Map<String, dynamic>> mentionBoostPost({
    required String postId,
    required String organizationId,
  }) async => map(await send('boostPost', {
        'pid': postId,
        'mode': 'mention',
        'organization_id': organizationId,
      }));

  Future<void> submitSponsoredAd({
    required String text,
    required String paymentReceipt,
    String image = '',
    String linkUrl = '',
  }) async {
    if (paymentReceipt.isEmpty) {
      throw const ApiException('د اعلان لپاره د بانکي تادیې رسید اړین دی.');
    }
    await send('submitSponsoredAd', {
      'text': text,
      'payment_receipt': paymentReceipt,
      if (image.isNotEmpty) 'image': image,
      'link_url': linkUrl,
    });
  }


  Future<Map<String, dynamic>> startLiveSession({
    required String type,
    required String title,
    String description = '',
  }) async => map(await send('startLiveSession', {
    'type': type, 'title': title, 'description': description,
  }));

  Future<List<dynamic>> liveSessions() async => list(await get('liveSessions'));

  Future<Map<String, dynamic>> liveSessionDetail(String id) async =>
      map(await get('liveSessionDetail', {'id': id}));

  Future<Map<String, dynamic>> joinLiveSession(
    String id, {bool anonymous = false}
  ) async => map(await send('joinLiveSession', {
    'id': id, 'anonymous': anonymous,
  }));

  Future<Map<String, dynamic>> requestLiveSessionMic(String id) async =>
      map(await send('requestLiveSessionMic', {'id': id}));

  Future<Map<String, dynamic>> setLiveSessionRole(
    String id, String userId, String role,
  ) async => map(await send('setLiveSessionRole', {
    'id': id, 'user_id': userId, 'role': role,
  }));

  Future<void> setLiveSessionMic(String id, bool enabled) async =>
      send('setLiveSessionMic', {'id': id, 'enabled': enabled});

  Future<void> leaveLiveSession(String id) async =>
      send('leaveLiveSession', {'id': id});

  Future<void> endLiveSession(String id) async =>
      send('endLiveSession', {'id': id});

  Future<List<dynamic>> lists() async => list(await get('lists'));

  Future<Map<String, dynamic>> createList({
    required String name,
    String description = '',
    String visibility = 'private',
  }) async => map(await send('listCreate', {
    'name': name, 'description': description, 'visibility': visibility,
  }));

  Future<void> updateList({
    required String id,
    required String name,
    String description = '',
    String visibility = 'private',
  }) async {
    await send('listUpdate', {
      'id': id, 'name': name, 'description': description, 'visibility': visibility,
    });
  }

  Future<void> deleteList(String id) async =>
      send('listDelete', {'id': id});

  Future<void> pinList(String id, bool pinned) async =>
      send('listPin', {'id': id, 'pinned': pinned});

  Future<List<dynamic>> listMembers(String id) async =>
      list(await get('listMembers', {'id': id}));

  Future<void> addListMember(String id, String handle) async =>
      send('listMemberAdd', {'id': id, 'handle': handle});

  Future<void> removeListMember(String id, String memberId) async =>
      send('listMemberRemove', {'id': id, 'member_id': memberId});

  Future<Map<String, dynamic>> listTimeline(String id, {String? cursor}) async =>
      map(await get('listTimeline', {'id': id, 'cursor': cursor}));


  Future<List<dynamic>> communityMembers(String id) async =>
      list(await get('communityMembers', {'id': id}));

  Future<List<dynamic>> communityBannedMembers(String id) async =>
      list(await get('communityBannedMembers', {'id': id}));

  Future<List<dynamic>> communityJoinRequests(String id) async =>
      list(await get('communityJoinRequests', {'id': id}));

  Future<void> setCommunityJoinApproval(String id, bool enabled) async =>
      send('communityJoinApproval', {'id': id, 'enabled': enabled});

  Future<void> updateCommunityRules(String id, String rules) async =>
      send('communityRulesUpdate', {'id': id, 'rules': rules});

  Future<void> setCommunityRole(String id, String userId, String role) async =>
      send('communityRoleSet', {'id': id, 'user_id': userId, 'role': role});

  Future<void> pinCommunityPost(String id, String postId, bool pinned) async =>
      send('communityPinPost', {'id': id, 'post_id': postId, 'pinned': pinned});

  Future<void> deleteCommunityPost(String id, String postId) async =>
      send('communityPostDelete', {'id': id, 'post_id': postId});

  Future<void> banCommunityMember(String id, String userId, {String reason = ''}) async =>
      send('communityMemberBan', {'id': id, 'user_id': userId, 'reason': reason});

  Future<void> unbanCommunityMember(String id, String userId) async =>
      send('communityMemberUnban', {'id': id, 'user_id': userId});

  Future<void> reviewCommunityJoinRequest(String id, String userId, String decision) async =>
      send('communityJoinRequestReview', {'id': id, 'user_id': userId, 'decision': decision});

  Future<void> moderateSpaceMember(String id, String userId, String action) async =>
      send('spaceModerateMember', {'id': id, 'user_id': userId, 'action': action});

  Future<void> spaceReaction(String id, String emoji) async =>
      send('spaceReaction', {'id': id, 'emoji': emoji});

  Future<List<dynamic>> communities({String query = ''}) async =>
      list(await get('communities', {'q': query}));

  Future<Map<String, dynamic>> createCommunity({
    required String name,
    String description = '',
    String rules = '',
    String visibility = 'public',
    String avatar = '',
    String banner = '',
  }) async => map(await send('createCommunity', {
    'name': name, 'description': description, 'rules': rules,
    'visibility': visibility, 'avatar': avatar, 'banner': banner,
  }));

  Future<void> joinCommunity(String id) async =>
      send('joinCommunity', {'id': id});

  Future<void> leaveCommunity(String id) async =>
      send('leaveCommunity', {'id': id});

  Future<Map<String, dynamic>> communityTimeline(String id, {String? cursor}) async =>
      map(await get('communityTimeline', {'id': id, 'cursor': cursor}));

  Future<void> communityPost(String id, String text) async =>
      send('communityPost', {'id': id, 'text': text});

  Future<Map<String, dynamic>> unreadCounts() async =>
      map(await get('unreadCounts'));

  Future<void> markMessagesRead() async {
    await send('markMessagesRead');
  }

  Future<List<dynamic>> groupChats() async => list(await get('groupChats'));

  Future<Map<String, dynamic>> createGroup({
    required String title,
    required List<String> memberIds,
  }) async => map(await send('groupCreate', {
    'title': title,
    'member_ids': memberIds,
  }));

  Future<Map<String, dynamic>> groupThread(String groupId, {int limit = 100}) async =>
      map(await get('groupThread', {'id': groupId, 'limit': limit.toString()}));

  Future<Map<String, dynamic>> groupSend(
    String groupId,
    String text, {
    String? replyToId,
    Map<String, String>? encryptedFor,
  }) async => map(await send('groupSend', {
    'group_id': groupId,
    'text': text,
    if (replyToId != null && replyToId.isNotEmpty) 'reply_to_id': replyToId,
    if (encryptedFor != null) 'encrypted_for': encryptedFor,
  }));

  Future<void> groupAddMember(String groupId, String userId) async =>
      send('groupAddMember', {'group_id': groupId, 'user_id': userId});

  Future<void> groupRemoveMember(String groupId, String userId) async =>
      send('groupRemoveMember', {'group_id': groupId, 'user_id': userId});

  Future<void> groupLeave(String groupId) async =>
      send('groupLeave', {'group_id': groupId});

  Future<void> groupTransferOwnership(String groupId, String userId) async =>
      send('groupTransferOwnership', {'group_id': groupId, 'user_id': userId});

  Future<void> groupRename(String groupId, String title) async =>
      send('groupRename', {'group_id': groupId, 'title': title});

  Future<Map<String, dynamic>> groupReactMessage(String messageId, String emoji) async =>
      map(await send('groupReactMessage', {'message_id': messageId, 'emoji': emoji}));

  Future<void> groupDeleteMessage(String messageId) async =>
      send('groupDeleteMessage', {'message_id': messageId});

  Future<Map<String, dynamic>> groupE2eeStatus(String groupId) async =>
      map(await get('groupE2eeStatus', {'id': groupId}));

  Future<void> groupSetE2ee(String groupId, bool enabled) async =>
      send('groupE2eeSet', {'group_id': groupId, 'enabled': enabled});

  Future<Map<String, dynamic>> saveDmPublicKey(String publicKey) async =>
      map(await send('dmPublicKeySave', {'public_key': publicKey}));

  Future<Map<String, dynamic>> dmE2eeStatus(String userId) async =>
      map(await get('dmE2eeStatus', {'uid': userId}));

  Future<Map<String, dynamic>> setDmE2ee(String userId, bool enabled) async =>
      map(await send('dmE2eeSet', {'uid': userId, 'enabled': enabled}));

  Future<List<dynamic>> chats() async => list(await get('chats'));

  Future<Map<String, dynamic>> thread(String userId, {int? limit}) async =>
      map(await get('thread', {
        'uid': userId,
        if (limit != null) 'limit': limit.toString(),
      }));

  Future<Map<String, dynamic>> accountNotificationPreference(String accountId) async =>
      map(await get('getAccountNotificationPref', {'account_id': accountId}));

  Future<void> setAccountNotificationPreference(
    String accountId,
    String preference,
  ) async {
    await send('setAccountNotificationPref', {
      'account_id': accountId,
      'preference': preference,
    });
  }

  Future<Map<String, dynamic>> schedulePost({
    required String text,
    required List<String> images,
    required DateTime scheduledAt,
    String? replyPolicy,
    String? topic,
    String? locationName,
    List<String>? taggedUserIds,
    Map<String, dynamic>? contentDisclosure,
    List<String>? altText,
  }) async => map(await send('schedulePost', {
    'text': text,
    'images': images,
    'scheduled_at': scheduledAt.millisecondsSinceEpoch,
    if (topic != null && topic.isNotEmpty) 'topic': topic,
    if (replyPolicy != null && replyPolicy.isNotEmpty) 'reply_policy': replyPolicy,
    if (locationName != null && locationName.isNotEmpty) 'location_name': locationName,
    if (taggedUserIds != null && taggedUserIds.isNotEmpty) 'tagged_user_ids': taggedUserIds,
    if (contentDisclosure != null && contentDisclosure.isNotEmpty) 'content_disclosure': contentDisclosure,
    if (altText != null && altText.any((value) => value.trim().isNotEmpty)) 'alt_text': altText,
  }));

  Future<List<dynamic>> scheduledPosts() async =>
      list(map(await get('listScheduledPosts'))['items']);

  Future<void> deleteScheduledPost(String id) async {
    await send('deleteScheduledPost', {'id': id});
  }

  Future<Map<String, dynamic>> dmPinHash() async =>
      map(await get('getDmPinHash'));

  Future<void> setDmPinHash(String hash) async {
    await send('setDmPinHash', {'dm_pin_hash': hash});
  }

  Future<Map<String, dynamic>> sendDmPinResetCode() async =>
      map(await send('sendDmPinResetCode'));

  Future<void> resetDmPinWithCode(String code, String hash) async {
    await send('resetDmPinWithCode', {'code': code, 'dm_pin_hash': hash});
  }

  Future<Map<String, dynamic>> uploadDmAudio(
    String filePath,
    int durationSeconds,
  ) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await csrfToken();
      try {
        final form = FormData.fromMap({
          'duration': durationSeconds,
          'audio': await MultipartFile.fromFile(
            filePath,
            filename: filePath.split('/').last,
          ),
        });
        final response = await _dio.postUri<dynamic>(
          _url('uploadDmAudio'),
          data: form,
          options: Options(headers: {
            'X-Requested-With': 'fetch',
            'X-CSRF-Token': token, 'X-Nawa-Lang': AppLanguage.current, if (pendingTopic.isNotEmpty) 'X-Nawa-Topic': pendingTopic,
          }),
        );
        return map(decodeResponse(response.data));
      } on DioException catch (error) {
        final responseBody = decodeResponse(error.response?.data);
        final serverMessage = responseBody is Map
            ? responseBody['error']?.toString() ?? ''
            : '';
        final staleCsrf = error.response?.statusCode == 403 &&
            (serverMessage.contains('امنیت نښه') || serverMessage.contains('CSRF'));
        if (attempt == 0 && staleCsrf) {
          _csrf = null;
          continue;
        }
        if (error.response?.statusCode == 401) _csrf = null;
        throw _error(error);
      }
    }
    throw const ApiException('د امنیت نښه تازه نه شوه؛ بیا هڅه وکړئ.');
  }

  Future<void> sendVoiceMessage(
    String userId,
    String filePath,
    int durationSeconds,
  ) async {
    final audio = await uploadDmAudio(filePath, durationSeconds);
    final audioUrl = str(audio['audio_url']);
    if (audioUrl.isEmpty) throw const ApiException('غږیز فایل په سرور کې ونه ساتل شو.');
    await send('send', {
      'uid': userId,
      'text': '',
      'audio_url': audioUrl,
      'audio_duration': integer(audio['audio_duration']),
    });
  }

  Future<void> sendMessage(String userId, String text, {String? replyToId}) async {
    await send('send', {
      'uid': userId,
      'text': text,
      if (replyToId != null && replyToId.isNotEmpty) 'reply_to_id': replyToId,
    });
  }

  Future<Map<String, dynamic>> reactMessage(String messageId, String emoji) async =>
      map(await send('reactMessage', {'id': messageId, 'emoji': emoji}));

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

  Future<Map<String, dynamic>> accountData(String password) async =>
      map(await send('accountData', {'password': password}));

  Future<Map<String, dynamic>> deactivateAccount(String password) async =>
      map(await send('deactivateAccount', {
        'password': password,
        'confirm': 'DEACTIVATE',
      }));

  Future<void> relevanceFeedback(String postId, bool relevant) async {
    await send('relevanceFeedback', {
      'post_id': postId,
      'relevant': relevant,
    });
  }

  Future<Map<String, dynamic>> updateProfile(
    Map<String, dynamic> values,
  ) async {
    final result = map(await send('update', values));
    clearSwr();
    return result;
  }

  Future<Map<String, dynamic>> updateAccount({
    required String name,
    required String handle,
    String? email,
    bool clearEmail = false,
    String? currentPassword,
  }) async =>
      map(await send('updateAccount', {
        'name': name,
        'handle': handle,
        if (email != null) 'email': email,
        'clear_email': clearEmail,
        if (currentPassword != null && currentPassword.isNotEmpty)
          'current_password': currentPassword,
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


  Future<Map<String, dynamic>> organizationAffiliations() async =>
      map(await get('organizationAffiliations'));

  Future<Map<String, dynamic>> organizationBenefits({String? organizationId}) async =>
      map(await get('orgBenefits', {
        if (organizationId != null && organizationId.trim().isNotEmpty)
          'organization_id': organizationId.trim(),
      }));

  Future<Map<String, dynamic>> organizationHandleRequest({
    required String organizationId,
    required String requestedHandle,
    String note = '',
  }) async => map(await send('orgHandleRequest', {
        'organization_id': organizationId,
        'requested_handle': requestedHandle.trim().replaceFirst(RegExp(r'^@'), ''),
        'note': note,
      }));

  Future<Map<String, dynamic>> organizationImpersonationReport({
    required String organizationId,
    required String targetHandle,
    String note = '',
  }) async => map(await send('orgImpersonationReport', {
        'organization_id': organizationId,
        'target_handle': targetHandle.trim().replaceFirst(RegExp(r'^@'), ''),
        'note': note,
      }));

  Future<Map<String, dynamic>> adminOrganizationBenefitsList() async =>
      map(await get('adminOrgBenefitsList'));

  Future<void> adminOrganizationBenefitsUpdate(Map<String, dynamic> values) async =>
      send('adminOrgBenefitsUpdate', values);

  Future<List<dynamic>> adminOrganizationReReviews() async =>
      list(await get('adminOrganizationReReviews'));

  Future<void> adminOrganizationReReviewAction({
    required String userId,
    required String action,
    String note = '',
  }) async => send('adminOrganizationReReviewAction', {
        'user_id': userId,
        'action': action,
        'note': note,
      });

  Future<List<dynamic>> adminOrganizationImpersonationReports() async =>
      list(await get('adminOrgImpersonationReports'));

  Future<void> adminOrganizationImpersonationAction({
    required String id,
    required String action,
    String note = '',
  }) async => send('adminOrgImpersonationAction', {
        'id': id,
        'action': action,
        'note': note,
      });

  Future<List<dynamic>> adminOrganizationHandleRequests() async =>
      list(await get('adminOrgHandleRequests'));

  Future<void> adminOrganizationHandleAction({
    required String id,
    required String action,
    String note = '',
  }) async => send('adminOrgHandleAction', {
        'id': id,
        'action': action,
        'note': note,
      });

  Future<void> setIdVerificationOptIn(bool enabled) async =>
      send('idVerificationOptIn', {'enabled': enabled});

  Future<Map<String, dynamic>> organizationAffiliationHistory({
    required String organizationId,
    String? userId,
  }) async => map(await get('organizationAffiliationHistory', {
        'organization_id': organizationId,
        if (userId != null && userId.trim().isNotEmpty) 'user_id': userId.trim(),
      }));

  Future<Map<String, dynamic>> organizationInvite({
    required String organizationId,
    required String handle,
    String note = '',
  }) async => map(await send('organizationInvite', {
        'organization_id': organizationId,
        'handle': handle,
        'note': note,
      }));

  Future<void> organizationInviteDecision({
    required String id,
    required String decision,
  }) async => send('organizationInviteDecision', {
        'id': id,
        'decision': decision,
      });

  Future<void> organizationInviteCancel(String id) async =>
      send('organizationInviteCancel', {'id': id});

  Future<void> organizationAffiliateRemove({
    required String organizationId,
    required String userId,
  }) async => send('organizationAffiliateRemove', {
        'organization_id': organizationId,
        'user_id': userId,
      });

  Future<void> organizationLeave() async => send('organizationLeave', {});

  Future<void> organizationMemberRole({
    required String organizationId,
    required String userId,
    required String role,
  }) async => send('organizationMemberRole', {
        'organization_id': organizationId,
        'user_id': userId,
        'role': role,
      });

  Future<Map<String, dynamic>> creatorReadiness() async =>
      map(await get('creatorReadiness'));

  Future<Map<String, dynamic>> creatorDashboard() async =>
      map(await get('creatorDashboard'));

  Future<Map<String, dynamic>> creatorTip({
    required String creatorId, required int amountAfN,
    required String receiptDataUri, String note = '',
  }) async => map(await send('creatorTip', {
    'creator_id': creatorId, 'amount_afn': amountAfN,
    'payment_receipt': receiptDataUri, 'note': note,
  }));

  Future<Map<String, dynamic>> creatorSubscribe({
    required String creatorId, required String plan, required int amountAfN,
    required String receiptDataUri,
  }) async => map(await send('creatorSubscribe', {
    'creator_id': creatorId, 'plan': plan, 'amount_afn': amountAfN,
    'payment_receipt': receiptDataUri,
  }));

  Future<Map<String, dynamic>> creatorPayoutRequest({
    required int amountAfN, required String method, required String destinationDetails,
  }) async => map(await send('creatorPayoutRequest', {
    'amount_afn': amountAfN, 'method': method, 'destination_details': destinationDetails,
  }));

  Future<Map<String, dynamic>> adminCreatorQueue() async =>
      map(await get('adminCreatorQueue'));

  Future<void> reviewCreatorPayment({
    required String type, required String id, required String decision, String note = '',
  }) async => send('creatorPaymentReview', {
    'type': type, 'id': id, 'decision': decision, 'note': note,
  });

  Future<void> reviewCreatorPayout({
    required String id, required String action, String note = '',
  }) async => send('creatorPayoutReview', {
    'id': id, 'action': action, 'note': note,
  });

  Future<dynamic> verificationStatus() => get('verificationStatus');

  Future<Map<String, dynamic>> myAppeal() async => map(await get('myAppeal'));

  Future<void> submitAppeal(
    String text, {
    String? username,
    String? email,
    String? idImage,
  }) async {
    await send('submitAppeal', {
      'text': text,
      if (username != null && username.trim().isNotEmpty)
        'username': username.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (idImage != null && idImage.isNotEmpty) 'id_image': idImage,
    });
  }

  Future<void> requestVerification(
    String name,
    String category,
    String links, {
    String details = '',
    String tier = 'blue',
    String period = 'month',
    String? paymentReceipt,
    String? idImage,
    String? registrationDocument,
    String? authorityDocument,
    String organizationEmail = '',
    String websiteUrl = '',
    String parentOrganizationHandle = '',
    bool idVerificationOptIn = false,
  }) async {
    if (!const {'blue', 'gold', 'gray'}.contains(tier)) {
      throw const ApiException('د تایید نښې کچه ناسم انتخاب شوی.');
    }
    if (tier != 'blue' && (paymentReceipt == null || paymentReceipt.isEmpty)) {
      throw const ApiException('د Gold/Gray تایید لپاره د بانکي تادیې رسید اړین دی.');
    }
    if (tier != 'blue' && (idImage == null || idImage.isEmpty || authorityDocument == null || authorityDocument.isEmpty)) {
      throw const ApiException('د استازي پېژندپاڼه او د صلاحیت سند اړین دي.');
    }
    if ((tier == 'gold' && category == 'organization' ||
            tier == 'gray' && const {'government_organization','multilateral_organization'}.contains(category)) &&
        (registrationDocument == null || registrationDocument.isEmpty)) {
      throw const ApiException('د سازمان د ثبت یا جواز سند اړین دی.');
    }
    if (tier != 'blue' && (organizationEmail.trim().isEmpty || websiteUrl.trim().isEmpty)) {
      throw const ApiException('د سازمان رسمي برېښنالیک او وېبپاڼه ولیکئ.');
    }
    await send('requestVerification', {
      'full_name': name,
      'category': category,
      'proof_links': links,
      'details': details,
      'tier': tier,
      'period': period,
      'organization_email': organizationEmail.trim(),
      'website_url': websiteUrl.trim(),
      'parent_organization_handle': parentOrganizationHandle.trim(),
      'id_verification_opt_in': idVerificationOptIn,
      if (paymentReceipt != null && paymentReceipt.isNotEmpty)
        'payment_receipt': paymentReceipt,
      if (idImage != null && idImage.isNotEmpty) 'id_image': idImage,
      if (registrationDocument != null && registrationDocument.isNotEmpty)
        'registration_document': registrationDocument,
      if (authorityDocument != null && authorityDocument.isNotEmpty)
        'authority_document': authorityDocument,
    });
  }

  /// Admin lists show decided items older than 7 days when this is on.
  bool adminArchived = false;
  /// Topic for the video being published.
  String pendingTopic = '';
  Map<String, String> get _archiveQuery => adminArchived ? {'archived': '1'} : {};

  Future<List<dynamic>> adminReports() async =>
      list(await get('adminReports', _archiveQuery));

  Future<List<dynamic>> adminAppeals() async =>
      list(await get('adminAppeals', _archiveQuery));

  Future<void> adminAppealAction({
    required String id,
    required String action,
    String note = '',
  }) async {
    await send('adminAppealAction', {'id': id, 'action': action, 'note': note});
  }

  Future<List<dynamic>> adminUsers(String query) async =>
      list(await get('adminUsers', {'q': query}));

  Future<List<dynamic>> adminVerifications() async =>
      list(await get('adminVerifications', _archiveQuery));

  Future<List<dynamic>> adminDeletionRequests() async =>
      list(await get('adminDeletionRequests'));

  Future<List<dynamic>> adminSponsoredAds() async =>
      list(await get('adminSponsoredAds', _archiveQuery));

  Future<void> adminDeletionAction({
    required String id,
    required String action,
    String reason = '',
    bool identityConfirmed = false,
  }) async {
    await send('adminDeletionAction', {
      'id': id,
      'action': action,
      'reason': reason,
      'identity_confirmed': identityConfirmed,
    });
  }

  Future<void> adminSponsoredAction({
    required String id,
    required String action,
    String note = '',
  }) async {
    await send('adminSponsoredAction', {
      'id': id,
      'action': action,
      'note': note,
    });
  }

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
    String? tier,
    String? organizationId,
    bool identityConfirmed = false,
  }) async {
    await send('adminUserAction', {
      'id': userId,
      'action': action,
      'reason': reason,
      'days': days,
      if (role != null) 'role': role,
      if (tier != null) 'tier': tier,
      if (organizationId != null) 'organization_id': organizationId,
      if (identityConfirmed) 'identity_confirmed': true,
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

  Future<Uint8List> adminVerificationImage(String requestId) async {
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminVerificationFile', {'id': requestId}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<Uint8List> adminVerificationDocument(
    String requestId, {String type = 'registration'}) async {
    if (!const {'registration', 'authority'}.contains(type)) {
      throw const ApiException('د تایید سند ډول ناسم دی.');
    }
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminVerificationDocument', {'id': requestId, 'type': type}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  Future<void> organizationSponsorBadge({
    required String organizationId, required bool enabled,
  }) async {
    await send('organizationSponsorBadge', {
      'organization_id': organizationId, 'enabled': enabled,
    });
  }

  Future<Uint8List> adminPaymentReceipt(
    String requestId, {
    String type = 'verification',
  }) async {
    if (!const {'verification', 'sponsored', 'creator_tip', 'creator_subscription'}.contains(type)) {
      throw const ApiException('د تادیې رسید ډول ناسم دی.');
    }
    try {
      final response = await _dio.getUri<List<int>>(
        _url('adminPaymentReceipt', {'id': requestId, 'type': type}),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const <int>[]);
    } on DioException catch (error) {
      throw _error(error);
    }
  }

  String _rawImageUrl(String path) {
    final parsed = Uri.tryParse(path);
    if (parsed != null && parsed.hasScheme) return path;
    final base = Uri.parse(apiBaseUrl);
    return base.resolve(path.startsWith('/') ? path.substring(1) : path).toString();
  }

  String imageUrl(String? path) {
    if (path == null || path.trim().isEmpty) return '';
    final raw = path.trim();
    final resolved = _rawImageUrl(raw);
    final version = _imageVersions[raw];
    if (version == null) return resolved;
    final uri = Uri.tryParse(resolved);
    if (uri == null) return resolved;
    final query = Map<String, String>.from(uri.queryParameters)
      ..['nawa_image_v'] = version.toString();
    return uri.replace(queryParameters: query).toString();
  }

  /// Evict the previous URL and give overwritten media a fresh URL immediately.
  Future<void> invalidateProfileImages(Iterable<String?> paths) async {
    final unique = paths
        .whereType<String>()
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet();
    for (final path in unique) {
      final previousUrl = _rawImageUrl(path);
      _imageVersions[path] = DateTime.now().microsecondsSinceEpoch;
      final refreshedUrl = imageUrl(path);
      await Future.wait([
        invalidateDiskCachedImage(previousUrl),
        invalidateDiskCachedImage(refreshedUrl),
      ]);
    }
  }

  String videoUrl(String? path) => resolveVideoUrl(path);

  static String resolveVideoUrl(String? path) {
    final value = path?.trim() ?? '';
    if (value.isEmpty) return '';
    final parsed = Uri.tryParse(value);
    final base = Uri.parse(apiBaseUrl);
    if (parsed != null && parsed.hasScheme) {
      // Some shared hosts return their own HTTP URL behind an HTTPS proxy.
      // Upgrade same-host media URLs so Android does not reject cleartext.
      if (parsed.scheme.toLowerCase() == 'http' &&
          parsed.host.toLowerCase() == base.host.toLowerCase()) {
        return parsed.replace(scheme: 'https').toString();
      }
      return value;
    }
    return base.resolve(value.startsWith('/') ? value.substring(1) : value).toString();
  }

  Future<Map<String, String>> videoHeaders(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return const <String, String>{};
    }
    final base = Uri.tryParse(apiBaseUrl);
    final sameOrigin = base != null &&
        uri.host.toLowerCase() == base.host.toLowerCase() &&
        uri.port == base.port;
    try {
      final cookies = sameOrigin
          ? await _cookies.loadForRequest(uri)
          : const <Cookie>[];
      return {
        'User-Agent': userAgent,
        'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
        // Keep byte-range requests uncompressed for ExoPlayer/AVPlayer.
        'Accept-Encoding': 'identity',
        if (sameOrigin)
          'Referer': base.replace(path: '/', query: null, fragment: null).toString(),
        if (sameOrigin && cookies.isNotEmpty)
          'Cookie': cookies.map((cookie) => '${cookie.name}=${cookie.value}').join('; '),
      };
    } catch (_) {
      return {
        'User-Agent': userAgent,
        'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
        'Accept-Encoding': 'identity',
      };
    }
  }

  Future<File> downloadVideoToCache(String url) async {
    final uri = Uri.parse(url);
    final dir = await getTemporaryDirectory();
    final cacheDir = Directory('${dir.path}/nawa_video_cache');
    await cacheDir.create(recursive: true);
    final key = uri.toString().hashCode.toUnsigned(32).toRadixString(16);
    final ext = uri.path.toLowerCase().endsWith('.mov') ? 'mov' : 'mp4';
    final file = File('${cacheDir.path}/vid_$key.$ext');
    if (await file.exists() && await file.length() > 1024) {
      return file;
    }
    final response = await _dio.getUri<List<int>>(
      uri,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 60),
        headers: {
          'Accept': 'video/mp4,video/*;q=0.9,*/*;q=0.8',
          'Accept-Encoding': 'identity',
        },
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.length < 256) {
      throw const ApiException('د ویډیو فایل خالي یا ناسم دی.');
    }
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<File> downloadAudioToCache(String url) async {
    final uri = Uri.parse(url);
    final dir = await getTemporaryDirectory();
    final cacheDir = Directory('${dir.path}/nawa_audio_cache');
    await cacheDir.create(recursive: true);
    final key = uri.toString().hashCode.toUnsigned(32).toRadixString(16);
    final lower = uri.path.toLowerCase();
    final ext = lower.endsWith('.aac')
        ? 'aac'
        : lower.endsWith('.mp3')
            ? 'mp3'
            : lower.endsWith('.ogg')
                ? 'ogg'
                : lower.endsWith('.wav')
                    ? 'wav'
                    : 'm4a';
    final file = File('${cacheDir.path}/aud_$key.$ext');
    if (await file.exists() && await file.length() > 128) {
      return file;
    }
    final response = await _dio.getUri<List<int>>(
      uri,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(seconds: 45),
        headers: {
          'Accept': 'audio/*,*/*;q=0.8',
          'Accept-Encoding': 'identity',
        },
      ),
    );
    final bytes = response.data;
    if (bytes == null || bytes.length < 128) {
      throw const ApiException('غږیز فایل خالي یا ناسم دی.');
    }
    final head = utf8.decode(bytes.take(200).toList(), allowMalformed: true).toLowerCase();
    if (head.contains('<html') || head.contains('slowaes.decrypt')) {
      throw const ApiException('سرور غږیز فایل ته مستقیم لاسرسی نه ورکوي.');
    }
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  void close() => _dio.close(force: true);

  String? _serverErrorMessage(dynamic value, [int depth = 0]) {
    if (value == null || depth > 4) return null;
    final decoded = decodeResponse(value);
    if (decoded is String) {
      final message = decoded.trim();
      if (message.isEmpty || message.startsWith('<')) return null;
      return message;
    }
    if (decoded is List) {
      for (final item in decoded) {
        final message = _serverErrorMessage(item, depth + 1);
        if (message != null) return message;
      }
      return null;
    }
    if (decoded is Map) {
      final serverError = decoded['error'];
      if (serverError is Map) {
        for (final key in const ['message', 'detail', 'description', 'reason']) {
          final message = _serverErrorMessage(serverError[key], depth + 1);
          if (message != null) return message;
        }
      }
      for (final key in const ['detail', 'description', 'error_description', 'message', 'reason']) {
        final message = _serverErrorMessage(decoded[key], depth + 1);
        if (message != null) return message;
      }
      if (serverError is String && serverError.trim().isNotEmpty) {
        return serverError.trim();
      }
      final nested = _serverErrorMessage(serverError, depth + 1);
      if (nested != null) return nested;
      final errors = _serverErrorMessage(decoded['errors'], depth + 1);
      if (errors != null) return errors;
    }
    return null;
  }

  ApiException _error(DioException error) {
    final status = error.response?.statusCode;
    final body = decodeResponse(error.response?.data);
    final serverMessage = _serverErrorMessage(body);
    if (serverMessage != null) {
      return ApiException(serverMessage, statusCode: status);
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
      if (RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(token)) {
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


String? _solveInfinityFreeTestCookie(String html) {
  final matches = RegExp(
    r'toNumbers\("([0-9a-fA-F]{32})"\)',
  ).allMatches(html).toList();
  if (matches.length < 3) return null;
  final key = _hexToBytes(matches[0].group(1)!);
  final iv = _hexToBytes(matches[1].group(1)!);
  final cipher = _hexToBytes(matches[2].group(1)!);
  return _aes128CbcDecryptHex(cipher, key, iv);
}

List<int> _hexToBytes(String hex) => [
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
];

String _aes128CbcDecryptHex(List<int> cipher, List<int> key, List<int> iv) {
  const sbox = <int>[
    0x63,0x7c,0x77,0x7b,0xf2,0x6b,0x6f,0xc5,0x30,0x01,0x67,0x2b,0xfe,0xd7,0xab,0x76,
    0xca,0x82,0xc9,0x7d,0xfa,0x59,0x47,0xf0,0xad,0xd4,0xa2,0xaf,0x9c,0xa4,0x72,0xc0,
    0xb7,0xfd,0x93,0x26,0x36,0x3f,0xf7,0xcc,0x34,0xa5,0xe5,0xf1,0x71,0xd8,0x31,0x15,
    0x04,0xc7,0x23,0xc3,0x18,0x96,0x05,0x9a,0x07,0x12,0x80,0xe2,0xeb,0x27,0xb2,0x75,
    0x09,0x83,0x2c,0x1a,0x1b,0x6e,0x5a,0xa0,0x52,0x3b,0xd6,0xb3,0x29,0xe3,0x2f,0x84,
    0x53,0xd1,0x00,0xed,0x20,0xfc,0xb1,0x5b,0x6a,0xcb,0xbe,0x39,0x4a,0x4c,0x58,0xcf,
    0xd0,0xef,0xaa,0xfb,0x43,0x4d,0x33,0x85,0x45,0xf9,0x02,0x7f,0x50,0x3c,0x9f,0xa8,
    0x51,0xa3,0x40,0x8f,0x92,0x9d,0x38,0xf5,0xbc,0xb6,0xda,0x21,0x10,0xff,0xf3,0xd2,
    0xcd,0x0c,0x13,0xec,0x5f,0x97,0x44,0x17,0xc4,0xa7,0x7e,0x3d,0x64,0x5d,0x19,0x73,
    0x60,0x81,0x4f,0xdc,0x22,0x2a,0x90,0x88,0x46,0xee,0xb8,0x14,0xde,0x5e,0x0b,0xdb,
    0xe0,0x32,0x3a,0x0a,0x49,0x06,0x24,0x5c,0xc2,0xd3,0xac,0x62,0x91,0x95,0xe4,0x79,
    0xe7,0xc8,0x37,0x6d,0x8d,0xd5,0x4e,0xa9,0x6c,0x56,0xf4,0xea,0x65,0x7a,0xae,0x08,
    0xba,0x78,0x25,0x2e,0x1c,0xa6,0xb4,0xc6,0xe8,0xdd,0x74,0x1f,0x4b,0xbd,0x8b,0x8a,
    0x70,0x3e,0xb5,0x66,0x48,0x03,0xf6,0x0e,0x61,0x35,0x57,0xb9,0x86,0xc1,0x1d,0x9e,
    0xe1,0xf8,0x98,0x11,0x69,0xd9,0x8e,0x94,0x9b,0x1e,0x87,0xe9,0xce,0x55,0x28,0xdf,
    0x8c,0xa1,0x89,0x0d,0xbf,0xe6,0x42,0x68,0x41,0x99,0x2d,0x0f,0xb0,0x54,0xbb,0x16,
  ];
  final invSbox = List<int>.filled(256, 0);
  for (var i = 0; i < 256; i++) {
    invSbox[sbox[i]] = i;
  }
  int gmul(int a, int b) {
    var p = 0;
    for (var i = 0; i < 8; i++) {
      if ((b & 1) != 0) p ^= a;
      final hi = a & 0x80;
      a = (a << 1) & 0xff;
      if (hi != 0) a ^= 0x1b;
      b >>= 1;
    }
    return p;
  }
  const rcon = [0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1b, 0x36];
  final w = List<int>.from(key);
  for (var i = 4; i < 44; i++) {
    var t = w.sublist((i - 1) * 4, i * 4);
    if (i % 4 == 0) {
      t = [sbox[t[1]] ^ rcon[i ~/ 4 - 1], sbox[t[2]], sbox[t[3]], sbox[t[0]]];
    }
    for (var j = 0; j < 4; j++) {
      w.add(w[(i - 4) * 4 + j] ^ t[j]);
    }
  }
  final s = List<int>.from(cipher);
  for (var j = 0; j < 16; j++) {
    s[j] ^= w[160 + j];
  }
  for (var r = 9; r > 0; r--) {
    final t1 = s[13]; s[13] = s[9]; s[9] = s[5]; s[5] = s[1]; s[1] = t1;
    var t2 = s[2]; s[2] = s[10]; s[10] = t2;
    t2 = s[6]; s[6] = s[14]; s[14] = t2;
    final t3 = s[3]; s[3] = s[7]; s[7] = s[11]; s[11] = s[15]; s[15] = t3;
    for (var j = 0; j < 16; j++) {
      s[j] = invSbox[s[j]] ^ w[r * 16 + j];
    }
    for (var c = 0; c < 4; c++) {
      final i = c * 4;
      final a0 = s[i], a1 = s[i + 1], a2 = s[i + 2], a3 = s[i + 3];
      s[i] = gmul(a0, 14) ^ gmul(a1, 11) ^ gmul(a2, 13) ^ gmul(a3, 9);
      s[i + 1] = gmul(a0, 9) ^ gmul(a1, 14) ^ gmul(a2, 11) ^ gmul(a3, 13);
      s[i + 2] = gmul(a0, 13) ^ gmul(a1, 9) ^ gmul(a2, 14) ^ gmul(a3, 11);
      s[i + 3] = gmul(a0, 11) ^ gmul(a1, 13) ^ gmul(a2, 9) ^ gmul(a3, 14);
    }
  }
  final t1 = s[13]; s[13] = s[9]; s[9] = s[5]; s[5] = s[1]; s[1] = t1;
  var t2 = s[2]; s[2] = s[10]; s[10] = t2;
  t2 = s[6]; s[6] = s[14]; s[14] = t2;
  final t3 = s[3]; s[3] = s[7]; s[7] = s[11]; s[11] = s[15]; s[15] = t3;
  final out = StringBuffer();
  for (var j = 0; j < 16; j++) {
    final plainByte = invSbox[s[j]] ^ w[j] ^ iv[j];
    out.write(plainByte.toRadixString(16).padLeft(2, '0'));
  }
  return out.toString();
}
