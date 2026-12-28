import 'package:core_domain/core_domain.dart';
import 'package:core_network_api/base_remote_data_source.dart';
import 'package:feature_auth_api/feature_auth_api.dart';

class Article {
  Article.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      title = json['title'] as String,
      premium = json['premium'] as bool,
      body = json['body'] as String?;

  final String id;
  final String title;
  final bool premium;

  /// Null in the list of headlines.
  final String? body;
}

/// The newspaper's backend (`tools/mock_server` plays it).
class NewsApi extends BaseRemoteDataSource {
  NewsApi(super.restClient);

  static const subscribersOnly = ApiCode('news.001');

  Future<List<Article>> headlines() async {
    final response = await get('/v1/news', cacheOffline: true);
    final list = (response.data as Map<String, dynamic>)['articles'] as List;
    return [for (final json in list) Article.fromJson(json as Map<String, dynamic>)];
  }

  /// The server decides who may read it.
  Future<Article> article(String id) async {
    final response = await get('/v1/news/$id');
    return Article.fromJson(response.data as Map<String, dynamic>);
  }

  Future<void> sendCode(String email) => post('/v1/auth/code/request', data: {'email': email});

  Future<NewSession> signIn(String email, String code) async {
    final response = await post('/v1/auth/code/login', data: {'email': email, 'otp': code});
    final data = response.data as Map<String, dynamic>;
    return NewSession(
      userId: data['id'] as int,
      accessToken: data['access_token'] as String,
      refreshToken: data['refresh_token'] as String,
      signingKey: SessionSigningKey.fromTokenPayload(data),
    );
  }
}
