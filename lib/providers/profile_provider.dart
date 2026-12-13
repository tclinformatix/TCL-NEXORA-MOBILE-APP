import 'dart:developer';

import 'package:file_picker/file_picker.dart';

import '../models/profile_model.dart';
import '../repositories/profile_repository.dart';
import '../services/api_service.dart';
import '../utils/api_exception.dart';
import '../utils/common_primitives.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

class ProfileProvider extends SafeChangeNotifier {
  final ProfileRepository _repository;

  ProfileProvider({required ProfileRepository repository})
      : _repository = repository;

  DataUiStatus _status = DataUiStatus.initial;
  UserProfileModel? _profile;
  String? _errorMessage;

  DataUiStatus _pictureUploadStatus = DataUiStatus.initial;
  String? _pictureUploadError;

  DataUiStatus get status => _status;
  UserProfileModel? get profile => _profile;
  String? get errorMessage => _errorMessage;

  DataUiStatus get pictureUploadStatus => _pictureUploadStatus;
  String? get pictureUploadError => _pictureUploadError;
  bool get isUploadingPicture => _pictureUploadStatus == DataUiStatus.loading;

  Future<void> fetchProfile({bool force = false}) async {
    if (!force &&
        (_status == DataUiStatus.loading || _status == DataUiStatus.loaded)) {
      return;
    }

    _status = DataUiStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      _profile = await _repository.fetchMyProfile();
      _status = DataUiStatus.loaded;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      _status = DataUiStatus.error;
    } catch (error, stackTrace) {
      log(error.toString(), name: 'ProfileProvider.fetchProfile', stackTrace: stackTrace);
      _errorMessage = 'Unable to load profile';
      _status = DataUiStatus.error;
    }
    notifyListeners();
  }

  /// [url] with a cache-buster, so a photo stored under the same name is
  /// re-read. A signed link is returned untouched: it is new on every answer,
  /// and any added parameter breaks its signature.
  static String freshPictureUrl(String url, {DateTime? now}) {
    final uri = Uri.tryParse(url);
    if (uri == null || BackendConfig.isPresignedUrl(uri)) return url;
    final stamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    return '$url${uri.hasQuery ? '&' : '?'}v=$stamp';
  }

  /// Uploads [file] as the new profile picture, then refreshes the full
  /// profile so every derived field stays in sync with the backend.
  Future<bool> uploadProfilePicture(PlatformFile file) async {
    _pictureUploadStatus = DataUiStatus.loading;
    _pictureUploadError = null;
    notifyListeners();

    try {
      final pictureUrl = await _repository.uploadProfilePicture(file);
      if (_profile != null) {
        _profile = _profile!.copyWithPicture(freshPictureUrl(pictureUrl));
      }
      _pictureUploadStatus = DataUiStatus.loaded;
      notifyListeners();

      await fetchProfile(force: true);
      return true;
    } on ApiException catch (error) {
      _pictureUploadError = error.message;
      _pictureUploadStatus = DataUiStatus.error;
      notifyListeners();
      return false;
    } catch (error, stackTrace) {
      log(error.toString(), name: 'ProfileProvider.uploadProfilePicture', stackTrace: stackTrace);
      _pictureUploadError = 'Unable to update profile picture';
      _pictureUploadStatus = DataUiStatus.error;
      notifyListeners();
      return false;
    }
  }
}
