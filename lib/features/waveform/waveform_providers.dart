/// Station waveform feature providers.
library;

import 'package:dpip/core/di/shared_deps.dart';
import 'package:dpip/features/waveform/data/waveform_repository_impl.dart';
import 'package:dpip/features/waveform/data/waveform_station_api.dart';
import 'package:dpip/features/waveform/domain/waveform_repository.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:seedlink/seedlink.dart' show SeedLinkClient;

/// Exposes [WaveformRepository] for the map's 頻譜圖 layer. Nothing connects
/// until that layer follows a channel.
List<SingleChildWidget> waveformProviders(SharedDeps deps) => [
  Provider<WaveformRepository>.value(
    value: WaveformRepositoryImpl(
      WaveformStationApi(deps.apiClient),
      deps.townDirectory,
      follow: const SeedLinkClient(host: 'seedlink.exptech.dev').follow,
    ),
  ),
];
