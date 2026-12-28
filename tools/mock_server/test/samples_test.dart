import 'package:flutter_base_mock_server/mock_server.dart';
import 'package:test/test.dart';

import 'helpers.dart';

/// The backends of examples/shop_app and examples/news_app.
void main() {
  late MockServer server;
  late TestClient c;

  setUp(() async {
    server = await MockServer.start();
    c = TestClient(server);
  });
  tearDown(() async {
    await c.close();
    await server.close();
  });

  Future<Res> post(String path, Map<String, dynamic> body) => c.send('POST', path, authorized: false, body: body);
  Future<Res> get(String path) => c.send('GET', path, authorized: false);

  test('signing up signs in, and the email is then taken', () async {
    const body = {'name': 'Carol', 'email': 'carol@example.com', 'password': 'Secret123'};
    final first = await post('/v1/auth/register', body);
    expect(first.status, 201);
    expect(first.data['access_token'], isNotEmpty);
    final again = await post('/v1/auth/register', {...body, 'email': 'Carol@example.com'});
    expect((again.status, again.errorCode), (409, 'auth.010'));
    final login = await post('/v1/auth/login', {'email': 'carol@example.com', 'password': 'Secret123'});
    expect(login.data['id'], first.data['id']);
    expect((await post('/v1/auth/register', {'name': 'x'})).status, 400);
  });

  test('a code works once, only for the address it was sent to', () async {
    Future<Res> login(String email, String otp) => post('/v1/auth/code/login', {'email': email, 'otp': otp});
    expect((await login('dan@example.com', '123456')).status, 401);
    expect((await post('/v1/auth/code/request', {'email': 'dan@example.com'})).status, 202);
    expect((await login('eve@example.com', '123456')).errorCode, 'auth.006');
    expect((await login('dan@example.com', '000000')).errorCode, 'auth.006');
    final ok = await login('dan@example.com', '123456');
    expect(ok.status, 200);
    expect((await login('dan@example.com', '123456')).status, 401);
    await post('/v1/auth/code/request', {'email': 'dan@example.com'});
    expect((await login('dan@example.com', '123456')).data['id'], ok.data['id']);
  });

  test('anyone sees the products; the last one is sold once, and orders are all or none', () async {
    final products = (await get('/v1/store/products')).data['products'] as List;
    expect(products, hasLength(3));
    expect(() => server.store.order(1, {'lines': <Object>[]}), throwsA(isA<ApiFailure>()));
    Map<String, dynamic> lines(Map<String, int> of) => {
      'lines': [for (final e in of.entries) {'product_id': e.key, 'quantity': e.value}],
    };
    expect(server.store.order(1, lines({'print': 1, 'mug': 2}))['total_minor'], 9500 + 3600);
    expect(
      () => server.store.order(2, lines({'mug': 1, 'print': 1})),
      throwsA(isA<ApiFailure>().having((e) => e.code, 'code', 'store.001')),
    );
    expect(server.store.products.first['stock'], 10, reason: 'the refused order took nothing');
    expect(server.store.ordersOf(2), isEmpty);
    expect((await post('/v1/store/orders', lines({'mug': 1}))).status, 401);
  });

  test('a premium article opens for a subscriber only', () async {
    expect((await get('/v1/news')).data['articles'], hasLength(3));
    expect((await get('/v1/news/rain')).data['body'], isNotEmpty);
    expect((await get('/v1/news/bridge')).errorCode, 'news.001');
    expect((await get('/v1/news/none')).status, 404);

    await c.login('alice@example.com');
    expect((await c.send('GET', '/v1/news/bridge')).status, 403);
    final token = server.billing.sell('news_month', expiresAt: DateTime.now().add(const Duration(days: 1)));
    server.billing.redeem(1, store: 'google_play', productId: 'news_month', token: token);
    expect((await c.send('GET', '/v1/news/bridge')).data['body'], isNotEmpty);
  });
}
