import 'package:flutter_base_lints/flutter_base_lints.dart';
import 'package:test/test.dart';

void main() {
  group('isCrossFeatureLayerImport', () {
    bool check(String uri, String? current) =>
        isCrossFeatureLayerImport(importUri: uri, currentPackage: current);

    test('reports another feature data/ and presentation/ layers', () {
      expect(check('package:feature_auth/data/repo.dart', 'feature_home'),
          isTrue);
      expect(
        check('package:feature_auth/presentation/login_cubit.dart',
            'feature_home'),
        isTrue,
      );
    });

    test('allows contracts, DI, self imports and non-feature packages', () {
      expect(check('package:feature_auth_api/i_auth.dart', 'feature_home'),
          isFalse);
      expect(check('package:feature_auth/di/auth_di.dart', 'feature_home'),
          isFalse);
      expect(check('package:feature_home/data/x.dart', 'feature_home'),
          isFalse);
      expect(check('package:flutter_base_core/network/rest_client.dart',
          'feature_home'), isFalse);
      expect(check('dart:async', 'feature_home'), isFalse);
      expect(check('../data/x.dart', 'feature_home'), isFalse);
    });

    test('unknown current package never reports', () {
      expect(check('package:feature_auth/data/repo.dart', null), isFalse);
    });
  });

  group('currentPackageName', () {
    test('prefers the package URI', () {
      expect(
        currentPackageName(
          libraryUri: 'package:feature_home/presentation/p.dart',
          filePath: '/x/other/lib/p.dart',
        ),
        'feature_home',
      );
    });

    test('falls back to the folder above lib/', () {
      expect(
        currentPackageName(
          filePath: '/repo/packages/features/feature_home/lib/a/b.dart',
        ),
        'feature_home',
      );
      expect(currentPackageName(filePath: r'C:\r\feature_x\lib\a.dart'),
          'feature_x');
      expect(currentPackageName(filePath: '/no/library/here.dart'), isNull);
    });
  });
}
