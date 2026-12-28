import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/router/app_page_route.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_cubit.dart';
import 'package:flutter_base_core/presentation/global_states/authentication_state.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shop_app/cart_cubit.dart';
import 'package:shop_app/shop_api.dart';

const accountPath = '/account';
const checkoutPath = '${AppPageRoute.home}/checkout';

/// The home of this app: its own two tabs.
class ShopTabs extends StatelessWidget {
  const ShopTabs({required this.shell, super.key});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: shell,
    bottomNavigationBar: NavigationBar(
      selectedIndex: shell.currentIndex,
      onDestinationSelected: shell.goBranch,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.storefront_outlined), label: 'Shop'),
        NavigationDestination(icon: Icon(Icons.person_outline), label: 'Account'),
      ],
    ),
  );
}

class ProductsCubit extends BaseCubit<List<Product>> {
  ProductsCubit(this._api) : super();

  final ShopApi _api;

  Future<void> load() => requestData(request: _api.products);
}

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends BasePageState<ProductsPage, List<Product>, ProductsCubit> {
  final CartCubit _cart = di<CartCubit>();

  @override
  ProductsCubit provideCubit() => ProductsCubit(di<ShopApi>())..load();

  @override
  Widget buildContentState(BuildContext context, DataState<List<Product>> state) => Scaffold(
    appBar: AppBar(
      title: const Text('Corner Shop'),
      actions: [
        BlocBuilder<CartCubit, Map<String, int>>(
          bloc: _cart,
          builder: (context, _) => TextButton.icon(
            key: const Key('shop.checkout'),
            onPressed: _cart.count == 0 ? null : () => context.go(checkoutPath),
            icon: const Icon(Icons.shopping_cart_outlined),
            label: Text('${_cart.count}', semanticsLabel: 'Cart, ${_cart.count} items'),
          ),
        ),
      ],
    ),
    body: state.maybeWhen(
      success: (products) => RefreshIndicator(
        onRefresh: cubit.load,
        child: ListView(
          children: [
            for (final product in products)
              ListTile(
                title: Text(product.name),
                subtitle: Text(money(product.priceMinor)),
                trailing: IconButton(
                  key: Key('shop.add.${product.id}'),
                  tooltip: 'Add ${product.name} to the cart',
                  onPressed: () => _cart.add(product.id),
                  icon: const Icon(Icons.add_shopping_cart),
                ),
              ),
          ],
        ),
      ),
      error: (_) => Center(
        child: TextButton(onPressed: cubit.load, child: const Text('Try again')),
      ),
      orElse: () => const Center(child: CircularProgressIndicator()),
    ),
  );
}

/// Open to all; it follows the session for what is personal.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account')),
    body: BlocBuilder<AuthenticationCubit, AuthenticationState>(
      builder: (context, state) => ListView(
        children: [
          switch (state) {
            AuthenticatedState(:final user) => ListTile(
              leading: const Icon(Icons.person),
              title: Text(user.name),
              subtitle: Text(user.email ?? ''),
            ),
            UnAuthenticationState() => ListTile(
              key: const Key('account.signIn'),
              leading: const Icon(Icons.login),
              title: const Text('Sign in'),
              onTap: () => context.push(AppPageRoute.login),
            ),
          },
          // The base's settings: language, dark mode, privacy, sign out,
          // delete account.
          ListTile(
            leading: const Icon(Icons.settings_outlined),
            title: const Text('Settings'),
            onTap: () => context.push(AppPageRoute.settings),
          ),
        ],
      ),
    ),
  );
}
