import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';
import 'package:flutter_base_lints/src/no_cross_feature_import.dart'
    show currentPackageName;

/// Keeps feature packages off the raw Dio.
///
/// `BaseRemoteDataSource` unwraps the `{data, error}` envelope, turns every
/// failure into an `ApiException` with a code the UI can translate, and
/// reports an outbox hand-off as `QueuedOfflineException`. A feature that
/// calls `IRestClient.getDio()` skips all of that: its errors reach the
/// screen as Dio's own English text (the home page did exactly this).
///
/// ```dart
/// // In package:feature_orders/data/orders_remote_data_source.dart
/// _client.getDio().get('/v1/orders');            // reported
/// get('/v1/orders', options: Options(extra: …)); // OK (BaseRemoteDataSource)
/// ```
///
/// A real need for the Dio itself (a stream, a third-party host that does
/// not use the envelope, the token refresher) is marked where it happens:
/// `// ignore: no_direct_dio_in_feature`, with the reason above it.
class NoDirectDioInFeature extends AnalysisRule {
  NoDirectDioInFeature()
      : super(
          name: 'no_direct_dio_in_feature',
          description:
              'Feature packages call the API through BaseRemoteDataSource, '
              'not IRestClient.getDio().',
        );

  static const LintCode code = LintCode(
    'no_direct_dio_in_feature',
    'Do not call getDio() in a feature package.',
    correctionMessage:
        'Extend BaseRemoteDataSource and use get/post/... (they take Options '
        'and a CancelToken). If the raw Dio is really needed, say why and '
        'add // ignore: no_direct_dio_in_feature.',
    severity: DiagnosticSeverity.WARNING,
  );

  @override
  DiagnosticCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final package = currentPackageName(
      libraryUri: context.libraryElement?.uri.toString(),
      filePath: context.definingUnit.file.path,
    );
    if (!isFeaturePackage(package)) return;
    registry.addMethodInvocation(this, _Visitor(this));
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  _Visitor(this.rule);

  final AnalysisRule rule;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!rawDioMethods.contains(node.methodName.name)) return;
    final owner = node.methodName.element?.enclosingElement?.name;
    if (owner == null || restClientTypes.contains(owner)) {
      rule.reportAtNode(node.methodName);
    }
  }
}

/// The calls that hand out the raw Dio.
const rawDioMethods = {'getDio', 'getDioForDownload'};

/// Types whose `getDio` is meant. An unresolved call (null owner) is
/// reported too: a misspelled import should not hide a violation.
const restClientTypes = {'IRestClient', 'RestClient'};

/// Feature packages (`feature_*`), contracts (`feature_*_api`) included.
bool isFeaturePackage(String? package) =>
    package != null && package.startsWith('feature_');
