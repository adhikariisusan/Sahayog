import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/domain/entities/participant.dart';

/// A person's picture, with a truthful empty state.
///
/// Three distinct states, because they mean three different things:
///
/// * loading — we don't know who this is yet, so show a neutral shimmer
///   rather than a placeholder person who might turn out to be wrong;
/// * no picture — show their initials, which still identifies them;
/// * a broken or slow image — fall back to the initials rather than a
///   grey box, so the header never loses the person's identity.
class SahayogAvatar extends StatelessWidget {
  const SahayogAvatar({super.key, required this.participant, this.size = 40});

  /// Null while the participant is still being fetched.
  const SahayogAvatar.loading({super.key, this.size = 40}) : participant = null;

  final Participant? participant;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final person = participant;

    if (person == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: c.surfaceSubtle, shape: BoxShape.circle),
      );
    }

    final fallback = _Initials(initials: person.initials, size: size);
    final url = person.avatarUrl;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.primarySoft,
        shape: BoxShape.circle,
        border: Border.all(color: c.borderSoft),
      ),
      clipBehavior: Clip.antiAlias,
      child: url == null || url.isEmpty
          ? fallback
          : Image.network(
              url,
              fit: BoxFit.cover,
              width: size,
              height: size,
              // A picture that fails to load must not erase who this is.
              errorBuilder: (context, error, stackTrace) => fallback,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : fallback,
            ),
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials({required this.initials, required this.size});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        initials,
        style: TextStyle(
          color: context.colors.primary,
          fontWeight: FontWeight.w600,
          fontSize: size * 0.38,
          height: 1,
        ),
      ),
    );
  }
}

/// A person's picture and name side by side — the chat header's core, and
/// the same pairing an inbox row uses, so somebody looks the same wherever
/// they appear.
class SahayogPersonLine extends StatelessWidget {
  const SahayogPersonLine({
    super.key,
    required this.participant,
    this.subtitle,
    this.avatarSize = 40,
    this.isLoading = false,
  });

  final Participant? participant;
  final String? subtitle;
  final double avatarSize;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final person = participant;
    // "Loading" and "we asked and there is nobody" read differently: the
    // first is a shimmer, the second is honest text.
    final name = person?.fullName ?? (isLoading ? '' : 'Unknown person');

    return Row(
      children: [
        person == null
            ? SahayogAvatar.loading(size: avatarSize)
            : SahayogAvatar(participant: person, size: avatarSize),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (person == null && isLoading)
                Container(
                  width: 110,
                  height: 13,
                  decoration: BoxDecoration(
                    color: context.colors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(4),
                  ),
                )
              else
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (person != null && person.ratingCount > 0) ...[
                      const SizedBox(width: 6),
                      SahayogRatingBadge(avg: person.ratingAvg!, count: person.ratingCount),
                    ],
                  ],
                ),
              if (subtitle != null) ...[
                const SizedBox(height: 1),
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A provider's cached average rating — "★ 4.8 (12)". Never shown for
/// somebody with no ratings yet, so an empty state never reads as a bad one.
///
/// A single glyph, not a 5-star row: this renders inline next to a name
/// (chat header, accepted-provider row), where a full star row would
/// crowd the name it sits beside. See [SahayogStarRow] for the row form,
/// used where a rating is the thing actually being compared/decided on.
class SahayogRatingBadge extends StatelessWidget {
  const SahayogRatingBadge({super.key, required this.avg, required this.count});

  final double avg;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, size: 14, color: context.colors.coin),
        const SizedBox(width: 2),
        Text(
          '$avg ($count)',
          style: Theme.of(context).textTheme.bodySmall,
          maxLines: 1,
        ),
      ],
    );
  }
}

/// Five stars, partially filled to match [rating] (e.g. 4.6 renders 4 full
/// stars and a 60%-filled 5th) — a row reads at a glance without doing the
/// arithmetic a bare number asks of the reader, which matters most exactly
/// where a rating is actively being weighed (an offer tile, deciding who
/// to hire), not everywhere a rating merely appears.
class SahayogStarRow extends StatelessWidget {
  const SahayogStarRow({super.key, required this.rating, this.size = 13, this.label});

  /// 0–5. Values outside that range are clamped, not asserted — a
  /// mis-seeded value should degrade to a sane visual, not crash a screen.
  final double rating;
  final double size;

  /// Trailing text — typically "4.6 (12)" — since the stars alone don't
  /// carry the review count.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final clamped = rating.clamp(0.0, 5.0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++) ...[
          _PartialStar(fraction: (clamped - i).clamp(0.0, 1.0), size: size),
          if (i != 4) SizedBox(width: size * 0.08),
        ],
        if (label != null) ...[
          SizedBox(width: size * 0.4),
          Text(label!, style: Theme.of(context).textTheme.bodySmall, maxLines: 1),
        ],
      ],
    );
  }
}

class _PartialStar extends StatelessWidget {
  const _PartialStar({required this.fraction, required this.size});

  final double fraction;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Stack(
      children: [
        Icon(Icons.star_rounded, size: size, color: c.border),
        if (fraction > 0)
          ClipRect(
            clipper: _FractionClipper(fraction),
            child: Icon(Icons.star_rounded, size: size, color: c.coin),
          ),
      ],
    );
  }
}

class _FractionClipper extends CustomClipper<Rect> {
  const _FractionClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(_FractionClipper oldClipper) => oldClipper.fraction != fraction;
}
