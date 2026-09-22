import 'dart:developer';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../models/profile_model.dart';
import '../repositories/profile_repository.dart';
import '../utils/api_exception.dart';
import '../utils/common_primitives.dart';

class ProfileProvider extends ChangeNotifier {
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

  /// Uploads [file] as the new profile picture, then refreshes the full
  /// profile so every derived field stays in sync with the backend.
  Future<bool> uploadProfilePicture(PlatformFile file) async {
    _pictureUploadStatus = DataUiStatus.loading;
    _pictureUploadError = null;
    notifyListeners();

    try {
      final pictureUrl = await _repository.uploadProfilePicture(file);
      final cacheBusted =
          '$pictureUrl?v=${DateTime.now().millisecondsSinceEpoch}';
      if (_profile != null) {
        _profile = _profile!.copyWithPicture(cacheBusted);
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
