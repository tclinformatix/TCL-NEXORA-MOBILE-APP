import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../models/profile_model.dart';
import '../services/api_service.dart';
import '../utils/api_endpoints.dart';
import '../utils/api_exception.dart';

class ProfileRepository {
  final ApiService _apiService;

  const ProfileRepository({required ApiService apiService})
      : _apiService = apiService;

  Future<UserProfileModel> fetchMyProfile() async {
    final response = await _apiService.get(ApiEndpoints.myProfile);
    final decoded = _apiService.safeDecode(response.data);
    final statusCode = response.statusCode ?? 0;

    if (statusCode < 200 || statusCode >= 300) {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ?? 'Failed to load profile',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Invalid profile response',
      );
    }

    return UserProfileModel.fromJson(decoded);
  }

  /// Uploads [file] as the logged-in user's new profile picture.
  ///
  /// Returns the absolute URL of the newly stored photo.
  Future<String> uploadProfilePicture(PlatformFile file) async {
    final multipartFile = await _toMultipartFile(file);
    final formData = FormData.fromMap({'picture': multipartFile});

    final response = await _apiService.dio.patch<dynamic>(
      ApiEndpoints.myProfilePicture,
      data: formData,
      options: Options(
        contentType: Headers.multipartFormDataContentType,
        extra: const {'requiresAuth': true},
      ),
    );

    final decoded = _apiService.safeDecode(response.data);
    final statusCode = response.statusCode ?? 0;

    if (statusCode < 200 || statusCode >= 300) {
      throw ApiException(
        statusCode: response.statusCode,
        message: _apiService.extractMessage(decoded) ??
            'Failed to update profile picture',
        details: decoded is Map<String, dynamic> ? decoded : null,
      );
    }

    final pictureUrl = decoded is Map<String, dynamic> ? decoded['picture'] : null;
    if (pictureUrl is! String || pictureUrl.isEmpty) {
      throw ApiException(message: 'Invalid profile picture upload response');
    }
    return pictureUrl;
  }

  Future<MultipartFile> _toMultipartFile(PlatformFile file) async {
    final filename = file.name;

    if (kIsWeb) {
      final bytes = file.bytes;
      if (bytes == null) {
        throw Exception('Unable to read the selected image');
      }
      return MultipartFile.fromBytes(bytes, filename: filename);
    }

    final path = file.path;
    if (path == null || path.isEmpty) {
      throw Exception('Unable to read the selected image');
    }
    return MultipartFile.fromFile(path, filename: filename);
  }
}
