import 'dart:async';

import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:core_domain/router/app_page_route.dart';
import 'package:core_error/error_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_purchases/flutter_base_purchases.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:go_router/go_router.dart';
import 'package:news_app/news_api.dart';

class HeadlinesCubit extends BaseCubit<List<Article>> {
  HeadlinesCubit(this._api) : super();

  final NewsApi _api;

  Future<void> load() => requestData(request: _api.headlines);
}

class HeadlinesPage extends StatefulWidget {
  const HeadlinesPage({super.key});

  @override
  State<HeadlinesPage> createState() => _HeadlinesPageState();
}

class _HeadlinesPageState extends BasePageState<HeadlinesPage, List<Article>, HeadlinesCubit> {
  @override
  HeadlinesCubit provideCubit() => HeadlinesCubit(di<NewsApi>())..load();

  @override
  Widget buildContentState(BuildContext context, DataState<List<Article>> state) => Scaffold(
    appBar: AppBar(
      title: const Text('The Valley Post'),
      actions: [
        IconButton(
          tooltip: 'Settings',
          onPressed: () => context.push(AppPageRoute.settings),
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    ),
    body: state.maybeWhen(
      success: (articles) => RefreshIndicator(
        onRefresh: cubit.load,
        child: ListView(
          children: [
            for (final article in articles)
              ListTile(
                key: Key('news.${article.id}'),
                title: Text(article.title),
                trailing: article.premium ? const Icon(Icons.lock_outline, semanticLabel: 'For subscribers') : null,
                onTap: () => context.go('${AppPageRoute.home}/article/${article.id}'),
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

class ArticleCubit extends BaseCubit<Article> {
  ArticleCubit(this._api, this._id, SubscriptionCubit subscription) : super() {
    // Paid just now, or signed out: ask the server again.
    _subscription = subscription.stream.map((state) => state.isActive).distinct().listen((_) => load());
    unawaited(load());
  }

  final NewsApi _api;
  final String _id;
  late final StreamSubscription<bool> _subscription;

  Future<void> load() => requestData(
    request: () => _api.article(_id),
    onError: (error) => emit(DataState.error(error)),
  );

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}

class ArticlePage extends StatefulWidget {
  const ArticlePage({required this.id, super.key});

  final String id;

  @override
  State<ArticlePage> createState() => _ArticlePageState();
}

class _ArticlePageState extends BasePageState<ArticlePage, Article, ArticleCubit> {
  @override
  ArticleCubit provideCubit() => ArticleCubit(di<NewsApi>(), widget.id, di<SubscriptionCubit>());

  /// "For subscribers" is an offer on the page, not an error message.
  @override
  void handleErrorState(ErrorMessage error) {
    if (error.apiCode != NewsApi.subscribersOnly) super.handleErrorState(error);
  }

  @override
  Widget buildContentState(BuildContext context, DataState<Article> state) => Scaffold(
    appBar: AppBar(),
    body: Padding(
      padding: const EdgeInsets.all(24),
      child: state.maybeWhen(
        success: (article) => ListView(
          children: [
            Text(article.title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Text(article.body ?? ''),
          ],
        ),
        error: (error) => error.apiCode == NewsApi.subscribersOnly
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('This article is for subscribers.'),
                  const SizedBox(height: 24),
                  BaseButton(
                    key: const Key('news.subscribe'),
                    text: 'Read it with a subscription',
                    // The paywall needs an account: a guest signs in on the
                    // way there.
                    onPressed: () => context.push(paywallPath),
                  ),
                ],
              )
            : Center(
                child: TextButton(onPressed: cubit.load, child: const Text('Try again')),
              ),
        orElse: () => const Center(child: CircularProgressIndicator()),
      ),
    ),
  );
}
