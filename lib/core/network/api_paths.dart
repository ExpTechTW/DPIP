/// Wire path constants shared by the region-aware API clients and the ETag
/// interceptor, so the cache's URL markers can never drift from the calls.
library;

/// Single source of truth for the path segments that appear in both a feature's
/// API client and [EtagInterceptor]'s cache policy.
abstract final class ApiPaths {
  /// v2 raster / disaster overlay tiles root (`/api/v2/tiles/<layer>/…`).
  static const String tiles = '/api/v2/tiles';

  /// v1 wind-field binaries (`/api/v1/wind/<model>/<ts>.bin`) — the WND1
  /// grids that drive the particle animation over the wind tiles.
  static const String windV1 = '/api/v1/wind';

  /// Disaster-point tiles: `/api/v2/tiles/dpm/{layer}/{z}/{x}/{y}.mvt`.
  static const String dpm = '/api/v2/tiles/dpm';

  /// v1 basemap vector tiles (`/api/v1/map/tiles/…`).
  static const String mapTilesV1 = '/api/v1/map/tiles/';

  /// Detailed Taiwan street/building vector tiles
  /// (`/api/v1/map/gsi/{z}/{x}/{y}.pbf`). The route name is legacy; the
  /// payload is OpenMapTiles data sourced from OpenStreetMap, not Japan GSI.
  static const String mapOsmV1 = '/api/v1/map/gsi/';

  /// v1 terrain vector tiles (`/api/v1/map/terrain/…`) — the static CDN's
  /// elevation mesh, same XYZ shape as [mapTilesV1].
  static const String mapTerrainV1 = '/api/v1/map/terrain/';

  /// Live EEW list, one-shot (the stream is a topic of [sse]).
  static const String eew = '/api/v2/eq/eew';

  /// The shared stream: one Server-Sent Events connection carrying every topic
  /// named in `?topics=` (comma-separated), each frame named for its topic and
  /// its `data:` base64-gzipped. Opened only through `SseMux`.
  static const String sse = '/api/v1/sse';

  /// Archived `rts.v1` snapshots, one per second: `/api/v3/trem/rts/{seconds}`.
  static const String rtsArchive = '/api/v3/trem/rts';

  /// The seismic station directory — CSV, revalidated with its ETag.
  static const String tremStations = '/resource/station';

  /// Device location registration — `/api/v2/location/{platform}/{token}/…`.
  static const String location = '/api/v2/location/';

  /// Push notification config — `/api/v2/notify/{token}/…`.
  static const String notify = '/api/v2/notify/';

  /// CWA tsunami bulletins — the index, and `/{id}` for one bulletin.
  static const String tsunami = '/api/v1/cwa/tsunami';

  /// The read-only DPIP MCP server (Streamable HTTP, JSON-RPC over POST) that
  /// the AI chat hands its AI service as tools.
  static const String mcp = '/mcp';

  /// [mcp] on the DNS-balanced bare host — the address the AI chat *shows*
  /// users for their own MCP clients. The app itself never calls it (see
  /// `api.md`); it goes through the region-pinned hosts like every other call.
  static const String mcpPublicUrl = 'https://api.core.exptech.dev/mcp';

  /// ExpTech accounts: the sign-in pages, the OAuth 2 server and the web
  /// console share this one origin. There is no second region to fail over to.
  static const String accountOrigin = 'https://manager.exptech.com.tw';

  static const String oauthAuthorize = '/api/v1/oauth2/authorize';
  static const String oauthToken = '/api/v1/oauth2/token';
  static const String oauthUserInfo = '/api/v1/oauth2/userinfo';
  static const String oauthRevoke = '/api/v1/oauth2/revoke';

  /// Where the user manages the account and its tokens.
  static const String accountConsole = '/dashboard';

  /// Where the user deletes the account. The stores accept a web page for this
  /// only when the link leads straight to it, so it is not [accountConsole].
  static const String accountDeletion = '/dashboard/delete-account';
}
