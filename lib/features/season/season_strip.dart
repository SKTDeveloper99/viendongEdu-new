import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/remote/app_settings.dart';
import '../../core/remote/app_settings_loader.dart';
import 'season.dart';
import 'season_scene_host.dart';
import 'season_scene_store.dart';

/// The season's picture under a home header, for the whole season. Takes no
/// space at all without a verified stored image. With a stored artwork, a tap
/// opens it again.
class SeasonStrip extends StatefulWidget {
  /// As the neighbouring cards of the home it sits on.
  final EdgeInsets padding;
  final double radius;

  const SeasonStrip({
    super.key,
    this.padding = const EdgeInsets.fromLTRB(12, 8, 12, 4),
    this.radius = 14,
  });

  @override
  State<SeasonStrip> createState() => _SeasonStripState();
}

class _SeasonStripState extends State<SeasonStrip> {
  static final _listen = <Listenable>[
    AppSettings.changes,
    SeasonSceneStore.revision,
    SeasonSceneStore.wake,
  ];

  String? _sha;
  Uint8List? _bytes;

  /// A file that would not decode.
  String? _bad;
  String? _sceneSha;
  Timer? _start;

  @override
  void initState() {
    super.initState();
    SeasonSceneStore.start();
    for (final l in _listen) {
      l.addListener(_changed);
    }
  }

  @override
  void dispose() {
    for (final l in _listen) {
      l.removeListener(_changed);
    }
    _start?.cancel();
    super.dispose();
  }

  void _changed() => setState(() {});

  static bool _isImage(Uint8List b) {
    bool at(int from, List<int> magic) =>
        b.length >= from + magic.length &&
        List.generate(
          magic.length,
          (i) => b[from + i] == magic[i],
        ).every((same) => same);
    return at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) ||
        (at(0, 'RIFF'.codeUnits) && at(8, 'WEBP'.codeUnits));
  }

  /// Read and verified once per file.
  Uint8List? _image(SeasonFile file) {
    if (_sha != file.sha256) {
      final bytes = SeasonSceneStore.readBytes(file);
      if (bytes == null || !_isImage(bytes)) return null;
      _sha = file.sha256;
      _bytes = bytes;
    }
    return _bytes;
  }

  bool _canReplay(SeasonFile? scene) {
    if (scene == null) return false;
    if (_sceneSha == scene.sha256) return true;
    if (SeasonSceneStore.readBytes(scene) == null) return false;
    _sceneSha = scene.sha256;
    return true;
  }

  Future<void> _replay(Season season, SeasonFile scene) async {
    final account = AppSettingsLoader.cacheKey();
    final html = SeasonSceneStore.read(scene);
    if (html == null || account == null || SeasonSceneHost.isOpen) return;
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    if (!mounted) return;
    final now = SeasonSceneStore.now();
    SeasonSceneHost.open(
      context,
      season: season,
      scene: scene,
      html: html,
      sameAccount: () => AppSettingsLoader.cacheKey() == account,
      // Seen now, so it does not also open by itself.
      onShown: () => unawaited(
        prefs?.setString(
          'season_shown_v1_${account}_${season.id}',
          '${now.year}-${now.month}-${now.day}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const none = SizedBox.shrink();
    final season = AppSettings.current.season;
    final banner = season?.banner;
    if (season == null || banner == null) return none;
    final now = SeasonSceneStore.now();
    if (!season.isLive(now)) {
      _start?.cancel();
      final from = season.from;
      if (from != null && now.isBefore(from)) {
        _start = Timer(from.difference(now), _changed);
      }
      return none;
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    final file = dark ? banner.dark ?? banner.light : banner.light;
    final bytes = _image(file);
    if (bytes == null || _bad == file.sha256) return none;
    final scene = season.scene;
    Widget picture = ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: AspectRatio(
        aspectRatio: banner.ratio,
        child: LayoutBuilder(
          builder: (context, box) => Image.memory(
            bytes,
            fit: BoxFit.cover,
            width: box.maxWidth,
            height: box.maxHeight,
            cacheWidth: (box.maxWidth * MediaQuery.devicePixelRatioOf(context))
                .ceil(),
            gaplessPlayback: true,
            semanticLabel: banner.alt.isEmpty ? null : banner.alt,
            errorBuilder: (_, _, _) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _bad = file.sha256);
              });
              return none;
            },
          ),
        ),
      ),
    );
    if (_canReplay(scene)) {
      picture = MergeSemantics(
        child: Semantics(
          button: true,
          label: 'Xem lại lời chào',
          child: GestureDetector(
            onTap: () => _replay(season, scene!),
            child: picture,
          ),
        ),
      );
    }
    return Padding(padding: widget.padding, child: picture);
  }
}
