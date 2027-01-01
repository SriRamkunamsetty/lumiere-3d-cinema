import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/liquid_motion.dart';

/// Exact District-style Show Timing Screen:
/// • Vertical rotated month pill dividers (DEC / JAN)
/// • Solid black selected date tile, clean borderless unselected dates
/// • Outlined pill filter chips (Filters ⌄, Recliner, After 6 PM)
/// • "Showing the Popular cinemas ⌄" with dotted underline
/// • Flat full-width theater rows separated by subtle hairlines, branded theater emblem,
///   "2.3 km | No cancellation", light grey showtime tiles with night crescent moon icon
///   and "4K DOLBY ATMOS" caption underneath each box
/// • Floating bottom Offers Pill with overlapping colorful circular bank/offer badges!
class ShowtimeSelectionScreen extends ConsumerStatefulWidget {
  const ShowtimeSelectionScreen({super.key, required this.movie});
  final Movie movie;

  @override
  ConsumerState<ShowtimeSelectionScreen> createState() => _ShowtimeSelectionScreenState();
}

class _ShowtimeSelectionScreenState extends ConsumerState<ShowtimeSelectionScreen> {
  int _dayOffset = 0;
  bool _after6pm = false;
  bool _reclinerOnly = false;
  String _sortLabel = 'Popular cinemas';
  final Set<String> _savedCinemas = {};

  static const _times = [
    (18, 45, 'From ₹100', '2D', '4K DOLBY ATMOS', false),
    (22, 15, 'From ₹100', '2D', '4K DOLBY ATMOS', true),
    (11, 0, 'From ₹100', '2D', '4K LASER', false),
    (14, 30, 'From ₹100', '2D', '4K DOLBY ATMOS', false),
  ];

  double _distanceFor(Cinema cinema, int index) {
    final name = cinema.name.toLowerCase();
    if (name.contains('ravi priya')) return 2.3;
    if (name.contains('krishna')) return 0.2;
    if (name.contains('sai balaji')) return 12.8;
    const defaults = [1.8, 4.2, 5.6, 7.1];
    return defaults[index % defaults.length];
  }

  // Branded theater emblems inspired by real cinema icons
  ({String text, List<Color> colors, Color textColor, bool circle}) _emblemFor(
    Cinema cinema,
    int index,
  ) {
    final name = cinema.name.toLowerCase();
    if (name.contains('ravi priya')) {
      return (
        text: 'RP',
        colors: const [Color(0xFF4A2508), Color(0xFF1A0D02)],
        textColor: const Color(0xFFF5C96B),
        circle: false,
      );
    }
    if (name.contains('krishna')) {
      return (
        text: 'GK',
        colors: const [Color(0xFF111827), Color(0xFF1F2937)],
        textColor: const Color(0xFFFACC15),
        circle: true,
      );
    }
    if (name.contains('sai balaji')) {
      return (
        text: 'SB',
        colors: const [Color(0xFF2E1065), Color(0xFF0F172A)],
        textColor: const Color(0xFFFBBF24),
        circle: true,
      );
    }
    final palettes = [
      const (Color(0xFF3F1D10), Color(0xFF190B05), Color(0xFFF4C563), false),
      const (Color(0xFF0F172A), Color(0xFF1E293B), Color(0xFF38BDF8), true),
      const (Color(0xFF3B0764), Color(0xFF17032A), Color(0xFFFBBF24), true),
    ];
    final p = palettes[index % palettes.length];
    final initials = cinema.name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    return (text: initials.isEmpty ? 'LC' : initials, colors: [p.$1, p.$2], textColor: p.$3, circle: p.$4);
  }

  void _openOffersSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Available offers', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.ink)),
                  const Spacer(),
                  IconButton(icon: Icon(Icons.close_rounded, color: context.ink), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              const SizedBox(height: 8),
              const _OfferSheetRow(color: Color(0xFF97144D), label: 'AXIS', title: '25% off up to ₹150', subtitle: 'On Axis Bank Credit Cards • Min 2 tickets'),
              const _OfferSheetRow(color: Color(0xFFF59E0B), label: 'ICICI', title: 'Buy 1 Get 1 Free', subtitle: 'Select ICICI Sapphiro & Coral cards'),
              const _OfferSheetRow(color: Color(0xFF004C8F), label: 'HDFC', title: 'Flat ₹75 instant cashback', subtitle: 'Pay via HDFC UPI or Millennia Card'),
              const _OfferSheetRow(color: Color(0xFFDC2626), label: 'UPI', title: 'Up to ₹100 scratch card', subtitle: 'First booking via GPay / PhonePe'),
            ],
          ),
        ),
      ),
    );
  }

  void _openSortSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: ['Popular cinemas', 'Nearest first', 'Lowest price'].map((opt) {
            final active = _sortLabel == opt;
            return ListTile(
              title: Text(opt, style: TextStyle(fontWeight: active ? FontWeight.w800 : FontWeight.w500, color: context.ink)),
              trailing: active ? Icon(Icons.check_rounded, color: context.ink) : null,
              onTap: () {
                setState(() => _sortLabel = opt);
                Navigator.pop(ctx);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cinemas = ref.watch(nearbyCinemasProvider);
    final now = DateTime.now();
    final selectedDay = DateTime(now.year, now.month, now.day + _dayOffset);
    final movie = widget.movie;

    // Build date strip items including vertical rotated month pill whenever month changes
    final dateWidgets = <Widget>[];
    int? prevMonth;
    for (int i = 0; i < 7; i++) {
      final d = DateTime(now.year, now.month, now.day + i);
      if (prevMonth != d.month) {
        dateWidgets.add(
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Container(
              width: 24,
              height: 60,
              decoration: BoxDecoration(
                color: context.isDark ? const Color(0xFF1E1E24) : const Color(0xFFF1F1F4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: RotatedBox(
                  quarterTurns: 3,
                  child: Text(
                    DateFormat('MMM').format(d).toUpperCase(),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: context.isDark ? Colors.white70 : const Color(0xFF3F3F46),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        prevMonth = d.month;
      }
      final active = i == _dayOffset;
      final dayLabel = i == 0 ? 'Today' : DateFormat('EEE').format(d);
      dateWidgets.add(
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: LiquidTap(
            onTap: () => setState(() => _dayOffset = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              width: 56,
              height: 60,
              decoration: BoxDecoration(
                color: active ? context.ink : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    DateFormat('dd').format(d),
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                      color: active ? context.bg : context.ink,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    dayLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? context.bg.withValues(alpha: 0.9) : context.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final sortedIndices = List<int>.generate(cinemas.length, (i) => i);
    if (_sortLabel == 'Nearest first') {
      sortedIndices.sort((a, b) => _distanceFor(cinemas[a], a).compareTo(_distanceFor(cinemas[b], b)));
    }
    final sortedCinemas = sortedIndices.map((i) => cinemas[i]).toList();

    return Scaffold(
      backgroundColor: context.bg,
      appBar: AppBar(
        backgroundColor: context.bg,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(movie.title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.ink, letterSpacing: -0.2)),
            const SizedBox(height: 1),
            Text(
              '${movie.certification} • ${movie.languages.first} • ${movie.formattedDuration}',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: context.mutedText),
            ),
          ],
        ),
        actions: [
          IconButton(icon: Icon(Icons.search_rounded, color: context.ink), onPressed: () {}),
        ],
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.only(bottom: 108),
            children: [
              // Horizontal Date Strip with Vertical Rotated Month Pills (DEC | JAN)
              SizedBox(
                height: 70,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  children: dateWidgets,
                ),
              ),

              // Outlined Pill Filter Row: Filters ⌄ • Recliner • After 6 PM
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _OutlinePillButton(
                        active: _reclinerOnly || _after6pm,
                        onTap: _openSortSheet,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.tune_rounded, size: 15, color: context.ink),
                            const SizedBox(width: 5),
                            Text('Filters', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: context.ink)),
                            const SizedBox(width: 2),
                            Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: context.ink),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _OutlinePillButton(
                        active: _reclinerOnly,
                        onTap: () => setState(() => _reclinerOnly = !_reclinerOnly),
                        child: Text(
                          'Recliner',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _reclinerOnly ? context.bg : context.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _OutlinePillButton(
                        active: _after6pm,
                        onTap: () => setState(() => _after6pm = !_after6pm),
                        child: Text(
                          'After 6 PM',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: _after6pm ? context.bg : context.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // "Showing the Popular cinemas ⌄" with dotted underline
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                child: GestureDetector(
                  onTap: _openSortSheet,
                  child: Row(
                    children: [
                      Text('Showing the ', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: context.ink)),
                      Container(
                        padding: const EdgeInsets.only(bottom: 1),
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: context.ink.withValues(alpha: 0.7),
                              width: 1.2,
                              style: BorderStyle.solid,
                            ),
                          ),
                        ),
                        child: Text(
                          _sortLabel,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.ink),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: context.ink),
                    ],
                  ),
                ),
              ),

              // Flat Full-Width Theater Sections with thin hairline separators
              for (int idx = 0; idx < sortedCinemas.length; idx++) ...[
                Builder(builder: (context) {
                  final cinema = sortedCinemas[idx];
                  final saved = _savedCinemas.contains(cinema.id);
                  final emblem = _emblemFor(cinema, idx);
                  final slots = _times.where((t) {
                    if (_after6pm && t.$1 < 18) return false;
                    return true;
                  }).toList();

                  return Container(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: context.borderCol, width: 0.9),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            // Branded Cinema Emblem
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: emblem.colors,
                                ),
                                borderRadius: BorderRadius.circular(emblem.circle ? 22 : 10),
                                border: Border.all(
                                  color: emblem.textColor.withValues(alpha: 0.35),
                                  width: 1,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  emblem.text,
                                  style: TextStyle(
                                    color: emblem.textColor,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      cinema.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: context.ink,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(Icons.chevron_right_rounded, size: 18, color: context.mutedText),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                saved ? Icons.bookmark_rounded : Icons.bookmark_outline_rounded,
                                color: saved ? context.ink : context.mutedText,
                                size: 22,
                              ),
                              onPressed: () {
                                setState(() {
                                  if (saved) {
                                    _savedCinemas.remove(cinema.id);
                                  } else {
                                    _savedCinemas.add(cinema.id);
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        // Distance | No cancellation
                        Row(
                          children: [
                            Text(
                              '${_distanceFor(cinema, sortedIndices[idx]).toStringAsFixed(1)} km',
                              style: TextStyle(fontSize: 12, color: context.mutedText, fontWeight: FontWeight.w500),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Container(width: 1, height: 12, color: context.borderCol),
                            ),
                            Text(
                              'No cancellation',
                              style: TextStyle(fontSize: 12, color: context.mutedText, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Showtime Boxes + Format Caption Underneath
                        Wrap(
                          spacing: 10,
                          runSpacing: 14,
                          children: slots.map((t) {
                            final starts = DateTime(selectedDay.year, selectedDay.month, selectedDay.day, t.$1, t.$2);
                            final formatted = DateFormat('hh:mm a').format(starts);
                            final isNight = t.$6;

                            return LiquidTap(
                              onTap: () {
                                final show = Showtime(
                                  id: '${cinema.id}-${t.$1}${t.$2}',
                                  movieId: movie.id,
                                  hall: CinemaHall(
                                    id: 'hall-${cinema.id}',
                                    cinemaId: cinema.id,
                                    name: '${cinema.name.split(',').first.trim()} • Audi 1',
                                    auditoriumType: _reclinerOnly ? 'recliner' : 'luxury',
                                    totalSeats: 68,
                                    screenAspectRatio: 2.39,
                                  ),
                                  cinema: cinema,
                                  language: movie.languages.first,
                                  format: t.$4,
                                  startsAt: starts,
                                  endsAt: starts.add(Duration(minutes: movie.durationMinutes)),
                                  convenienceFeePaise: 3500,
                                  taxRatePercent: 18,
                                  holdDurationSeconds: 300,
                                );
                                context.push('/cinema-3d', extra: {'movie': movie, 'showtime': show});
                              },
                              child: Column(
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Container(
                                        width: 126,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
                                        decoration: BoxDecoration(
                                          color: context.isDark ? const Color(0xFF1A1A20) : const Color(0xFFF5F5F7),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Column(
                                          children: [
                                            Text(
                                              formatted,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: context.ink,
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${t.$3} • ${t.$4}',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w500,
                                                color: context.mutedText,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isNight)
                                        const Positioned(
                                          top: 5,
                                          right: 6,
                                          child: Icon(
                                            Icons.nightlight_round,
                                            size: 13,
                                            color: Color(0xFF2B8CEE),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    t.$5,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                      color: context.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  );
                }),
              ],

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: Text(
                  '${sortedCinemas.length} theatres have shows',
                  style: TextStyle(fontSize: 12.5, color: context.mutedText),
                ),
              ),
            ],
          ),

          // Floating Bottom "See 34 offers" Pill with overlapping colorful bank circles
          Positioned(
            left: 16,
            right: 16,
            bottom: 18,
            child: SafeArea(
              top: false,
              child: LiquidTap(
                scaleDown: 0.97,
                onTap: _openOffersSheet,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: context.isDark ? const Color(0xFF1A1A20) : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: context.borderCol),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: context.isDark ? 0.5 : 0.12),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 102,
                        height: 30,
                        child: Stack(
                          children: const [
                            _OfferAvatar(left: 0, bg: Colors.white, fg: Color(0xFF97144D), label: 'AX', border: true),
                            _OfferAvatar(left: 22, bg: Color(0xFFF59E0B), fg: Colors.white, label: 'IC'),
                            _OfferAvatar(left: 44, bg: Color(0xFF1E3A8A), fg: Colors.white, label: 'HD'),
                            _OfferAvatar(left: 66, bg: Color(0xFFDC2626), fg: Colors.white, label: '%'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'See 34 offers',
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: context.ink),
                            ),
                            Text(
                              'Explore all offers',
                              style: TextStyle(fontSize: 11, color: context.mutedText),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: context.ink, size: 20),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OutlinePillButton extends StatelessWidget {
  const _OutlinePillButton({required this.active, required this.onTap, required this.child});
  final bool active;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LiquidTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? context.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? context.ink : context.borderCol, width: 1.1),
        ),
        child: child,
      ),
    );
  }
}

class _OfferAvatar extends StatelessWidget {
  const _OfferAvatar({
    required this.left,
    required this.bg,
    required this.fg,
    required this.label,
    this.border = false,
  });

  final double left;
  final Color bg;
  final Color fg;
  final String label;
  final bool border;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: border ? const Color(0xFFE5E7EB) : Colors.white, width: 1.6),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: fg),
          ),
        ),
      ),
    );
  }
}

class _OfferSheetRow extends StatelessWidget {
  const _OfferSheetRow({required this.color, required this.label, required this.title, required this.subtitle});
  final Color color;
  final String label;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
            child: Center(child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: context.ink)),
                Text(subtitle, style: TextStyle(fontSize: 11.5, color: context.mutedText)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
