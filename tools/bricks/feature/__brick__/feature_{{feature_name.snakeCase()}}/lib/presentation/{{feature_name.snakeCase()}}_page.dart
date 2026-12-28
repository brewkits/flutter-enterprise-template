import 'dart:async';

import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:feature_{{feature_name.snakeCase()}}/domain/models/{{feature_name.snakeCase()}}_item.dart';
import 'package:feature_{{feature_name.snakeCase()}}/presentation/{{feature_name.snakeCase()}}_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';

class {{feature_name.pascalCase()}}Page extends StatefulWidget {
  const {{feature_name.pascalCase()}}Page({required this.cubit, super.key});

  final {{feature_name.pascalCase()}}Cubit cubit;

  @override
  State<{{feature_name.pascalCase()}}Page> createState() => _{{feature_name.pascalCase()}}PageState();
}

class _{{feature_name.pascalCase()}}PageState extends BasePageState<{{feature_name.pascalCase()}}Page, List<{{feature_name.pascalCase()}}Item>, {{feature_name.pascalCase()}}Cubit> {
  @override
  {{feature_name.pascalCase()}}Cubit provideCubit() => widget.cubit;

  @override
  void initState() {
    super.initState();
    unawaited(cubit.load());
  }

  @override
  Widget buildContentState(BuildContext context, DataState<List<{{feature_name.pascalCase()}}Item>> state) {
    return Scaffold(
      // TODO(team): move the title to the app's localizations.
      appBar: AppBar(title: const Text('{{feature_name.pascalCase()}}')),
      body: state.when(
        initial: buildLoadingState,
        loading: buildLoadingState,
        empty: () => buildEmptyState(context),
        error: (error) => buildErrorState(resolveLocalizedMessage(error)),
        success: (items) => RefreshIndicator(
          onRefresh: cubit.load,
          child: ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, index) => ListTile(title: Text(items[index].title)),
          ),
        ),
      ),
    );
  }
}
