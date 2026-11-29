import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../dday_math.dart';
import '../models.dart';
import '../platform/local_image.dart';
import 'common.dart';

enum FaceSize { card, detail }

const faceFontNames = {FaceFont.light: '가늘게', FaceFont.sans: '기본', FaceFont.serif: '명조', FaceFont.mono: '타자'};

const faceLayoutNames = {
  FaceLayout.split: '나란히',
  FaceLayout.bottom: '아래',
  FaceLayout.center: '가운데',
  FaceLayout.corner: '대각선',
};

Color faceForeground(Dday d) {
  final c = d.style.fontColor;
  if (c != null) return Color(c);
  return d.photoPath == null ? ink : Colors.white;
}

Color faceBackground(Dday d, FaceSize size) =>
    Color.alphaBlend(tint(d.color, size == FaceSize.card ? 0.26 : 0.22), size == FaceSize.card ? surface : paper);

TextStyle faceNumber(Dday d, double base, Color color) {
  final size = base * d.style.fontScale;
  switch (d.style.font) {
    case FaceFont.light:
      return numeral(size, color: color);
    case FaceFont.sans:
      return numeral(size, color: color).copyWith(fontWeight: FontWeight.w400, letterSpacing: -size * 0.03);
    case FaceFont.serif:
      return numeral(
        size,
        color: color,
      ).copyWith(fontFamily: 'serif', fontWeight: FontWeight.w400, letterSpacing: -size * 0.02);
    case FaceFont.mono:
      return numeral(
        size,
        color: color,
      ).copyWith(fontFamily: 'monospace', fontWeight: FontWeight.w300, letterSpacing: -size * 0.05);
  }
}

TextStyle faceText(Dday d, double size, Color color, {FontWeight weight = FontWeight.w500}) {
  final family = switch (d.style.font) {
    FaceFont.serif => 'serif',
    FaceFont.mono => 'monospace',
    _ => null,
  };
  return TextStyle(
    fontSize: size * (0.85 + d.style.fontScale * 0.15),
    fontWeight: d.style.font == FaceFont.light && weight == FontWeight.w500 ? FontWeight.w400 : weight,
    fontFamily: family,
    color: color,
    letterSpacing: -0.3,
  );
}

class DdayFace extends StatelessWidget {
  const DdayFace({
    super.key,
    required this.dday,
    required this.today,
    this.size = FaceSize.card,
    this.resident,
    this.topInset = 0,
    this.bottomInset = 0,
    this.showContent = true,
  });

  final bool showContent;

  final Dday dday;
  final DateTime today;
  final FaceSize size;
  final Character? resident;
  final double topInset;
  final double bottomInset;

  bool get _card => size == FaceSize.card;

  @override
  Widget build(BuildContext context) {
    final d = dday;
    final photo = d.photoPath;
    final fg = faceForeground(d);
    final sub = fg.withValues(alpha: 0.72);
    final shadows = photo == null ? null : const [Shadow(color: Color(0x38000000), blurRadius: 12)];

    final label = ddayLabel(d, today);
    final isDays = label.endsWith('일');
    final rawNumber = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: isDays ? label.substring(0, label.length - 1) : label,
            style: faceNumber(d, _card ? 42 : 96, fg).copyWith(shadows: shadows),
          ),
          if (isDays)
            TextSpan(
              text: ' 일',
              style: faceText(d, _card ? 14 : 22, sub, weight: FontWeight.w400).copyWith(shadows: shadows),
            ),
        ],
      ),
      maxLines: 1,
      softWrap: false,
    );
    Widget fit(Alignment a) => FittedBox(fit: BoxFit.scaleDown, alignment: a, child: rawNumber);

    final next = upcomingMilestones(d, today, count: 1);
    final caption = _card
        ? (d.mode == DdayMode.since && next.isNotEmpty
              ? '${next.first.label}까지 ${next.first.daysLeft}일'
              : dateFmt.format(d.date))
        : '${d.mode == DdayMode.since ? 'SINCE' : 'UNTIL'} ${dateFmt.format(d.date)}';

    final titleRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            d.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: faceText(d, _card ? 16 : 22, fg).copyWith(shadows: shadows),
          ),
        ),
        if (d.style.showIcon) ...[
          SizedBox(width: _card ? 6 : 8),
          Text(d.emoji, style: TextStyle(fontSize: _card ? 13 : 18)),
        ],
        if (_card && d.pinned) ...[const SizedBox(width: 6), Icon(Icons.push_pin, size: 12, color: sub)],
      ],
    );

    final captionRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_card && resident != null) ...[CharacterAvatar(character: resident!, size: 18), const SizedBox(width: 6)],
        Flexible(
          child: Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _card
                ? captionStyle.copyWith(color: sub, shadows: shadows)
                : eyebrowStyle.copyWith(color: sub, shadows: shadows),
          ),
        ),
      ],
    );

    final pad = _card
        ? const EdgeInsets.fromLTRB(20, 18, 20, 18)
        : EdgeInsets.fromLTRB(28, topInset + 12, 28, 36 + bottomInset);
    final gap = SizedBox(height: _card ? 4 : 10);

    final Widget content = switch (d.style.layout) {
      FaceLayout.split => Row(
        crossAxisAlignment: _card ? CrossAxisAlignment.center : CrossAxisAlignment.end,
        children: [
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: _card ? MainAxisAlignment.center : MainAxisAlignment.end,
              children: [titleRow, gap, captionRow],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Align(
              alignment: _card ? Alignment.centerRight : Alignment.bottomRight,
              child: fit(_card ? Alignment.centerRight : Alignment.bottomRight),
            ),
          ),
        ],
      ),
      FaceLayout.bottom => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (!_card) ...[captionRow, gap],
          titleRow,
          SizedBox(height: _card ? 2 : 10),
          fit(Alignment.centerLeft),
        ],
      ),
      FaceLayout.center => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          titleRow,
          SizedBox(height: _card ? 4 : 12),
          fit(Alignment.center),
          if (!_card) ...[gap, captionRow],
        ],
      ),
      FaceLayout.corner => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleRow,
          SizedBox(height: _card ? 4 : 8),
          captionRow,
          const Spacer(),
          Align(alignment: Alignment.bottomRight, child: fit(Alignment.bottomRight)),
        ],
      ),
    };

    return Stack(
      fit: StackFit.expand,
      children: [
        if (photo == null)
          ColoredBox(color: faceBackground(d, size))
        else ...[
          const ColoredBox(color: Color(0xFF2B2926)),
          if (d.style.blur)
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: _card ? 1.6 : 3, sigmaY: _card ? 1.6 : 3, tileMode: TileMode.clamp),
              child: _image(photo),
            )
          else
            _image(photo),
          ColoredBox(color: Color(d.style.overlayColor).withValues(alpha: d.style.overlayOpacity)),
          if (!_card)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.25, 0.7, 1],
                  colors: [Color(0x47000000), Color(0x00000000), Color(0x00000000), Color(0x33000000)],
                ),
              ),
            ),
        ],
        if (showContent)
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Padding(padding: pad, child: content),
          ),
      ],
    );
  }

  Widget _image(String path) => localImageView(
    path,
    fit: BoxFit.cover,
    alignment: Alignment(0, dday.photoFocusY),
    cacheWidth: _card ? 900 : null,
    cacheHeight: _card ? null : 1600,
    errorBuilder: (_, _, _) => const SizedBox(),
  );
}

class DdayCard extends StatelessWidget {
  const DdayCard({super.key, required this.dday, required this.today, this.onTap, this.resident});

  final Dday dday;
  final DateTime today;
  final VoidCallback? onTap;
  final Character? resident;

  static double heightFor(Dday d) => switch (d.style.layout) {
    FaceLayout.split => 116,
    FaceLayout.bottom => 132,
    FaceLayout.center => 132,
    FaceLayout.corner => 140,
  };

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: heightFor(dday) * (0.9 + dday.style.fontScale * 0.1),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DdayFace(dday: dday, today: today, resident: resident),
            Material(
              color: Colors.transparent,
              child: InkWell(onTap: onTap),
            ),
          ],
        ),
      ),
    );
  }
}
