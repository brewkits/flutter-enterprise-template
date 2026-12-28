import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/router/app_page_route.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:go_router/go_router.dart';
import 'package:shop_app/cart_cubit.dart';
import 'package:shop_app/shop_api.dart';

/// The state is the number of the order that was placed.
class CheckoutCubit extends BaseCubit<String> {
  CheckoutCubit(this._api, this._cart) : super();

  final ShopApi _api;
  final CartCubit _cart;

  Future<void> order() => requestData(
    request: () => _api.order(_cart.state, key: _cart.orderKey),
    onSuccess: (number) {
      _cart.clear();
      emit(DataState.success(number));
    },
  );
}

/// Not in `openRoutes`: the router asks a guest to sign in and then opens it.
class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends BasePageState<CheckoutPage, String, CheckoutCubit> {
  final CartCubit _cart = di<CartCubit>();

  @override
  CheckoutCubit provideCubit() => CheckoutCubit(di<ShopApi>(), _cart);

  @override
  Widget buildContentState(BuildContext context, DataState<String> state) => Scaffold(
    appBar: AppBar(title: const Text('Checkout')),
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: state.maybeWhen(
        success: (number) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Thank you! Your order is $number.', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 24),
            BaseButton(text: 'Back to the shop', onPressed: () => context.go(AppPageRoute.home)),
          ],
        ),
        orElse: () => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${_cart.count} item(s) in your cart'),
            const SizedBox(height: 24),
            BaseButton(
              key: const Key('checkout.order'),
              text: 'Place the order',
              isLoading: state == const DataState<String>.loading(),
              onPressed: cubit.order,
            ),
          ],
        ),
      ),
    ),
  );
}
