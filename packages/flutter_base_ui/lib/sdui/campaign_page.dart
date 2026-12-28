import 'package:core_bloc_base/presentation/base_cubit.dart';
import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/network/ota/module_registry_service.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';

/// Minimal Cubit for CampaignPage to satisfy BasePageState contract.
///
/// Since the page content is fully dynamic (SDUI), this Cubit primarily
/// manages the lifecycle and can be extended to handle manual refresh logic.
class CampaignCubit extends BaseCubit<void> {
  CampaignCubit() : super();
}

/// A fully dynamic page driven by Remote SDUI.
///
/// This page demonstrates the OTA capability: the entire body content is
/// fetched from the Module Registry and rendered as a SDUI tree.
class CampaignPage extends StatefulWidget {
  const CampaignPage({
    required this.cubit,
    required this.campaignName,
    super.key,
  });

  final CampaignCubit cubit;
  final String campaignName;

  @override
  State<CampaignPage> createState() => _CampaignPageState();
}

class _CampaignPageState
    extends BasePageState<CampaignPage, void, CampaignCubit> {
  @override
  CampaignCubit provideCubit() => widget.cubit;

  @override
  Widget buildContentState(BuildContext context, DataState<void> state) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.campaignName),
        centerTitle: true,
      ),
      body: OtaModuleWrapper(
        moduleName: widget.campaignName,
        registry: di.get<IModuleRegistryService>(),
        fallbackWidget: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.grey),
              const SizedBox(height: 16),
              Text(language.campaignUnavailable, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
