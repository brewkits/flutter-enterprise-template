import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

/// Prevents importing `data/` or `presentation/` layers from another feature
/// package.
///
/// Feature packages talk to each other through their `_api` contract
/// packages. Reaching into another feature's internal layers is reported.
///
/// ```dart
/// // In package:feature_home/presentation/home_page.dart
/// import 'package:feature_auth/data/auth_repository.dart';    // reported
/// import 'package:feature_auth/presentation/login_cubit.dart'; // reported
/// import 'package:feature_auth_api/i_auth_service.dart';       // OK (contract)
/// import 'package:feature_auth/di/auth_di.dart';               // OK (DI)
/// ```
class NoCrossFeatureImport extends AnalysisRule {
  NoCrossFeatureImport()
      : super(
          name: 'no_cross_feature_import',
          description:
              "Don't import another feature's data/ or presentation/ layer.",
        );

  static const LintCode code = LintCode(
    'no_cross_feature_import',
    'Do not import data/ or presentation/ layers from another feature package.',
    correctionMessage:
        'Use the _api contract package instead (e.g. feature_auth_api).',
    severity: DiagnosticSeverity.ERROR,
  );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    registry.addImportDirective(this, _Visitor(this, context));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule, this.context);

  final AnalysisRule rule;
  final RuleContext context;

  @override
  void visitImportDirective(ImportDirective node) {
    final importUri = node.uri.stringValue;
    if (importUri == null) return;
    final current = currentPackageName(
      libraryUri: context.libraryElement?.uri.toString(),
      filePath: context.definingUnit.file.path,
    );
    if (isCrossFeatureLayerImport(
      importUri: importUri,
      currentPackage: current,
    )) {
      rule.reportAtNode(node.uri);
    }
  }
}

/// Layers that must not be imported from another feature.
const forbiddenLayers = ['/data/', '/presentation/'];

/// Whether [importUri], seen in a file of [currentPackage], reaches into
/// another feature's `data/` or `presentation/` layer.
bool isCrossFeatureLayerImport({
  required String importUri,
  required String? currentPackage,
}) {
  final imported = packageNameOf(importUri);
  if (imported == null) return false;
  if (!imported.startsWith('feature_')) return false;
  if (imported.endsWith('_api')) return false;
  if (currentPackage == null || imported == currentPackage) return false;
  final path = importUri.substring('package:$imported'.length);
  return forbiddenLayers.any(path.contains);
}

/// `feature_auth` for `package:feature_auth/data/repo.dart`, else null.
String? packageNameOf(String uri) {
  if (!uri.startsWith('package:')) return null;
  final rest = uri.substring('package:'.length);
  final slash = rest.indexOf('/');
  return slash <= 0 ? null : rest.substring(0, slash);
}

/// The package a file belongs to: from its `package:` URI when the analyzer
/// has one, otherwise the folder above its `lib/` directory.
String? currentPackageName({required String filePath, String? libraryUri}) {
  final fromUri = libraryUri == null ? null : packageNameOf(libraryUri);
  if (fromUri != null) return fromUri;
  final parts = filePath.replaceAll(r'\', '/').split('/');
  final lib = parts.lastIndexOf('lib');
  return lib > 0 ? parts[lib - 1] : null;
}
