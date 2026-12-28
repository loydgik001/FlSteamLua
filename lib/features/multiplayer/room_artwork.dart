part of 'multiplayer_page.dart';

class _GamePoster extends StatelessWidget {
  const _GamePoster({required this.service, required this.game});
  final MultiplayerService service;
  final GameEntry game;

  @override
  Widget build(BuildContext context) {
    final poster = service.gamePoster(game.appId);
    Widget image(String url) => NetworkCoverImage(
      key: ValueKey((game.appId, url)),
      settings: service.settings,
      appId: game.appId,
      url: url,
      excludeFromSemantics: true,
      fit: BoxFit.cover,
      placeholder: const SizedBox.shrink(),
      errorBuilder: (_, _, _) =>
          url == game.imageUrl ? const SizedBox.shrink() : image(game.imageUrl),
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        const _Scenery(_Scene.orbit),
        FutureBuilder<String>(
          key: ValueKey(game.appId),
          future: poster,
          builder: (_, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox.shrink();
            }
            final url = snapshot.data;
            return image(url == null || url.isEmpty ? game.imageUrl : url);
          },
        ),
      ],
    );
  }
}

class MultiplayerRoomArtwork extends StatelessWidget {
  const MultiplayerRoomArtwork({super.key, required this.service});
  final MultiplayerService service;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: service.settings,
    builder: (_, _) =>
        _roomImage(service, _RoomAppearance.read(service.settings).background),
  );
}

Widget _roomImage(MultiplayerService service, _Scene scene) {
  final game = service.game;
  if (scene == _Scene.game && game != null) {
    return _GamePoster(service: service, game: game);
  }
  return _Scenery(scene);
}

class _RoomBackdrop extends StatelessWidget {
  const _RoomBackdrop({required this.service, required this.scene});
  final MultiplayerService service;
  final _Scene scene;

  @override
  Widget build(BuildContext context) {
    final surface = ui.SurfaceLevel.page.colorOf(
      ui.Theme.of(context).colorScheme,
    );
    return IgnorePointer(
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, box) {
            final narrow = box.maxWidth < 720;
            return SizedBox(
              height: (box.maxWidth * .38).clamp(262.0, 448.0),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _roomImage(service, scene),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        stops: const [0, .24, .55, .72, 1],
                        colors: [
                          surface,
                          surface.withValues(alpha: .94),
                          surface.withValues(alpha: narrow ? .82 : .55),
                          surface.withValues(alpha: narrow ? .48 : .05),
                          surface.withValues(alpha: .1),
                        ],
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0, .26, .62, 1],
                        colors: [
                          surface.withValues(alpha: .18),
                          surface.withValues(alpha: 0),
                          surface.withValues(alpha: .65),
                          surface,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

enum _Scene {
  game,
  orbit,
  sunset,
  peaks,
  plain;

  String label(AppLocalizations text) => switch (this) {
    game => text.mpGameArt,
    orbit => text.mpOrbit,
    sunset => text.mpSunset,
    peaks => text.mpPeaks,
    plain => text.none,
  };
}

class _Scenery extends StatelessWidget {
  const _Scenery(this.scene);
  final _Scene scene;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _LandscapePainter(scene),
    child: const SizedBox.expand(),
  );
}

// Keep each motif on the open side of the landscape at both nameplate and room sizes.
class _LandscapePainter extends CustomPainter {
  const _LandscapePainter(this.scene);
  final _Scene scene;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final wide = size.aspectRatio > 3.4;
    final center = Offset(
      size.width * (wide ? .8 : .73),
      size.height * (wide ? .48 : .34),
    );
    final radius = math.min(size.width * .12, size.height * .24);
    final sky = switch (scene) {
      _Scene.orbit || _Scene.game => const [
        Color(0xff111935),
        Color(0xff394a97),
        Color(0xffcb9ee6),
      ],
      _Scene.sunset => const [
        Color(0xff854876),
        Color(0xffff9574),
        Color(0xffffd794),
      ],
      _Scene.peaks => const [
        Color(0xff426f89),
        Color(0xff98d7cd),
        Color(0xfffdebc1),
      ],
      _Scene.plain => const <Color>[],
    };
    if (sky.isEmpty) return;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: sky,
        ).createShader(rect),
    );
    final glow = Rect.fromCircle(center: center, radius: radius * 2.4);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            sky.last.withValues(alpha: .68),
            sky.last.withValues(alpha: 0),
          ],
        ).createShader(glow),
    );
    if (scene == _Scene.orbit || scene == _Scene.game) {
      _orbit(canvas, size, center, radius);
    } else {
      _horizon(canvas, size, center, radius);
    }
    canvas.restore();
  }

  void _orbit(Canvas canvas, Size size, Offset center, double radius) {
    final random = math.Random(27);
    final paint = Paint()..color = const Color(0xaff5f6ff);
    for (var i = 0; i < 88; i++) {
      final point = Offset(
        size.width * random.nextDouble(),
        size.height * random.nextDouble(),
      );
      canvas.drawCircle(
        point,
        .45 + random.nextDouble() * radius * .012,
        paint,
      );
    }
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-.32);
    final planet = Rect.fromCircle(center: Offset.zero, radius: radius);
    final orbit = Rect.fromCenter(
      center: Offset.zero,
      width: radius * 3.9,
      height: radius * .76,
    );
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = radius * .047;
    canvas.drawOval(orbit, paint);
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(.38, .34),
          radius: .74,
          colors: [
            Color(0xff322866),
            Color(0xff5654ae),
            Color(0xff93cff5),
            Color(0xffffeccc),
          ],
          stops: [0, .57, .88, 1],
        ).createShader(planet),
    );
    canvas.drawArc(orbit, 0, math.pi, false, paint);
    paint.strokeWidth = radius * .012;
    canvas.drawArc(
      orbit.inflate(radius * .11),
      -.18,
      math.pi + .42,
      false,
      paint,
    );
    canvas.drawCircle(
      Offset(-radius * 1.57, radius * .2),
      radius * .095,
      Paint()..color = const Color(0xffffe7a6),
    );
  }

  void _horizon(Canvas canvas, Size size, Offset center, double radius) {
    final sunset = scene == _Scene.sunset;
    final paint = Paint()..color = const Color(0xfffff4cf);
    canvas.drawCircle(center, radius * .88, paint);
    final horizon = center.dy + radius * .48;
    final hills = sunset
        ? const [Color(0xffbf6371), Color(0xff82436a), Color(0xff472e5b)]
        : const [Color(0xff5fada8), Color(0xff347d80), Color(0xff13465b)];
    for (var layer = 0; layer < hills.length; layer++) {
      final ridge = Path()..moveTo(0, size.height);
      final random = math.Random(layer + 2);
      for (var i = 0; i <= 56; i++) {
        final x = size.width * i / 56;
        final distance = ((x - center.dx).abs() / size.width * 4).clamp(
          0.0,
          1.0,
        );
        final y =
            horizon +
            radius *
                (.82 * layer -
                    distance * (1.3 + math.sin(i * .32 + layer) * .6) +
                    random.nextDouble() * .28);
        ridge.lineTo(x, y);
      }
      ridge.lineTo(size.width, size.height);
      paint.color = hills[layer];
      canvas.drawPath(ridge, paint);
    }
    if (sunset) {
      final sea = Rect.fromLTRB(0, horizon, size.width, size.height);
      paint.shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xfffa9367), Color(0xff792f62)],
      ).createShader(sea);
      canvas.drawRect(sea, paint);
      final random = math.Random(13);
      paint.shader = null;
      paint.color = const Color(0x99ffedbd);
      for (var i = 0; i < 24; i++) {
        final y = horizon + sea.height * i / 24;
        final x = center.dx + (random.nextDouble() - .5) * radius;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x, y),
            width: radius * random.nextDouble() * 1.3,
            height: radius * .04,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_LandscapePainter oldDelegate) =>
      scene != oldDelegate.scene;
}
