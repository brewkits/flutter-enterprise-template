import 'dart:async';

import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/l10n/localizations.dart' as core_l10n;
import 'package:flutter_base_core/utils/url_launcher.dart';
import 'package:flutter_base_purchases/src/paywall_cubit.dart';
import 'package:flutter_base_purchases/src/purchase_store.dart';
import 'package:flutter_base_purchases/src/purchases_config.dart';
import 'package:flutter_base_purchases/src/subscription_cubit.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

/// The plans, or the user's plan when there is one. Has what both stores
/// require on such a page: the store's own price and period, how it renews
/// and ends, a restore button, and the terms and privacy links.
class PaywallPage extends StatefulWidget {
  const PaywallPage({
    required this.cubit,
    required this.config,
    required this.storeId,
    super.key,
  });

  final PaywallCubit cubit;
  final PurchasesConfig config;

  /// [PurchaseStore.id], for the link to the store's subscription page.
  final String storeId;

  @override
  State<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends BasePageState<PaywallPage, List<StoreProduct>, PaywallCubit> {
  int _selected = 0;

  @override
  PaywallCubit provideCubit() => widget.cubit;

  @override
  void initState() {
    super.initState();
    unawaited(cubit.load());
  }

  @override
  Widget buildContentState(
    BuildContext context,
    DataState<List<StoreProduct>> state,
  ) {
    final language = core_l10n.AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(language.paywallTitle)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: BlocBuilder<SubscriptionCubit, SubscriptionState>(
              bloc: cubit.subscription,
              builder: (context, subscription) => ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (widget.config.header case final header?) ...[
                    header(context),
                    const SizedBox(height: 20),
                  ],
                  if (subscription.isActive)
                    ..._active(language, subscription)
                  else
                    ...state.maybeWhen(
                      success: (plans) => _plans(language, plans, subscription.phase),
                      error: (error) => [
                        Text(
                          resolveLocalizedMessage(error),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        BaseButton(text: language.retry, onPressed: cubit.load),
                      ],
                      orElse: () => const [
                        Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  _links(language, active: subscription.isActive),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _active(
    core_l10n.AppLocalizations language,
    SubscriptionState subscription,
  ) {
    final entitlement = subscription.entitlement!;
    final end = entitlement.expiresAt;
    final date = end == null
        ? null
        : DateFormat.yMMMMd(
            Localizations.localeOf(context).toString(),
          ).format(end.toLocal());
    return [
      Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(Icons.verified_outlined),
          title: Text(language.subscriptionActive),
          subtitle: date == null
              ? null
              : Text(
                  entitlement.willRenew ? language.subscriptionRenewsOn(date) : language.subscriptionEndsOn(date),
                ),
        ),
      ),
    ];
  }

  List<Widget> _plans(
    core_l10n.AppLocalizations language,
    List<StoreProduct> plans,
    PurchasePhase phase,
  ) {
    final selected = _selected.clamp(0, plans.length - 1);
    final busy = phase == PurchasePhase.buying || phase == PurchasePhase.confirming;
    final note = switch (phase) {
      PurchasePhase.pending => language.purchasePending,
      PurchasePhase.confirming => language.purchaseBeingConfirmed,
      _ => null,
    };
    return [
      RadioGroup<int>(
        groupValue: selected,
        onChanged: (i) => setState(() => _selected = i ?? 0),
        child: Column(
          children: [
            for (final (i, plan) in plans.indexed)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: RadioListTile<int>(
                  key: Key('paywall.plan.$i'),
                  value: i,
                  title: Text(plan.title),
                  subtitle: Text(
                    [
                      priceText(language, plan),
                      if (plan.description.isNotEmpty) plan.description,
                    ].join('\n'),
                  ),
                ),
              ),
          ],
        ),
      ),
      if (note != null) ...[
        Text(note, textAlign: TextAlign.center),
        const SizedBox(height: 12),
      ],
      BaseButton(
        key: const Key('paywall.subscribe'),
        text: language.paywallSubscribe,
        isLoading: busy,
        onPressed: () => cubit.subscription.buy(plans[selected]),
      ),
      const SizedBox(height: 12),
      Text(
        language.paywallRenewal,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }

  Widget _links(core_l10n.AppLocalizations language, {required bool active}) => Wrap(
    alignment: WrapAlignment.center,
    children: [
      if (active)
        TextButton(
          key: const Key('paywall.manage'),
          onPressed: () => openUrl(
            widget.storeId == 'google_play'
                ? 'https://play.google.com/store/account/subscriptions'
                : 'https://apps.apple.com/account/subscriptions',
          ),
          child: Text(language.paywallManage),
        )
      else
        TextButton(
          key: const Key('paywall.restore'),
          onPressed: cubit.subscription.restore,
          child: Text(language.paywallRestore),
        ),
      TextButton(
        onPressed: () => openUrl(widget.config.termsUrl),
        child: Text(language.paywallTerms),
      ),
      TextButton(
        onPressed: () => openUrl(widget.config.privacyUrl),
        child: Text(language.paywallPrivacy),
      ),
    ],
  );
}

/// "$4.99 per month", from the store's price and period.
@visibleForTesting
String priceText(core_l10n.AppLocalizations language, StoreProduct plan) => switch (plan.period) {
  null => plan.price,
  BillingPeriod(:final count, unit: BillingUnit.day) => language.pricePerDays(count, plan.price),
  BillingPeriod(:final count, unit: BillingUnit.week) => language.pricePerWeeks(count, plan.price),
  BillingPeriod(:final count, unit: BillingUnit.month) => language.pricePerMonths(count, plan.price),
  BillingPeriod(:final count, unit: BillingUnit.year) => language.pricePerYears(count, plan.price),
};
