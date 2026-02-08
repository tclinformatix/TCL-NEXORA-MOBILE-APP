import '../models/company_department_model.dart';
import '../models/company_location_model.dart';
import '../models/company_model.dart';
import '../models/designation_model.dart';

class FilterUtilityMethods {
  static String? companyNameById(List<CompanyModel> companies, int? id) {
    if (id == null) return null;
    final matches = companies.where((c) => c.id == id).toList();
    if (matches.isEmpty) return null;
    return matches.first.name;
  }

  static String? locationNameById(List<CompanyLocationModel> locations, int? id) {
    if (id == null) return null;
    final matches = locations.where((l) => l.id == id).toList();
    if (matches.isEmpty) return null;
    return matches.first.name;
  }

  static String? departmentNameById(List<CompanyDepartmentModel> departments, int? id) {
    if (id == null) return null;
    final matches = departments.where((d) => d.id == id).toList();
    if (matches.isEmpty) return null;
    return matches.first.name;
  }

  static String? designationTitleById(List<DesignationModel> designations, int? id) {
    if (id == null) return null;
    final matches = designations.where((d) => d.id == id).toList();
    if (matches.isEmpty) return null;
    return matches.first.title;
  }
}