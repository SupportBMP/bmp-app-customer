import 'package:bmp_app/core/utils/json.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('obj', () {
    test('returns a String-keyed map as-is', () {
      final m = <String, dynamic>{'a': 1};
      expect(identical(obj(m), m), isTrue);
    });
    test('re-keys other maps with string keys', () {
      expect(obj({1: 'x', true: 'y'}), {'1': 'x', 'true': 'y'});
    });
    test('falls back to an empty map', () {
      for (final v in [null, 1, 'a', [1], true]) {
        expect(obj(v), isEmpty, reason: '$v');
      }
    });
  });

  group('list / objList', () {
    test('list passes lists through and empties the rest', () {
      expect(list([1, 2]), [1, 2]);
      expect(list(null), isEmpty);
      expect(list({'a': 1}), isEmpty);
      expect(list('abc'), isEmpty);
    });
    test('objList keeps only maps, converted with obj', () {
      expect(objList([
        {'a': 1},
        2,
        'x',
        {3: 4},
        null,
      ]), [
        {'a': 1},
        {'3': 4},
      ]);
      expect(objList(null), isEmpty);
    });
  });

  group('str / strOrNull', () {
    test('stringifies scalars', () {
      expect(str('a'), 'a');
      expect(str(1), '1');
      expect(str(1.5), '1.5');
      expect(str(true), 'true');
    });
    test('falls back for null and non-scalars', () {
      expect(str(null), '');
      expect(str(null, 'fb'), 'fb');
      expect(str({'a': 1}, 'fb'), 'fb');
      expect(str([1]), '');
    });
    test('strOrNull turns empty into null', () {
      expect(strOrNull(''), isNull);
      expect(strOrNull(null), isNull);
      expect(strOrNull({}), isNull);
      expect(strOrNull('x'), 'x');
      expect(strOrNull(0), '0');
    });
  });

  group('numbers', () {
    test('numOf parses numbers and numeric strings', () {
      expect(numOf(3), 3);
      expect(numOf(2.5), 2.5);
      expect(numOf('42'), 42);
      expect(numOf('4.5'), 4.5);
      expect(numOf('abc'), 0);
      expect(numOf('abc', 9), 9);
      expect(numOf(null, 7), 7);
      expect(numOf(true), 0);
    });
    test('intOf truncates', () {
      expect(intOf(3.9), 3);
      expect(intOf('12'), 12);
      expect(intOf(null), 0);
      expect(intOf('x', 5), 5);
    });
    test('dbl returns doubles', () {
      expect(dbl(3), 3.0);
      expect(dbl(3), isA<double>());
      expect(dbl('1.25'), 1.25);
      expect(dbl(null, 2), 2.0);
    });
  });

  group('boolOf', () {
    test('handles bools, strings and numbers', () {
      expect(boolOf(true), isTrue);
      expect(boolOf(false), isFalse);
      expect(boolOf('TRUE'), isTrue);
      expect(boolOf('true'), isTrue);
      expect(boolOf('yes'), isFalse);
      expect(boolOf(1), isTrue);
      expect(boolOf(0), isFalse);
      expect(boolOf(null), isFalse);
      expect(boolOf(null, true), isTrue);
      expect(boolOf([1], true), isTrue);
    });
  });

  group('truthy (JS semantics)', () {
    test('falsy values', () {
      for (final v in [null, false, 0, 0.0, '']) {
        expect(truthy(v), isFalse, reason: '$v');
      }
    });
    test('truthy values', () {
      for (final v in [true, 1, -1, 'a', <dynamic>[], <String, dynamic>{}, Object()]) {
        expect(truthy(v), isTrue, reason: '$v');
      }
    });
  });

  group('pick', () {
    final root = {
      'pooja': {
        'media': [
          {'mediaUrl': 'u0'},
          {'mediaUrl': 'u1'},
        ],
      },
    };
    test('walks keys and indexes', () {
      expect(pick(root, ['pooja', 'media', 1, 'mediaUrl']), 'u1');
      expect(pick(root, ['pooja', 'media', 0]), {'mediaUrl': 'u0'});
      expect(pick(root, []), root);
    });
    test('returns null on any miss', () {
      expect(pick(root, ['pooja', 'media', 5, 'mediaUrl']), isNull);
      expect(pick(root, ['pooja', 'media', -1]), isNull);
      expect(pick(root, ['nope', 'x']), isNull);
      expect(pick(root, ['pooja', 0]), isNull, reason: 'index into a map');
      expect(pick(root, ['pooja', 'media', 'x']), isNull, reason: 'key into a list');
      expect(pick(null, ['a']), isNull);
    });
  });
}
