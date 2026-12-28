import 'package:feature_kitchen/domain/kitchen_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  KitchenOrder order(String id) => KitchenOrder(
    id: id,
    stallId: 'A',
    lines: const [],
    status: KitchenStatus.accepted,
    paid: true,
    createdAt: DateTime.utc(2026),
  );

  // Regression: the ticket showed the last 4 characters while the till told
  // the customer the first 4, so "#C8A4" at the counter was "#0D58" in the
  // kitchen.
  test('the ticket code is the one the till shows', () {
    expect(order('c8a4dc5f-e262-4c62-bc39-c0d65b990d58').shortId, 'C8A4');
    expect(order('o1').shortId, 'O1');
  });
}
