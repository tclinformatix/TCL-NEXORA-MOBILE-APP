import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/accounting/chart_of_accounts_models.dart';
import 'package:nexora/models/accounting/configuration/accounting_config_company_model.dart';
import 'package:nexora/providers/accounting/chart_of_accounts_provider.dart';
import 'package:nexora/repositories/accountingRepositories/chart_of_accounts_repository.dart';
import 'package:nexora/utils/api_exception.dart';
import 'package:nexora/utils/common_primitives.dart';

AccountTreeNode node(
  String id, {
  String? parent,
  bool children = false,
  String? ref,
  bool match = false,
}) => AccountTreeNode(
  id: id,
  code: id.toUpperCase(),
  name: 'Account $id',
  accountType: 'ASSET',
  parentId: parent,
  referenceId: ref,
  hasChildren: children,
  isMatch: match,
);

AccountingConfigCompanyModel company(String id, String name) =>
    AccountingConfigCompanyModel.fromJson({'id': id, 'company_name': name});

class FakeCoaRepository extends Fake implements ChartOfAccountsRepository {
  List<AccountingConfigCompanyModel> companies = [
    company('c1', 'TCL'),
    company('c2', 'Other'),
  ];
  Object? failRoots;
  Object? failChildren;
  Object? failSearch;
  Object? failCompanies;
  final childCalls = <String>[];

  /// When set, every node's child is [cycleTo] (a loop in the data).
  String? cycleTo;
  final rootCalls = <String>[];
  List<AccountTreeNode> searchAnswer = [
    node('a', children: true),
    node('a1', parent: 'a', match: true),
    node('e', ref: 'R1'),
  ];

  @override
  Future<List<AccountingConfigCompanyModel>> fetchCompanies() async {
    if (failCompanies != null) throw failCompanies!;
    return companies;
  }

  @override
  Future<AccountTreeRoots> fetchRoots({required String companyUuid}) async {
    rootCalls.add(companyUuid);
    if (failRoots != null) throw failRoots!;
    if (companyUuid == 'c2') return const AccountTreeRoots();
    return AccountTreeRoots(
      motherCoa: [node('a', children: true), node('b')],
      entityCoa: {
        'R1': [node('e', ref: 'R1')],
      },
    );
  }

  @override
  Future<List<AccountTreeNode>> fetchChildren({
    required String companyUuid,
    required String parentId,
  }) async {
    childCalls.add(parentId);
    if (failChildren != null) throw failChildren!;
    if (cycleTo != null) {
      return [node(cycleTo!, parent: parentId, children: true)];
    }
    return [node('${parentId}1', parent: parentId)];
  }

  @override
  Future<List<AccountTreeNode>> searchAccounts({
    required String companyUuid,
    required String query,
  }) async {
    if (failSearch != null) throw failSearch!;
    return query == 'none' ? const [] : searchAnswer;
  }
}

void main() {
  late FakeCoaRepository repo;
  late ChartOfAccountsProvider p;

  setUp(() {
    repo = FakeCoaRepository();
    p = ChartOfAccountsProvider(repository: repo);
  });

  test('load picks the first company and loads its roots', () async {
    await p.load();
    expect(p.companiesStatus, DataUiStatus.loaded);
    expect(p.selectedCompany?.name, 'TCL');
    expect(p.treeStatus, DataUiStatus.loaded);
    expect(p.roots.motherCoa.map((n) => n.id), ['a', 'b']);
    expect(p.roots.entityCoa['R1']!.single.id, 'e');
  });

  test('no companies: empty, and no tree is asked for', () async {
    repo.companies = [];
    await p.load();
    expect(p.companiesStatus, DataUiStatus.empty);
    expect(p.selectedCompanyUuid, isNull);
    expect(repo.rootCalls, isEmpty);
  });

  test('a failed company list is an error', () async {
    repo.failCompanies = ApiException(statusCode: 500, message: 'down');
    await p.load();
    expect(p.companiesStatus, DataUiStatus.error);
    expect(p.companiesError, isNotNull);
  });

  test(
    'opening a node fetches its children once; closing keeps them',
    () async {
      await p.load();
      final a = p.roots.motherCoa.first;
      await p.toggle(a);
      expect(p.isExpanded('a'), isTrue);
      expect(p.childrenOf('a')!.single.id, 'a1');
      await p.toggle(a);
      expect(p.isExpanded('a'), isFalse);
      await p.toggle(a);
      expect(repo.childCalls, ['a']);
    },
  );

  test('a leaf opens without a request', () async {
    await p.load();
    await p.toggle(p.roots.motherCoa[1]);
    expect(repo.childCalls, isEmpty);
  });

  test(
    'a failed child fetch closes the node and shows the error on it',
    () async {
      await p.load();
      repo.failChildren = ApiException(statusCode: 500, message: 'down');
      await p.toggle(p.roots.motherCoa.first);
      expect(p.isExpanded('a'), isFalse);
      expect(p.childErrorOf('a'), isNotNull);
      expect(p.isLoadingChildren('a'), isFalse);
    },
  );

  test(
    'switching company resets the tree; an empty company is empty',
    () async {
      await p.load();
      await p.toggle(p.roots.motherCoa.first);
      await p.selectCompany('c2');
      expect(p.childrenOf('a'), isNull);
      expect(p.treeStatus, DataUiStatus.empty);
      await p.selectCompany('c2');
      expect(repo.rootCalls, ['c1', 'c2']);
      await p.selectCompany(null);
      expect(p.treeStatus, DataUiStatus.initial);
    },
  );

  test('a failed root fetch is an error', () async {
    repo.failRoots = ApiException(statusCode: 500, message: 'down');
    await p.load();
    expect(p.treeStatus, DataUiStatus.error);
    expect(p.treeError, isNotNull);
  });

  test(
    'search builds the matching tree with the path open; clearing goes back',
    () async {
      await p.load();
      await p.search('  cash ');
      expect(p.searchMode, isTrue);
      expect(p.query, 'cash');
      expect(p.roots.motherCoa.single.id, 'a');
      expect(p.isExpanded('a'), isTrue);
      expect(p.childrenOf('a')!.single.isMatch, isTrue);
      expect(p.roots.entityCoa['R1']!.single.id, 'e');

      await p.search('');
      expect(p.searchMode, isFalse);
      expect(p.roots.motherCoa.length, 2);
    },
  );

  test('search with no match is empty; a failed search is an error', () async {
    await p.load();
    await p.search('none');
    expect(p.treeStatus, DataUiStatus.empty);
    repo.failSearch = Exception('boom');
    await p.search('x');
    expect(p.treeStatus, DataUiStatus.error);
  });

  test('clearing an empty search does nothing', () async {
    await p.load();
    await p.search('');
    expect(repo.rootCalls, ['c1']);
  });

  test('the model reads the ERP tree node', () {
    final n = AccountTreeNode.fromJson({
      'id': 7,
      'code': '1000',
      'name': 'Assets',
      'account_type': 'ASSET',
      'parent': null,
      'reference_id': '',
      'is_active': false,
      'is_header': true,
      'has_children': true,
    });
    expect(n.id, '7');
    expect(n.referenceId, isNull);
    expect(n.isActive, isFalse);
    expect(n.isHeader, isTrue);
    expect(AccountTreeRoots.fromJson(const {}).isEmpty, isTrue);
  });
}
