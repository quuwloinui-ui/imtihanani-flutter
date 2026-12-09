import 'package:flutter/foundation.dart';
import '../core/network/api_client.dart';
import '../core/network/api_gateway.dart';

/// أساس كل المستودعات. يمرَّر له [ApiGateway] وهمي في الاختبارات،
/// وفي التطبيق الحقيقي يُستخدم [ApiClient.instance].
abstract class BaseRepository {
  @visibleForTesting
  static ApiGateway? testGatewayOverride;

  final ApiGateway _gateway;
  BaseRepository([ApiGateway? gateway])
      : _gateway = gateway ?? ApiClient.instance;

  ApiGateway get api => testGatewayOverride ?? _gateway;

  static String q(String v) => Uri.encodeComponent(v);
}
