import '../utils_paginated_list_model.dart';
import 'mess_fooding_common_models.dart';

/// Response of `GET …/mess-fooding-util/util/`: `?static=true` gives the
/// companies, `?company_id=X&location=true` the company's (paged) locations.
class MessFoodingConfigUtilsResponse {
  final List<MessFoodingCompanyModel> companies;
  final UtilsPaginatedList<MessFoodingLocationOption>? locations;

  const MessFoodingConfigUtilsResponse({
    required this.companies,
    this.locations,
  });

  factory MessFoodingConfigUtilsResponse.fromJson(Map<String, dynamic> json) {
    final companiesRaw = json['companies'] as List<dynamic>? ?? const [];
    return MessFoodingConfigUtilsResponse(
      companies: companiesRaw
          .whereType<Map<String, dynamic>>()
          .map(MessFoodingCompanyModel.fromJson)
          .toList(growable: false),
      locations: json['locations'] == null
          ? null
          : UtilsPaginatedList<MessFoodingLocationOption>.fromJson(
              json['locations'],
              MessFoodingLocationOption.fromJson,
            ),
    );
  }
}

/// A mess fooding config as `list/` sends it: a company and a location, by
/// name only (the ids come with [MessFoodingConfigDetailModel]).
class MessFoodingConfigModel {
  final int id;
  final String companyName;
  final String locationName;

  const MessFoodingConfigModel({
    required this.id,
    required this.companyName,
    required this.locationName,
  });

  factory MessFoodingConfigModel.fromJson(Map<String, dynamic> json) {
    return MessFoodingConfigModel(
      id: messFoodingInt(json['pk'] ?? json['id']),
      companyName: json['company_name'] as String? ?? '',
      locationName: json['location_name'] as String? ?? '',
    );
  }
}

/// A config as `{pk}/details/` sends it: the company and the location with
/// their ids, which the edit form needs and the list row does not carry.
class MessFoodingConfigDetailModel {
  final int id;
  final MessFoodingCompanyModel? company;
  final int? locationId;
  final String locationName;

  const MessFoodingConfigDetailModel({
    required this.id,
    this.company,
    this.locationId,
    required this.locationName,
  });

  factory MessFoodingConfigDetailModel.fromJson(Map<String, dynamic> json) {
    final companyRaw = json['company_information'];
    final locationRaw = json['location_information'];
    final location = locationRaw is Map<String, dynamic> ? locationRaw : null;
    return MessFoodingConfigDetailModel(
      id: messFoodingInt(json['pk'] ?? json['id']),
      company: companyRaw is Map<String, dynamic>
          ? MessFoodingCompanyModel.fromJson(companyRaw)
          : null,
      locationId: location == null ? null : messFoodingInt(location['id']),
      locationName: location?['name'] as String? ?? '',
    );
  }
}

class MessFoodingConfigListResponseModel {
  final MessFoodingPageInfo page;
  final List<MessFoodingConfigModel> results;

  const MessFoodingConfigListResponseModel({
    required this.page,
    required this.results,
  });

  factory MessFoodingConfigListResponseModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return MessFoodingConfigListResponseModel(
      page: MessFoodingPageInfo.fromJson(json),
      results: messFoodingResults(json, MessFoodingConfigModel.fromJson),
    );
  }
}
