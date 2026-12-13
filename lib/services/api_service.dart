import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:synchronized/synchronized.dart';
import 'package:device_info_plus/device_info_plus.dart';

import '../config/app_config.dart';
import '../models/user_model.dart';
import '../utils/api_endpoints.dart';
import '../utils/custom_debug_print.dart';
import 'auth_storage.dart';
import 'push/device_registration.dart';

enum BackendSource {
  hrm,
  erp,

  /// Nexora AI, a microservice of its own beside HRM and ERP. It takes the
  /// same HRM access token; there is no second login.
  ai,
}

// const releaseHost = 'https://hrm-api.tclinformatix.com/';

class BackendConfig {
  static bool _isPhysicalDevice = false;

  static Future<void> initialize() async {
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final androidInfo = await deviceInfo.androidInfo;
      _isPhysicalDevice = androidInfo.isPhysicalDevice;
    } else if (Platform.isIOS) {
      final iosInfo = await deviceInfo.iosInfo;
      _isPhysicalDevice = iosInfo.isPhysicalDevice;
    }
  }

  static String get debugHost => _isPhysicalDevice
      ? (AppConfig.devLanHost.isNotEmpty ? AppConfig.devLanHost : 'http://192.168.11.68')
      : 'http://10.0.2.2';

  static String apiBaseUrl(BackendSource source) {
    // A build made with an environment file (config/*.json) uses its hosts.
    final configured = switch (source) {
      BackendSource.hrm => AppConfig.hrmApiOrigin,
      BackendSource.erp => AppConfig.erpApiOrigin,
      BackendSource.ai => AppConfig.aiApiOrigin,
    };
    if (configured.isNotEmpty) return '$configured/api';

    final int port = switch (source) {
      BackendSource.hrm => 8000,
      BackendSource.erp => 4000,
      BackendSource.ai => 8100,
    };

    final releaseHost = switch (source) {
      BackendSource.hrm => 'https://hrm-api.tclinformatix.com',
      BackendSource.erp => 'https://erp-api.tclinformatix.com',
      // The AI service's PROD_ALLOWED_HOSTS (TCL-AGENTIC-AI `.env.example`).
      BackendSource.ai => 'https://ai-api.tclinformatix.com',
    };

    final host = kReleaseMode ? releaseHost
        : Platform.isAndroid ? '$debugHost:$port' : 'http://127.0.0.1:$port';
    return '$host/api';
  }

  static String absoluteUrl({required BackendSource source, required String endpoint}) {
    final base = apiBaseUrl(source);
    if (endpoint.startsWith('http://') || endpoint.startsWith('https://')) return endpoint;
    if (endpoint.startsWith('/')) return '$base$endpoint';
    return '$base/$endpoint';
  }

  /// Whether [url] is a signed object-store link (the backend's media files on
  /// R2 in production). The signature covers the whole query string and is the
  /// only credential: such a link must not be edited (no cache-buster) and must
  /// not carry the app's `Authorization` header, which the store refuses.
  static bool isPresignedUrl(Uri url) => url.query.contains('X-Amz-Signature=');
}

/// ApiService class for making HTTP requests to the API.
class ApiService {
  static String get baseUrl => BackendConfig.apiBaseUrl(BackendSource.hrm);

  final Dio _dio;
  final AuthStorage _authStorage;
  final StreamController<void> _forcedLogoutController = StreamController<void>.broadcast();
  late final _AuthInterceptor _authInterceptor;

  /// [device] gives the push token and device details a token refresh carries,
  /// so the server keeps pushing to this device for as long as it is signed in.
  ///
  /// [dio] is for tests, to fake the server with a mock adapter; the auth
  /// interceptor is still added to it.
  ApiService({required AuthStorage authStorage, DeviceRegistration? device, Dio? dio})
      : _authStorage = authStorage,
        _dio = dio ?? Dio(
          BaseOptions(
            baseUrl: baseUrl,
            validateStatus: (_) => true,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          ),
        ) {
    _authInterceptor = _AuthInterceptor(
      dio: _dio,
      authStorage: _authStorage,
      onForcedLogout: _handleForcedLogout,
      device: device,
      refreshAdapter: dio?.httpClientAdapter,
    );
    _dio.interceptors.add(_authInterceptor);
  }

  /// Gets a new access token now, rather than at the next 401. The refresh
  /// also tells the server this device's push token, which is how a token that
  /// changed while signed in reaches it. False when it could not be done; the
  /// session is left as it is.
  Future<bool> refreshSession() async =>
      await _authInterceptor.refreshTokens() != null;

  Dio get dio => _dio;

  Stream<void> get onForcedLogout => _forcedLogoutController.stream;

  Future<void> _handleForcedLogout() async {
    await _authStorage.clearAll();
    if (!_forcedLogoutController.isClosed) {
      _forcedLogoutController.add(null);
    }
  }

  void dispose() {
    _forcedLogoutController.close();
    _dio.close(force: true);
  }

  /// Helper method to make a POST request to the API.
  ///
  /// If [requiresAuth] is true, it includes the access token in the headers.
  Future<Response<dynamic>> post(
    String endpoint,
    {
      Map<String, dynamic>? data,
      Map<String, dynamic>? queryParams,
      bool requiresAuth = false,
      BackendSource? backend,
  }) async {
    try {
      log(endpoint, name: "ApiService.${backend != null ? '${backend.name}.' : ''}POST");
      return await _dio.post(
        endpoint,
        queryParameters: queryParams,
        data: data,
        options: Options(
          extra: {
            'requiresAuth': requiresAuth,
            'backend': ?backend,
          },
        ),
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Helper method to make a GET request to the API.
  ///
  /// If [requiresAuth] is true, it includes the access token in the headers.
  Future<Response<dynamic>> get(
    String endpoint, {
      Map<String, dynamic>? queryParams,
      bool requiresAuth = true,
      BackendSource? backend,
  }) async {
    try {
      log("Endpoint: $endpoint\nQuery Parameters: $queryParams", name: "ApiService.${backend != null ? '${backend.name}.' : ''}GET");
      return await _dio.get(
        endpoint,
        queryParameters: queryParams,
        options: Options(
          extra: {
            'requiresAuth': requiresAuth,
            'backend': ?backend,
          },
        ),
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<Response<dynamic>> put(
    String endpoint,
    Map<String, dynamic> data,
    {
      Map<String, dynamic>? queryParams,
      bool requiresAuth = true,
      BackendSource? backend,
    }
  ) async {
    try {
      log(endpoint, name: "ApiService.${backend != null ? '${backend.name}.' : ''}PUT");
      return await _dio.put(
        endpoint,
        queryParameters: queryParams,
        data: data,
        options: Options(
          extra: {
            'requiresAuth': requiresAuth,
            'backend': ?backend,
          },
        ),
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<Response<dynamic>> patch (
    String endpoint,
    {
      Map<String, dynamic>? data,
      Map<String, dynamic>? queryParams,
      bool requiresAuth = true,
      BackendSource? backend,
    }
  ) async {
    try {
      log(endpoint, name: "ApiService.${backend != null ? '${backend.name}.' : ''}PATCH");
      return await _dio.patch(
        endpoint,
        queryParameters: queryParams,
        data: data,
        options: Options(
          extra: {
            'requiresAuth': requiresAuth,
            'backend': ?backend,
          },
        ),
      );
    }
    catch (e) {
      rethrow;
    }
  }

  Future<Response<dynamic>> delete(
    String endpoint,
    {
      Map<String, dynamic>? queryParams,
      bool requiresAuth = true,
      BackendSource? backend,
    }
  ) async {
    try {
      log(endpoint, name: "ApiService.${backend != null ? '${backend.name}.' : ''}DELETE");
      return await _dio.delete(
        endpoint,
        queryParameters: queryParams,
        options: Options(
          extra: {
            'requiresAuth': requiresAuth,
            'backend': ?backend,
          },
        ),
      );
    } catch (e) {
      rethrow;
    }
  }

  String absoluteUrl({required BackendSource backend, required String endpoint}) {
    return BackendConfig.absoluteUrl(source: backend, endpoint: endpoint);
  }

  dynamic safeDecode(dynamic body) {
    if (body == null) return null;
    if (body is List) return body;
    if (body is Map<String, dynamic>) return body;
    if (body is Map) return body.cast<String, dynamic>();
    if (body is String) {
      if (body.isEmpty) return null;
      try {
        return jsonDecode(body);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  String? extractMessage(dynamic decoded) {
    if (decoded is Map<String, dynamic>) {
      final error = decoded['error'];
      if (error is String && error.isNotEmpty) {
        if (error.contains('string=')) {
          final extracted = error.split("string='").lastOrNull?.split("', ").firstOrNull;
          if (extracted != null) return extracted;
        }
        return error;
      }
      final message = decoded['message'] ?? decoded['messsage'];
      if (message is String && message.isNotEmpty) return message;
      // DRF's own refusals (permission, not found, throttling) say `detail`.
      final detail = decoded['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
    }
    return null;
  }
}

class _AuthInterceptor extends Interceptor {
  final Dio _dio;
  final AuthStorage _authStorage;
  final Future<void> Function() _onForcedLogout;
  final DeviceRegistration? _device;
  final HttpClientAdapter? _refreshAdapter;
  final Lock _refreshLock = Lock();
  Future<AuthTokens?>? _refreshing;

  _AuthInterceptor({
    required Dio dio,
    required AuthStorage authStorage,
    required Future<void> Function() onForcedLogout,
    DeviceRegistration? device,
    HttpClientAdapter? refreshAdapter,
  })  : _dio = dio,
        _authStorage = authStorage,
        _onForcedLogout = onForcedLogout,
        _device = device,
        _refreshAdapter = refreshAdapter;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    final backend = options.extra['backend'];
    if (backend is BackendSource) {
      options.baseUrl = BackendConfig.apiBaseUrl(backend);
    }

    final requiresAuth = options.extra['requiresAuth'] == true;
    // A signed file link authorises itself; the token stays with our servers.
    if (!requiresAuth || BackendConfig.isPresignedUrl(options.uri)) {
      handler.next(options);
      return;
    }

    final accessToken = await _authStorage.readAccessToken();
    if (accessToken != null && accessToken.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $accessToken';
    }

    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) async {
    final statusCode = response.statusCode;
    final requiresAuth = response.requestOptions.extra['requiresAuth'] == true;
    final alreadyRetried = response.requestOptions.extra['__retried'] == true;

    if (statusCode != 401 || !requiresAuth || alreadyRetried) {
      handler.next(response);
      return;
    }

    if (response.requestOptions.path.endsWith(ApiEndpoints.tokenRefresh)) {
      await _logout();
      handler.next(response);
      return;
    }

    try {
      final tokens = await refreshTokens();
      if (tokens == null) {
        await _logout();
        handler.next(response);
        return;
      }

      final retryOptions = response.requestOptions;
      retryOptions.headers['Authorization'] = 'Bearer ${tokens.access}';
      retryOptions.extra['__retried'] = true;

      final retryResponse = await _dio.fetch<dynamic>(retryOptions);
      handler.resolve(retryResponse);
    } catch (_) {
      handler.next(response);
    }
  }

  Future<AuthTokens?> refreshTokens() async {
    late Future<AuthTokens?> refreshFuture;

    await _refreshLock.synchronized(() async {
      if (_refreshing != null) {
        refreshFuture = _refreshing!;
        return;
      }

      final completer = Completer<AuthTokens?>();
      _refreshing = completer.future;
      refreshFuture = completer.future;
      unawaited(_doRefresh(completer));
    });

    return await refreshFuture;
  }

  Future<void> _doRefresh(Completer<AuthTokens?> completer) async {
    try {
      final refreshToken = await _authStorage.readRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(null);
        return;
      }

      final refreshDio = Dio(
        BaseOptions(
          baseUrl: ApiService.baseUrl,
          validateStatus: (_) => true,
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
        ),
      );
      // Tests fake the token endpoint through the injected Dio's adapter.
      final refreshAdapter = _refreshAdapter;
      if (refreshAdapter != null) refreshDio.httpClientAdapter = refreshAdapter;

      // The device's push token rides along, so the server records it under
      // this session (and keeps it alive: a refresh is proof of life).
      final device = await _device?.payload() ?? const <String, String>{};
      final res = await refreshDio.post<dynamic>(
        ApiEndpoints.tokenRefresh,
        data: {
          'refresh': refreshToken,
          ...device,
        },
      );

      final data = res.data;
      if (res.statusCode != null && res.statusCode! >= 200 && res.statusCode! < 300 && data is Map) {
        final access = data['access'] as String?;
        final newRefresh = (data['refresh'] as String?) ?? refreshToken;

        if (access == null || access.isEmpty) {
          completer.complete(null);
          return;
        }

        final tokens = AuthTokens(access: access, refresh: newRefresh);
        await _authStorage.saveTokens(tokens);
        _device?.confirmed(device);
        completer.complete(tokens);
        return;
      }

      completer.complete(null);
    } on DioException catch (e) {
      customDebugPrint('Token refresh failed: ${e.response?.statusCode} ${e.response?.data}');
      completer.complete(null);
    } catch (e) {
      customDebugPrint('Token refresh error: $e');
      completer.complete(null);
    } finally {
      _refreshing = null;
    }
  }

  Future<void> _logout() async {
    await _onForcedLogout();
  }
}
