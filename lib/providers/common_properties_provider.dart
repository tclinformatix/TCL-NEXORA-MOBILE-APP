import 'dart:developer';


import '../models/common_properties_model.dart';
import '../repositories/common_properties_repository.dart';
import '../utils/api_exception.dart';
import 'package:nexora/providers/safe_change_notifier.dart';

enum CommonPropertiesStatus { initial, loading, loaded, error }

class CommonPropertiesProvider extends SafeChangeNotifier {
  final CommonPropertiesRepository _repository;

  CommonPropertiesProvider({required CommonPropertiesRepository repository})
      : _repository = repository;

  CommonPropertiesStatus _status = CommonPropertiesStatus.initial;
  CommonProperties? _properties;
  String? _errorMessage;

  CommonPropertiesStatus get status => _status;
  CommonProperties? get properties => _properties;
  CommonPropertiesUser? get user => _properties?.user;
  CommonPropertiesCompany? get company => _properties?.company;
  String? get errorMessage => _errorMessage;

  Future<void> fetch({bool force = false}) async {
    if (!force &&
        (_status == CommonPropertiesStatus.loading ||
            _status == CommonPropertiesStatus.loaded)) {
      return;
    }

    _status = CommonPropertiesStatus.loading;
    _properties = null;
    _errorMessage = null;
    notifyListeners();

    try {
      _properties = await _repository.fetchCommonProperties();
      _status = CommonPropertiesStatus.loaded;
    } on ApiException catch (error) {
      _errorMessage = error.message;
      _status = CommonPropertiesStatus.error;
    } catch (error, stackTrace) {
      log(
        error.toString(),
        name: 'CommonPropertiesProvider.fetch',
        stackTrace: stackTrace,
      );
      _errorMessage = 'Unable to load company and user details';
      _status = CommonPropertiesStatus.error;
    }
    notifyListeners();
  }

  void clear() {
    _status = CommonPropertiesStatus.initial;
    _properties = null;
    _errorMessage = null;
    notifyListeners();
  }}
