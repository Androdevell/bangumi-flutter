import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

import '../network/cookie_session_client.dart';
import '../network/bounded_response.dart';
import '../app_identity.dart';
import 'auth_models.dart';
import 'secure_vault.dart';

class AuthService extends ChangeNotifier {
  AuthService({
    required http.Client client,
    required PersistentCookieStore cookies,
    required SecureVault vault,
    String appId = const String.fromEnvironment('BGM_OAUTH_APP_ID'),
    String appSecret = const String.fromEnvironment('BGM_OAUTH_APP_SECRET'),
  }) : _client = client,
       _cookies = cookies,
       _vault = vault,
       _appId = appId,
       _appSecret = appSecret;

  static const _userStorageKey = 'bangumi.auth.user.v1';
  static const _tokenStorageKey = 'bangumi.auth.token.v1';
  static const sessionStorageKey = 'bangumi.auth.session.v2';
  static const _callback = 'http://localhost/callback';
  static const _userAgent = browserUserAgent;

  final http.Client _client;
  final PersistentCookieStore _cookies;
  final SecureVault _vault;
  final String _appId;
  final String _appSecret;

  AuthUser? _user;
  AuthToken? _token;
  String? _tokenAppId;
  bool get _configured => _appId.isNotEmpty && _appSecret.isNotEmpty;
  static const _invalidApp = AuthException(
    'Bangumi 无法识别当前应用，请安装配置有效的 OAuth 版本后重新登录',
  );

  static bool isMissingAppError(String body) {
    const codes = {
      'app_nonexistence',
      'app_nonoxistence',
      'app_nonexist',
      'app_not_found',
    };
    bool matches(Object? value) =>
        value is String && codes.contains(value.trim().toLowerCase());
    if (matches(body)) return true;
    if (!body.trimLeft().startsWith('{')) return false;
    try {
      final data = jsonDecode(body);
      return data is Map &&
          [
            'error',
            'message',
            'detail',
            'title',
            'code',
          ].any((key) => matches(data[key]));
    } on FormatException {
      return false;
    }
  }

  Future<bool>? _refreshing;
  int _sessionGeneration = 0;
  Future<void> _storageOperations = Future.value();

  AuthUser? get user => _user;
  bool get isLoggedIn => _user != null && _token != null;
  int get sessionEpoch => _sessionGeneration;

  /// 仅刷新已确认的本人资料，不改变账号身份或会话代次。
  Future<void> updateProfileIdentity({
    required String username,
    required String nickname,
    required String avatarUrl,
  }) async {
    final user = _user;
    final generation = _sessionGeneration;
    if (user == null || user.username != username) return;
    _user = AuthUser(
      id: user.id,
      username: user.username,
      nickname: nickname,
      avatarUrl: avatarUrl.isEmpty ? user.avatarUrl : avatarUrl,
      formHash: user.formHash,
    );
    await _persistCredentials(generation);
    if (generation == _sessionGeneration) notifyListeners();
  }

  Future<void> initialize() async {
    String? storedAppId;
    String? storedUser;
    String? storedToken;
    try {
      final combined = await _vault.read(sessionStorageKey);
      if (combined != null) {
        final record = jsonDecode(combined) as Map;
        if (record['version'] != 2) return;
        if (record['signedOut'] == true) {
          _user = null;
          _token = null;
          return;
        }
        storedAppId = record['appId'] as String?;
        storedUser = jsonEncode(record['user']);
        storedToken = jsonEncode(record['token']);
      } else {
        storedUser = await _vault.read(_userStorageKey);
        storedToken = await _vault.read(_tokenStorageKey);
      }
    } on Object {
      debugPrint('安全存储暂不可用，保留已保存的凭据');
      return;
    }
    try {
      if (storedUser != null && storedToken != null) {
        final user = AuthUser.fromJson(
          Map<String, dynamic>.from(jsonDecode(storedUser) as Map),
        );
        final token = AuthToken.fromJson(
          Map<String, dynamic>.from(jsonDecode(storedToken) as Map),
        );
        if (user.username.isEmpty ||
            token.accessToken.isEmpty ||
            token.refreshToken.isEmpty ||
            (user.id > 0 && token.userId > 0 && user.id != token.userId)) {
          throw const FormatException('无效的已保存登录凭据');
        }
        if (!_configured && Platform.isIOS) return;
        _user = user;
        _tokenAppId = storedAppId;
        _token = token;
      }
    } on Object {
      debugPrint('已保存的会话无法确认，保留原始记录以供重新验证');
    }
  }

  Future<LoginChallenge> beginLogin({String? expectedUsername}) async {
    if (!_configured) {
      throw const AuthException('当前构建未配置 Bangumi OAuth，请通过 dart-define 提供应用凭据');
    }
    final generation = _sessionGeneration;
    final response = await _request('GET', _webUri('login'));
    _requireSuccess(response, '加载登录页面失败');
    final document = html.parse(_responseText(response));
    final loginForm = document.querySelector('#loginForm');

    if (loginForm == null) {
      final existingUser = _parseUser(document);
      if (existingUser != null) {
        _checkExpectedUser(existingUser, expectedUsername);
        await _completeLogin(existingUser, generation);
        return const LoginChallenge({});
      }
      throw const AuthException('登录页面格式发生变化，请稍后重试');
    }

    final fields = <String, String>{};
    for (final input in loginForm.querySelectorAll('input')) {
      final name = input.attributes['name']?.trim() ?? '';
      if (name.isNotEmpty) fields[name] = input.attributes['value'] ?? '';
    }
    fields.putIfAbsent('referer', () => 'https://bgm.tv/');
    fields.putIfAbsent('dreferer', () => 'https://bgm.tv/');
    // 网页勾选 cookietime=0 表示不保存登录；保留网页默认长效登录行为。
    fields.remove('cookietime');
    return LoginChallenge(fields);
  }

  Future<Uint8List> loadCaptcha() async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final response = await _request(
      'GET',
      _webUri('signup/captcha').replace(query: '$timestamp'),
      headers: {HttpHeaders.acceptHeader: 'image/avif,image/webp,image/*,*/*'},
    );
    _requireSuccess(response, '获取验证码失败');
    return response.bodyBytes;
  }

  Future<void> login({
    required String email,
    required String password,
    required String captcha,
    required LoginChallenge challenge,
    String? expectedUsername,
  }) async {
    final generation = _sessionGeneration;
    if (email.trim().isEmpty || password.isEmpty || captcha.trim().isEmpty) {
      throw const AuthException('请填写邮箱、密码和验证码');
    }

    final fields = <String, String>{
      ...challenge.hiddenFields,
      'email': email.trim(),
      'password': password,
      'captcha_challenge_field': captcha.trim(),
    };
    final response = await _request(
      'POST',
      _webUri('FollowTheRabbit'),
      headers: {HttpHeaders.refererHeader: 'https://bgm.tv/'},
      fields: fields,
      followRedirects: true,
    );
    _requireSuccess(response, '提交登录失败');
    final document = html.parse(_responseText(response));
    final parsedUser = _parseUser(document);
    if (parsedUser == null) {
      final message =
          document.querySelector('#colunmNotice .text')?.text.trim();
      throw AuthException(
        message?.isNotEmpty == true ? message! : '登录失败，请检查账号、密码和验证码',
      );
    }

    _checkExpectedUser(parsedUser, expectedUsername);
    await _completeLogin(parsedUser, generation);
  }

  Future<String?> validAccessToken() async {
    final token = _token;
    if (token == null || _user == null) return null;
    if (_tokenAppId != null && _tokenAppId != _appId) {
      return await refreshAccessToken(reauthorize: true)
          ? _token?.accessToken
          : null;
    }
    if (!token.isExpired) return token.accessToken;
    return await refreshAccessToken() ? _token?.accessToken : null;
  }

  Future<bool> refreshAccessToken({
    bool reauthorize = false,
    String? rejectedToken,
  }) async {
    if (rejectedToken != null && rejectedToken != _token?.accessToken) {
      return isLoggedIn;
    }
    final running = _refreshing;
    if (running != null) return running;
    final future = _refreshAccessTokenImpl(reauthorize);
    _refreshing = future;
    try {
      return await future;
    } finally {
      if (identical(_refreshing, future)) _refreshing = null;
    }
  }

  void _checkExpectedUser(AuthUser user, String? expected) {
    final sameNumericIdentity =
        _user?.username == expected &&
        (_user?.id ?? 0) > 0 &&
        user.username == _user!.id.toString();
    if (expected != null && expected != user.username && !sameNumericIdentity) {
      throw const AuthException('请使用当前账号完成网页登录验证');
    }
  }

  Future<void> logout() async {
    _sessionGeneration++;
    _refreshing = null;
    _user = null;
    _token = null;
    notifyListeners();
    await Future.wait([_cookies.clear(), _clearStoredCredentials()]);
  }

  Future<void> _completeLogin(AuthUser parsedUser, int generation) async {
    final token = await _authorize(generation);
    if (generation != _sessionGeneration) {
      throw const AuthException('登录已取消，请重新登录');
    }
    var user = AuthUser(
      id: token.userId > 0 ? token.userId : parsedUser.id,
      username: parsedUser.username,
      nickname: parsedUser.nickname,
      formHash: parsedUser.formHash,
      avatarUrl: parsedUser.avatarUrl,
    );
    try {
      final profileResponse = await _request(
        'GET',
        Uri.parse(
          'https://next.bgm.tv/p1/users/${Uri.encodeComponent(user.username)}',
        ),
        headers: {
          HttpHeaders.authorizationHeader: 'Bearer ${token.accessToken}',
        },
      );
      if (profileResponse.statusCode >= 200 &&
          profileResponse.statusCode < 300) {
        final decoded = jsonDecode(_responseText(profileResponse));
        if (decoded is Map) {
          final data =
              decoded['data'] is Map ? decoded['data'] as Map : decoded;
          user = user.mergeProfile(Map<String, dynamic>.from(data));
        }
      }
    } on Object {
      // The parsed web profile is enough to finish login if enrichment fails.
    }

    if (generation != _sessionGeneration) {
      throw const AuthException('登录已取消，请重新登录');
    }
    _user = user;
    _tokenAppId = _appId;
    _token = token;
    await _persistCredentials(generation);
    if (generation != _sessionGeneration) {
      throw const AuthException('登录已取消，请重新登录');
    }
    notifyListeners();
  }

  Future<bool> _refreshAccessTokenImpl(bool reauthorize) async {
    final generation = _sessionGeneration;
    final current = _token;
    final currentUser = _user;
    if (current == null || currentUser == null) return false;
    if (!_configured) throw _invalidApp;

    AuthToken? refreshed;
    if (!reauthorize) {
      try {
        refreshed = await _requestToken({
          'grant_type': 'refresh_token',
          'refresh_token': current.refreshToken,
        }, generation);
      } on Object catch (error) {
        if (generation != _sessionGeneration) return false;
        if (error is! AuthException || !error.credentialsRejected) rethrow;
      }
    }
    if (generation != _sessionGeneration) return false;
    if (refreshed == null) {
      final client = _client;
      if (currentUser.formHash.isEmpty &&
          !(client is CookieSessionClient &&
              client.hasWebAuthentication(_webUri('oauth/authorize')))) {
        await logout();
        return false;
      }
      try {
        refreshed = await _authorize(generation);
      } on Object catch (error) {
        if (generation != _sessionGeneration) return false;
        if (error is! AuthException || !error.credentialsRejected) rethrow;
        await logout();
        return false;
      }
    }
    if (generation != _sessionGeneration) return false;
    final expectedId = currentUser.id > 0 ? currentUser.id : current.userId;
    if (expectedId > 0 &&
        refreshed.userId > 0 &&
        refreshed.userId != expectedId) {
      await logout();
      return false;
    }
    _token = refreshed;
    _tokenAppId = _appId;
    await _persistCredentials(generation);
    if (generation != _sessionGeneration) return false;
    notifyListeners();
    return true;
  }

  Future<AuthToken> _authorize(int generation) async {
    final random = Random.secure();
    final state = base64UrlEncode(
      List.generate(32, (_) => random.nextInt(256)),
    );
    final authorizeUri = _webUri('oauth/authorize').replace(
      queryParameters: {
        'client_id': _appId,
        'response_type': 'code',
        'redirect_uri': _callback,
        'state': state,
      },
    );
    var response = await _request(
      'GET',
      authorizeUri,
      followRedirects: false,
      sessionGeneration: generation,
    );
    if (response.statusCode == 200) {
      final document = html.parse(_responseText(response));
      final fields = _oauthFormFields(document, authorizeUri);
      if (fields == null) {
        throw _oauthAuthorizationError(response, document);
      }
      response = await _request(
        'POST',
        authorizeUri,
        headers: {HttpHeaders.refererHeader: authorizeUri.toString()},
        fields: {
          'redirect_uri': '',
          ...fields,
          'client_id': _appId,
          'submit': '授权',
          'state': state,
        },
        followRedirects: false,
        sessionGeneration: generation,
      );
    }
    final status = response.statusCode;
    final code =
        status >= 300 && status < 400
            ? _authorizationCode(
              response.headers[HttpHeaders.locationHeader],
              state,
            )
            : '';
    if (code.isEmpty) {
      throw _oauthAuthorizationError(
        response,
        html.parse(_responseText(response)),
      );
    }
    return _requestToken({
      'grant_type': 'authorization_code',
      'code': code,
    }, generation);
  }

  Map<String, String>? _oauthFormFields(Document document, Uri authorizeUri) {
    if (document.querySelector('#loginForm') != null) return null;
    for (final form in document.querySelectorAll('form')) {
      if (form.attributes['method']?.toLowerCase() != 'post') continue;
      final action = Uri.tryParse(form.attributes['action'] ?? '');
      if (action == null) continue;
      final target = authorizeUri.resolveUri(action);
      if (target.scheme != authorizeUri.scheme ||
          target.host != authorizeUri.host ||
          target.port != authorizeUri.port ||
          target.path != authorizeUri.path ||
          target.userInfo.isNotEmpty) {
        continue;
      }
      final hashes = form.querySelectorAll('input[name="formhash"]');
      if (hashes.length != 1) continue;
      final hash = hashes.single.attributes['value']?.trim() ?? '';
      if (hash.isEmpty) continue;
      final fields = <String, String>{
        for (final input in form.querySelectorAll('input[type="hidden"][name]'))
          if (!input.attributes.containsKey('disabled'))
            input.attributes['name']!: input.attributes['value'] ?? '',
        'formhash': hash,
      };
      final redirect = fields['redirect_uri'];
      if (redirect != null && redirect.isNotEmpty && redirect != _callback) {
        throw const AuthException('oauthCallbackInvalid');
      }
      return fields;
    }
    return null;
  }

  AuthException _oauthAuthorizationError(
    http.Response response,
    Document document,
  ) {
    final location = response.headers[HttpHeaders.locationHeader];
    final target = location == null ? null : Uri.tryParse(location);
    if (response.statusCode == 401 ||
        target?.path == '/login' ||
        document.querySelector('#loginForm') != null) {
      return const AuthException(
        'oauthWebSessionExpired',
        credentialsRejected: true,
      );
    }
    final message = document.querySelector('#colunmNotice .text')?.text.trim();
    if (isMissingAppError(message ?? '') ||
        isMissingAppError(_responseText(response))) {
      return _invalidApp;
    }
    if (message != null && message.isNotEmpty) return AuthException(message);
    if (response.statusCode == 200) {
      return const AuthException('oauthAuthorizationFormMissing');
    }
    if (response.statusCode >= 300 && response.statusCode < 400) {
      return const AuthException('oauthCallbackInvalid');
    }
    return AuthException('Bangumi OAuth 授权失败（HTTP ${response.statusCode}）');
  }

  Future<AuthToken> _requestToken(
    Map<String, String> grant,
    int generation,
  ) async {
    final response = await _request(
      'POST',
      _webUri('oauth/access_token'),
      followRedirects: false,
      sessionGeneration: generation,
      fields: {
        ...grant,
        'redirect_uri': _callback,
        'client_id': _appId,
        'client_secret': _appSecret,
      },
    );
    if (isMissingAppError(_responseText(response))) {
      if (grant['grant_type'] == 'refresh_token') {
        throw const AuthException('旧应用授权失效', credentialsRejected: true);
      }
      throw _invalidApp;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthException(
        '获取登录令牌失败',
        credentialsRejected: {400, 401, 403}.contains(response.statusCode),
      );
    }
    try {
      final decoded = Map<String, dynamic>.from(
        jsonDecode(_responseText(response)) as Map,
      );
      final token = AuthToken.fromJson({
        ...decoded,
        'saved_at': DateTime.now().millisecondsSinceEpoch,
      });
      if (token.accessToken.isEmpty || token.refreshToken.isEmpty) {
        throw const FormatException();
      }
      return token;
    } on Object {
      throw const AuthException('Bangumi 返回了无法识别的登录令牌');
    }
  }

  Future<http.Response> _request(
    String initialMethod,
    Uri initialUri, {
    Map<String, String>? headers,
    Map<String, String>? fields,
    bool followRedirects = true,
    int? sessionGeneration,
  }) async {
    final generation = sessionGeneration ?? _sessionGeneration;
    var method = initialMethod;
    var uri = initialUri;
    var currentFields = fields;

    for (var redirects = 0; redirects <= 5; redirects++) {
      if (generation != _sessionGeneration) {
        throw const AuthException('登录会话已变更，请重新登录');
      }
      final request =
          http.Request(method, uri)
            ..followRedirects = false
            ..headers.addAll({
              HttpHeaders.acceptHeader:
                  'text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8',
              HttpHeaders.acceptLanguageHeader: 'zh-CN,zh;q=0.9,en;q=0.5',
              HttpHeaders.userAgentHeader: _userAgent,
              HttpHeaders.cookieHeader: 'kira=4',
              ...?headers,
            });
      if (currentFields != null) request.bodyFields = currentFields;

      final streamed = await _client
          .send(request)
          .timeout(const Duration(seconds: 25));
      final response = await readBoundedResponse(streamed);
      if (generation != _sessionGeneration) {
        throw const AuthException('登录会话已变更，请重新登录');
      }
      final location = response.headers[HttpHeaders.locationHeader];
      final isRedirect =
          response.statusCode >= 300 && response.statusCode < 400;
      if (!followRedirects || !isRedirect || location == null) return response;
      if (redirects == 5) throw const AuthException('登录跳转次数过多');

      final nextUri = uri.resolve(location);
      if (nextUri.scheme != 'https' ||
          nextUri.port != 443 ||
          nextUri.userInfo.isNotEmpty ||
          !const {
            'bgm.tv',
            'bangumi.tv',
            'chii.in',
            'next.bgm.tv',
          }.contains(nextUri.host)) {
        throw const AuthException('拒绝向非 Bangumi 地址转发登录请求');
      }
      uri = nextUri;
      if (response.statusCode == 301 ||
          response.statusCode == 302 ||
          response.statusCode == 303) {
        method = 'GET';
        currentFields = null;
      }
    }
    throw const AuthException('登录跳转失败');
  }

  AuthUser? _parseUser(Document document) {
    final welcome = document.querySelector('#main #header');
    if (welcome == null) return null;

    final avatar = document.querySelector('.idBadgerNeue a.avatar');
    final href = avatar?.attributes['href'] ?? '';
    final username = Uri.tryParse(href)?.pathSegments.lastOrNull ?? '';
    if (username.isEmpty) return null;

    final avatarStyle =
        avatar?.querySelector('span')?.attributes['style'] ?? '';
    final avatarUrl = _styleUrl(avatarStyle);
    final headerName = welcome.querySelector('a')?.text.trim() ?? '';
    final heading = welcome.querySelector('h1')?.text.trim() ?? '';
    final nickname =
        headerName.isNotEmpty
            ? headerName
            : (heading.isNotEmpty ? heading : username);
    final formHash =
        document
            .querySelector('input[name="formhash"]')
            ?.attributes['value']
            ?.trim() ??
        '';
    return AuthUser(
      username: username,
      nickname: nickname,
      avatarUrl: _absoluteUrl(avatarUrl),
      formHash: formHash,
    );
  }

  String _styleUrl(String style) {
    final match = RegExp(r'''url\(["']?(.+?)["']?\)''').firstMatch(style);
    return match?.group(1)?.trim() ?? '';
  }

  String _absoluteUrl(String value) {
    if (value.startsWith('//')) return 'https:$value';
    if (value.startsWith('/')) return 'https://bgm.tv$value';
    return value;
  }

  String _authorizationCode(String? location, String expectedState) {
    if (location == null || location.isEmpty) return '';
    final parsed = Uri.tryParse(location);
    final expected = Uri.parse(_callback);
    if (parsed == null ||
        parsed.scheme != expected.scheme ||
        parsed.host != expected.host ||
        parsed.port != expected.port ||
        parsed.path != expected.path ||
        parsed.userInfo.isNotEmpty ||
        parsed.fragment.isNotEmpty) {
      return '';
    }
    final codes = parsed.queryParametersAll['code'];
    if (codes == null ||
        codes.length != 1 ||
        codes.single.isEmpty ||
        codes.single.length > 2048) {
      return '';
    }
    final states = parsed.queryParametersAll['state'];
    if (states == null ||
        states.length != 1 ||
        states.single != expectedState) {
      throw const AuthException('oauthCallbackInvalid');
    }
    return codes.single;
  }

  Uri _webUri(String path) => Uri.parse('https://bgm.tv/').resolve(path);

  String _responseText(http.Response response) =>
      utf8.decode(response.bodyBytes, allowMalformed: true);

  void _requireSuccess(http.Response response, String message) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AuthException('$message（${response.statusCode}）');
    }
  }

  Future<void> _persistCredentials(int generation) {
    final user = _user;
    final token = _token;
    final tokenAppId = _tokenAppId;
    return _queueStorage(() async {
      if (generation != _sessionGeneration || user == null || token == null) {
        return;
      }
      await _vault.write(
        sessionStorageKey,
        jsonEncode({
          'version': 2,
          'user': user.toJson(),
          'token': token.toJson(),
          if (tokenAppId != null) 'appId': tokenAppId,
        }),
      );
      // 新记录提交成功后再清理旧格式；清理失败不影响已提交的完整会话。
      try {
        await _vault.delete(_userStorageKey);
        await _vault.delete(_tokenStorageKey);
      } on Object {
        debugPrint('旧会话格式清理延后；已提交的新记录继续有效');
      }
    });
  }

  /// 串行保存与清除凭据，确保退出登录的删除发生在旧写入之后。
  Future<void> _queueStorage(Future<void> Function() operation) {
    final pending = _storageOperations.then((_) => operation());
    _storageOperations = pending.catchError((Object _) {});
    return pending;
  }

  Future<void> _clearStoredCredentials() => _queueStorage(() async {
    // 先提交注销标记，进程中断也不允许残留的 v1 记录复活账号。
    await _vault.write(
      sessionStorageKey,
      jsonEncode({'version': 2, 'signedOut': true}),
    );
    await Future.wait([
      _vault.delete(_userStorageKey),
      _vault.delete(_tokenStorageKey),
    ]);
  });
}
