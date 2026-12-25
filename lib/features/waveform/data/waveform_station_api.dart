/// The FDSN station service in front of ExpTech's SeedLink relay.
library;

import 'package:dpip/core/network/api_client.dart';

/// Asks which channels are sending data.
class WaveformStationApi {
  const WaveformStationApi(this._client);

  final ApiClient _client;

  static const String queryUrl =
      'https://fdsn.exptech.dev/fdsnws/station/1/query';

  /// The networks with a station around Taiwan, by FDSN code.
  ///
  /// The relay carries the whole world's, 2.6 MB of channel table. It accepts
  /// FDSN's latitude and longitude parameters but does not act on them, so the
  /// networks are what keeps the answer small (3 kB gzipped).
  static const List<String> networks = ['ET', 'IU', 'TW', 'JP', 'PS', 'HK'];

  /// The vertical channels of velocity sensors in the bands that SEED has for
  /// sampling at 10 Hz and up.
  static const String _channels = 'HHZ,EHZ,SHZ,BHZ';

  /// The FDSN text table, one line per channel; empty when no station is
  /// sending, which FDSN answers with a bodyless 204.
  ///
  /// The server sends `no-store` and no ETag, so the ETag cache keeps nothing
  /// and every call is a request.
  Future<String> getChannels() async {
    final body = await _client.getAbsolute(
      queryUrl,
      query: {
        'format': 'text',
        'level': 'channel',
        'network': networks.join(','),
        'channel': _channels,
      },
    );
    return (body as String?) ?? '';
  }
}
