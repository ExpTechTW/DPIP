/// Synthetic active events for UI work, swapped in by
/// `--dart-define=DPIP_DEMO_EVENTS=true`.
///
/// Every card is generated relative to [AppTime.utc] on each request, so the
/// list stays active for as long as the app is open. The set is the same one
/// the preview test draws: one card without a lifetime, three with a deadline,
/// an open-ended tsunami warning, a later report and a manual announcement.
library;

import 'package:dpip/core/error/failure.dart';
import 'package:dpip/core/error/result.dart';
import 'package:dpip/core/realtime/app_time.dart';
import 'package:dpip/features/events/domain/event_card.dart';
import 'package:dpip/features/events/domain/event_hazard.dart';
import 'package:dpip/features/events/domain/event_repository.dart';

class DemoEventRepository implements EventRepository {
  const DemoEventRepository();

  @override
  Future<Result<List<EventCard>>> events({String? regionCode}) async =>
      Ok(_cards());

  @override
  Future<Result<List<EventCard>>> activeEvents({String? regionCode}) async =>
      Ok(_cards());

  @override
  Future<Result<EventCardDetail>> detail({
    required int id,
    String? regionCode,
  }) async {
    for (final card in _cards()) {
      if (card.id == id) {
        return Ok(EventCardDetail(lang: card.lang, reports: [_reportOf(card)]));
      }
    }
    return const Err(NotFoundFailure('No demo event'));
  }

  /// The townships each card covers, by card id, so opening one on its map has
  /// an area to draw and frame. Only a detail carries it, as upstream.
  static const Map<int, List<int>> _areas = {
    // Taipei.
    2001: [100, 103, 104, 105, 106, 108, 110, 111, 112, 114, 115, 116],
    // Northern Hualien.
    2002: [970, 971, 972, 973, 974],
    // The east coast, Toucheng to Taitung.
    2003: [261, 263, 268, 270, 272, 970, 971, 974, 977, 962, 961, 950],
    // Xitun, Taichung.
    2004: [407],
    // Mountain Nantou.
    2005: [544, 545, 546, 555, 556],
    // Ren'ai and Xinyi, Nantou.
    2006: [546, 556],
    // Taipei.
    2007: [100, 103, 104, 105, 106, 108, 110, 111, 112, 114, 115, 116],
  };

  static List<EventCard> _cards() {
    final now = AppTime.utc;
    DateTime at(int minutesAgo) => now.subtract(Duration(minutes: minutesAgo));
    return [
      _card(
        id: 2001,
        type: 'thunderstorm',
        hazard: EventHazard.thunderstorm,
        title: '大雷雨即時訊息',
        subtitle: '雷雨即時訊息',
        send: at(2),
        expires: now.add(const Duration(minutes: 30)),
      ),
      _card(
        id: 2002,
        type: 'earthquake',
        hazard: EventHazard.earthquake,
        title: '地震報告',
        subtitle: '花蓮縣近海 規模 4.2',
        send: at(5),
        expires: now.add(const Duration(days: 1)),
      ),
      _card(
        id: 2003,
        type: 'tsunami.warning',
        hazard: EventHazard.tsunami,
        serial: 3,
        kind: EventReportKind.update,
        title: '海嘯警報',
        subtitle: '海嘯警報 [15:35]',
        send: at(10),
        expiresOpen: true,
      ),
      _card(
        id: 2004,
        type: 'roadClose',
        hazard: EventHazard.roadClosure,
        serial: 2,
        kind: EventReportKind.update,
        title: '道路封閉',
        subtitle: '臺中市西屯區道路封閉',
        send: at(12),
        expires: now.add(const Duration(hours: 4)),
      ),
      _card(
        id: 2005,
        type: 'heavy-rain',
        hazard: EventHazard.heavyRain,
        title: '大雨特報',
        subtitle: '低壓帶影響，易有短延時強降雨，請注意雷擊與強陣風',
        send: at(18),
        expires: now.add(const Duration(hours: 6)),
      ),
      _card(
        id: 2006,
        type: 'debrisFlowLandSlide',
        hazard: EventHazard.debrisFlow,
        title: '土石流黃色警戒',
        subtitle: '土石流黃色警戒發布',
        send: at(25),
        expires: now.add(const Duration(hours: 12)),
      ),
      _card(
        id: 2007,
        type: 'announcement',
        hazard: EventHazard.announcement,
        title: '【演練】地震避難演練',
        subtitle: '臺北市 10:00 地震避難演練',
        send: at(45),
        expires: now.add(const Duration(days: 1)),
      ),
    ];
  }

  static EventCard _card({
    required int id,
    required String type,
    required EventHazard hazard,
    required String title,
    required String subtitle,
    required DateTime send,
    DateTime? expires,
    bool expiresOpen = false,
    int serial = 1,
    EventReportKind kind = EventReportKind.issue,
  }) => EventCard(
    id: id,
    serial: serial,
    kind: kind,
    type: type,
    hazard: hazard,
    hazardCode: hazard.code,
    status: 1,
    author: 'cwa',
    lang: 'zh-TW',
    title: title,
    subtitle: subtitle,
    send: send,
    expires: expires,
    expiresOpen: expiresOpen,
    hasPolygon: false,
  );

  static EventReport _reportOf(EventCard card) => EventReport(
    id: card.id,
    serial: card.serial,
    kind: card.kind,
    type: card.type,
    hazard: card.hazard,
    hazardCode: card.hazardCode,
    status: card.status,
    author: card.author,
    lang: card.lang,
    requestedLang: card.requestedLang,
    title: card.title,
    subtitle: card.subtitle,
    send: card.send,
    expires: card.expires,
    expiresOpen: card.expiresOpen,
    hasPolygon: card.hasPolygon,
    area: _areas[card.id]!,
  );
}
