import 'package:alchemist/alchemist.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:feature_cockpit/domain/cockpit_models.dart';
import 'package:feature_cockpit/l10n/cockpit_strings.dart';
import 'package:feature_cockpit/presentation/cockpit_cubit.dart';
import 'package:feature_cockpit/presentation/cockpit_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mocktail/mocktail.dart';

class _Cockpit extends MockCubit<CockpitState> implements CockpitCubit {}

void main() {
  goldenTest(
    'cockpit panel mid-demo: a lost response replayed, money conserved',
    fileName: 'cockpit_panel',
    // With no variant to run (see flutter_test_config.dart) goldenTest throws,
    // and depending on the moment that fails the file.
    skip: !AlchemistConfig.current().ciGoldensConfig.enabled,
    builder: () {
      final cubit = _Cockpit();
      when(() => cubit.state).thenReturn(
        const CockpitState(
          open: true,
          applied: 'lost_response',
          appliedSeq: 1,
          server: ServerSnapshot(
            chaos: {'drop_after_commit_next': 1},
            stats: {
              'requests': 128,
              'idempotent_replays_total': 1,
              'chaos_failures': 3,
              'dropped_after_commit': 1,
              'stream_events_replayed': 6,
              'open_streams': 1,
              'txn_count': 12,
              'refresh_calls': 0,
            },
            totals: {'VND': 2000000, 'USD': 100000},
            initialTotals: {'VND': 2000000, 'USD': 100000},
          ),
          outbox: [
            OutboxRow(id: 7, method: 'POST', path: '/v1/shop/orders', status: 'failed', retries: 1, group: 'order-7', lastError: 'connectionError'),
            OutboxRow(id: 8, method: 'POST', path: '/v1/shop/orders/7/pay', status: 'pending', retries: 0, group: 'order-7'),
          ],
        ),
      );
      return SizedBox(
        width: 420,
        height: 1400,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('vi'),
          supportedLocales: const [Locale('vi')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(fontFamily: 'Ahem'),
          home: BlocProvider<CockpitCubit>.value(
            value: cubit,
            // The presets of the reference image: new ones are covered by
            // cockpit_overlay_test, so adding one does not need a new image
            // (made on Linux, where CI compares it).
            child: Material(
              child: CockpitPanel(
                presets: ChaosPreset.all.take(7).toList(),
                stats: CockpitStrings.shownStats.take(8).toList(),
              ),
            ),
          ),
        ),
      );
    },
  );
}
