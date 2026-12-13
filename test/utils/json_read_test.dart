import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/models/assetManagement/asset_models.dart';
import 'package:nexora/models/permission_models.dart';
import 'package:nexora/utils/json_read.dart';

void main() {
  group('a value the server left out', () {
    test('reads as the empty value of its type', () {
      expect(jsonString(null), '');
      expect(jsonInt(null), 0);
      expect(jsonDouble(null), 0.0);
      expect(jsonNum(null), 0);
      expect(jsonBool(null), isFalse);
      expect(jsonList(null), isEmpty);
      expect(jsonMap(null), isEmpty);
      expect(jsonDate(null), DateTime.fromMillisecondsSinceEpoch(0));
    });

    test('reads as null where the model allows it', () {
      expect(jsonIntOrNull(null), isNull);
      expect(jsonDoubleOrNull(null), isNull);
      expect(jsonDateOrNull(null), isNull);
      expect(jsonMapOrNull(null), isNull);
    });

    test('a fallback replaces the empty value', () {
      expect(jsonString(null, '-'), '-');
      expect(jsonInt('x', 7), 7);
      expect(jsonBool(null, true), isTrue);
    });
  });

  group('a value sent in a neighbouring shape', () {
    test('numbers sent as text, or as the other kind of number', () {
      expect(jsonInt('42'), 42);
      expect(jsonInt('42.9'), 42);
      expect(jsonInt(42.9), 42);
      expect(jsonDouble('1250.50'), 1250.5);
      expect(jsonDouble(3), 3.0);
      expect(jsonIntOrNull('abc'), isNull);
      expect(jsonDoubleOrNull('12'), 12.0);
      expect(jsonNum('7.5'), 7.5);
    });

    test('text that is not a number falls back', () {
      expect(jsonInt('abc'), 0);
      expect(jsonDouble(''), 0.0);
    });

    test('booleans sent as text or numbers', () {
      expect(jsonBool('true'), isTrue);
      expect(jsonBool('False'), isFalse);
      expect(jsonBool(1), isTrue);
      expect(jsonBool(0), isFalse);
      expect(jsonBool('maybe'), isFalse);
    });

    test('anything is written as text', () {
      expect(jsonString(12), '12');
      expect(jsonString(true), 'true');
    });

    test('a list or map of the wrong kind reads as empty', () {
      expect(jsonList({'a': 1}), isEmpty);
      expect(jsonMap([1, 2]), isEmpty);
      expect(jsonMap(<Object?, Object?>{'a': 1}), {'a': 1});
      expect(
        jsonMaps([
          {'a': 1},
          'junk',
          3,
        ]),
        [
          {'a': 1},
        ],
      );
    });

    test('a date that cannot be read', () {
      expect(jsonDateOrNull('soon'), isNull);
      expect(jsonDate('2026-03-01').month, 3);
    });
  });

  group('the models keep reading real answers', () {
    test('an asset row reads ids sent as text', () {
      final asset = AssetListItem.fromJson({'id': '15', 'asset_code': 'A-15'});
      expect(asset.id, 15);
      expect(asset.assetCode, 'A-15');
    });

    test('a permission check without details denies', () {
      final result = PermissionResult.fromJson({
        'feature': 'asset',
        'action': 'delete',
      });
      expect(result.feature, 'asset');
      expect(result.allowed, isFalse);
    });
  });
}
