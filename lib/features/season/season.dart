/// The season the school sets on the server (`season` in `GET /app/settings`,
/// see [AppSettings]): a header greeting and, optionally, its own full-screen
/// opening artwork and a picture strip on the home.
///
/// The answer may arrive before [from] and stay cached after [until], so the
/// phone checks [isLive] itself. Parsing never throws: a wrong value falls
/// back alone, and a season without a usable id or end is dropped.
class Season {
  final String id;

  /// Replaces the home header's "Chào buổi …," line while live.
  final String? greeting;

  /// The opening is shown once a calendar day instead of once.
  final bool daily;

  final DateTime? from;
  final DateTime until;

  /// The opening artwork.
  final SeasonFile? scene;

  /// The strip under the home header.
  final SeasonBanner? banner;

  const Season({
    required this.id,
    required this.until,
    this.from,
    this.greeting,
    this.daily = false,
    this.scene,
    this.banner,
  });

  bool isLive(DateTime now) =>
      (from == null || !now.isBefore(from!)) && now.isBefore(until);

  static final _id = RegExp(r'^[A-Za-z0-9_.\-]{1,64}$');

  static DateTime? _time(Object? v) =>
      v is String ? DateTime.tryParse(v) : null;

  static Season? parse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final until = _time(raw['until']);
    final from = _time(raw['from']);
    if (id is! String || !_id.hasMatch(id) || until == null) return null;
    // An unreadable start must not show anything early.
    if (raw['from'] != null && from == null) return null;
    final g = raw['greeting'];
    final greeting = g is String ? g.trim() : '';
    return Season(
      id: id,
      until: until,
      from: from,
      greeting: greeting.isEmpty
          ? null
          : String.fromCharCodes(greeting.runes.take(40)),
      daily: raw['show'] == 'daily',
      scene: SeasonFile.parse(raw['scene'], SeasonFile.sceneMax),
      banner: SeasonBanner.parse(raw['banner']),
    );
  }
}

/// A file `GET /app/scene/:sha256` serves: the artwork or a strip image.
class SeasonFile {
  /// The largest artwork and strip image a phone takes.
  static const int sceneMax = 800 * 1024;
  static const int bannerMax = 400 * 1024;

  /// 64 lowercase hex characters.
  final String sha256;
  final int size;
  final int maxBytes;

  const SeasonFile({
    required this.sha256,
    required this.size,
    required this.maxBytes,
  });

  static final _hash = RegExp(r'^[0-9a-f]{64}$');

  static SeasonFile? parse(Object? raw, int maxBytes) {
    if (raw is! Map) return null;
    final h = raw['sha256'];
    final size = raw['size'];
    if (h is! String || size is! int) return null;
    if (size <= 0 || size > maxBytes) return null;
    final hash = h.toLowerCase();
    return _hash.hasMatch(hash)
        ? SeasonFile(sha256: hash, size: size, maxBytes: maxBytes)
        : null;
  }
}

class SeasonBanner {
  final SeasonFile light;
  final SeasonFile? dark;
  final String alt;

  /// Width over height, 2 to 6.
  final double ratio;

  const SeasonBanner({
    required this.light,
    required this.ratio,
    this.dark,
    this.alt = '',
  });

  static SeasonBanner? parse(Object? raw) {
    if (raw is! Map) return null;
    final light = SeasonFile.parse(raw['light'], SeasonFile.bannerMax);
    final ratio = raw['ratio'];
    if (light == null || ratio is! num || !(ratio >= 2 && ratio <= 6)) {
      return null;
    }
    final alt = raw['alt'];
    return SeasonBanner(
      light: light,
      dark: SeasonFile.parse(raw['dark'], SeasonFile.bannerMax),
      alt: alt is String
          ? String.fromCharCodes(alt.trim().runes.take(120))
          : '',
      ratio: ratio.toDouble(),
    );
  }
}
