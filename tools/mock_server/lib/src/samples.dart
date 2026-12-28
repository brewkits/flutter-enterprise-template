import 'envelope.dart';

/// Error codes of the two sample apps.
abstract final class SampleCodes {
  /// Not enough left of a product in the cart.
  static const soldOut = 'store.001';

  /// The article is for subscribers.
  static const subscribersOnly = 'news.001';
}

/// The backend of `examples/shop_app`: what anyone may look at, and orders of
/// people who signed in.
class Store {
  Store() {
    reset();
  }

  late List<Map<String, dynamic>> products;
  final Map<int, List<Map<String, dynamic>>> _orders = <int, List<Map<String, dynamic>>>{};

  List<Map<String, dynamic>> ordersOf(int userId) => _orders[userId] ?? const <Map<String, dynamic>>[];

  /// Takes the items out of stock, all or none.
  Map<String, dynamic> order(int userId, Map<String, dynamic> body) {
    final lines = body['lines'];
    if (lines is! List || lines.isEmpty) throw ApiFailure(400, Codes.badRequest, 'lines required');
    var total = 0;
    final taken = <(Map<String, dynamic>, int)>[];
    for (final line in lines) {
      final id = line is Map ? line['product_id'] : null;
      final quantity = line is Map ? line['quantity'] : null;
      final product = products.where((p) => p['id'] == id).firstOrNull;
      if (product == null || quantity is! int || quantity < 1) {
        throw ApiFailure(400, Codes.badRequest, 'Unknown product or quantity');
      }
      if ((product['stock'] as int) < quantity) {
        throw ApiFailure(422, SampleCodes.soldOut, 'Not enough of ${product['id']}');
      }
      taken.add((product, quantity));
      total += (product['price_minor'] as int) * quantity;
    }
    for (final (product, quantity) in taken) {
      product['stock'] = (product['stock'] as int) - quantity;
    }
    final mine = _orders.putIfAbsent(userId, () => <Map<String, dynamic>>[]);
    final order = <String, dynamic>{'id': 'S-$userId-${mine.length + 1}', 'total_minor': total, 'currency': 'USD'};
    mine.add(order);
    return order;
  }

  void reset() {
    _orders.clear();
    products = [
      _product('mug', 'Stoneware mug', 1800, 12),
      _product('lamp', 'Desk lamp', 6400, 5),
      _product('print', 'Signed print (last one)', 9500, 1),
    ];
  }

  static Map<String, dynamic> _product(String id, String name, int priceMinor, int stock) =>
      <String, dynamic>{'id': id, 'name': name, 'price_minor': priceMinor, 'currency': 'USD', 'stock': stock};
}

/// The backend of `examples/news_app`: headlines for all, some articles for
/// subscribers only. The server decides, whatever the app shows.
abstract final class News {
  static const _articles = <(String, String, bool, String)>[
    ('rain', 'Rain at last', false, 'The first rain in forty days fell over the valley this morning.'),
    ('bridge', 'The bridge that took a century', true, 'Drawn in 1926, finished last week: the story of a bridge.'),
    ('bakers', 'Night shift with the bakers', true, 'At two in the morning the street smells of bread.'),
  ];

  static List<Map<String, dynamic>> headlines() => [
    for (final (id, title, premium, _) in _articles) <String, dynamic>{'id': id, 'title': title, 'premium': premium},
  ];

  static Map<String, dynamic> article(String? id, {required bool subscribed}) {
    for (final (own, title, premium, body) in _articles) {
      if (own != id) continue;
      if (premium && !subscribed) throw ApiFailure(403, SampleCodes.subscribersOnly, 'For subscribers');
      return <String, dynamic>{'id': own, 'title': title, 'premium': premium, 'body': body};
    }
    throw ApiFailure(404, Codes.notFound, 'No such article');
  }
}
