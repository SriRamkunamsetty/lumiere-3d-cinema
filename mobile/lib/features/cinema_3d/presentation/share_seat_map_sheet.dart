import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/widgets/liquid_motion.dart';
import '../../../shared/widgets/smart_movie_image.dart';

/// Production-grade Shareable Seat Map Modal matching Master Prompt Section 12:
/// • Full 3D Hall View (with glowing blue seat beacon) AND 2D Layout toggle
/// • Movie poster, cinema, date, time, selected seat numbers & estimated price
/// • Clear disclaimer: "PROPOSED SEATS — NOT YET BOOKED" (no private user info exposed!)
/// • WhatsApp, Telegram, Copy Link & Native Share actions!
class ShareSeatMapSheet extends StatefulWidget {
  const ShareSeatMapSheet({
    super.key,
    required this.movie,
    required this.showtime,
    required this.selectedSeatCodes,
    this.estimatedTotalPaise,
    this.allSeats = const [],
    this.snapshotBytes,
  });

  final Movie? movie;
  final Showtime? showtime;
  final List<String> selectedSeatCodes;
  final int? estimatedTotalPaise;
  final List<ShowSeat> allSeats;
  final Uint8List? snapshotBytes;

  @override
  State<ShareSeatMapSheet> createState() => _ShareSeatMapSheetState();
}

class _ShareSeatMapSheetState extends State<ShareSeatMapSheet> {
  final _repaintKey = GlobalKey();
  bool _sharing = false;
  late bool _show2D = widget.snapshotBytes == null;

  String get _shareUrl {
    final movieSlug = (widget.movie?.slug.isNotEmpty == true ? widget.movie!.slug : 'lumiere-show');
    final showId = widget.showtime?.id ?? 'audi-1';
    final seatsParam = widget.selectedSeatCodes.join(',');
    final exp = DateTime.now().add(const Duration(hours: 6)).millisecondsSinceEpoch ~/ 1000;
    return 'https://lumiere-cinema.vercel.app/share?movie=$movieSlug&show=$showId&seats=$seatsParam&exp=$exp';
  }

  String get _shareText {
    final title = widget.movie?.title ?? 'Lumiere 3D Cinema';
    final cinema = widget.showtime?.cinema.name ?? 'Lumiere Royale';
    final when = widget.showtime != null
        ? DateFormat('EEE, d MMM • hh:mm a').format(widget.showtime!.startsAt)
        : 'Upcoming show';
    final seatsText = widget.selectedSeatCodes.isEmpty
        ? 'Check out this 3D auditorium!'
        : 'Proposed seats: ${widget.selectedSeatCodes.join(", ")} (not yet booked)';
    return '$title @ $cinema\n$when\n$seatsText\n$_shareUrl';
  }

  Future<void> _shareImage({String? channelLabel}) async {
    setState(() => _sharing = true);
    try {
      final boundary =
          _repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final img = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/lumiere_3d_seatmap.png');
      await file.writeAsBytes(byteData.buffer.asUint8List());

      await Share.shareXFiles(
        [XFile(file.path)],
        text: _shareText,
        subject: channelLabel != null
            ? 'Lumiere Seats via $channelLabel'
            : 'Proposed Cinema Seats — Lumiere',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Share failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: _shareUrl));
    HapticFeedback.lightImpact();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Shareable seat-map link copied! (Valid 6h, no private data)')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;
    final show = widget.showtime;
    final dateLabel = show != null ? DateFormat('EEE\nd MMM').format(show.startsAt) : 'Today';
    final timeLabel = show != null ? DateFormat('hh:mm a').format(show.startsAt) : '07:30 PM';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: context.borderCol,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Row(
              children: [
                Text(
                  'Share Seat Map',
                  style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800, color: context.ink),
                ),
                const SizedBox(width: 8),
                // Compact 3D / 2D preview switcher
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: context.elevBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: context.borderCol),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MiniModePill(
                        label: '3D',
                        active: !_show2D,
                        onTap: () => setState(() => _show2D = false),
                      ),
                      _MiniModePill(
                        label: '2D',
                        active: _show2D,
                        onTap: () => setState(() => _show2D = true),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: context.ink),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Capturable Luxury Midnight & Champagne-Gold Share Card
            RepaintBoundary(
              key: _repaintKey,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF7B5BF2), Color(0xFF3E299E), Color(0xFFD4AF66)],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7B5BF2).withValues(alpha: 0.30),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(3),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E0B1A),
                    borderRadius: BorderRadius.circular(21),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status Disclaimer Banner
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.45)),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.info_outline_rounded, size: 12, color: Color(0xFFFBBF24)),
                            SizedBox(width: 5),
                            Text(
                              'PROPOSED SEATS — NOT YET BOOKED',
                              style: TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                              ),
                            ),
                          ],
                        ),
                      ),

                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox(
                              width: 50,
                              height: 66,
                              child: SmartMovieImage(source: movie?.posterUrl ?? ''),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  movie?.title ?? 'Lumiere Screening',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${movie?.certification ?? 'UA'} • ${movie?.languages.first ?? 'Telugu'} • ${show?.format ?? '3D'}',
                                  style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  show?.cinema.name ?? 'Lumiere Royale',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Color(0xFFD4AF66), fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                          if (widget.estimatedTotalPaise != null && widget.estimatedTotalPaise! > 0)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text('EST. TOTAL', style: TextStyle(color: Colors.white54, fontSize: 8.5, letterSpacing: 0.8)),
                                Text(
                                  CurrencyFormatter.formatPaise(widget.estimatedTotalPaise!),
                                  style: const TextStyle(color: Color(0xFFF7CF79), fontSize: 15, fontWeight: FontWeight.w900),
                                ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Row(
                        children: [
                          Text(dateLabel, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.2)),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                            child: Text(timeLabel, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 11.5)),
                          ),
                          if (widget.selectedSeatCodes.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.65)),
                                ),
                                child: Text(
                                  'Seats: ${widget.selectedSeatCodes.join(", ")}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Color(0xFFBAE6FD), fontWeight: FontWeight.w800, fontSize: 11.5),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Switchable 3D Full-Hall View / 2D Auditorium Layout
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _show2D
                            ? _Mini2DMapPreview(
                                allSeats: widget.allSeats,
                                selectedCodes: widget.selectedSeatCodes.toSet(),
                              )
                            : Stack(
                                children: [
                                  AspectRatio(
                                    aspectRatio: 16 / 10,
                                    child: widget.snapshotBytes != null
                                        ? Image.memory(widget.snapshotBytes!, fit: BoxFit.cover)
                                        : Container(
                                            color: const Color(0xFF0A0814),
                                            alignment: Alignment.center,
                                            child: const Text(
                                              '3D Blender Sofa Auditorium',
                                              style: TextStyle(color: Colors.white54, fontSize: 12),
                                            ),
                                          ),
                                  ),
                                  Positioned(
                                    left: 8,
                                    top: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(alpha: 0.68),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(color: Colors.white24),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(Icons.view_in_ar_rounded, size: 11, color: Color(0xFF7DD3FC)),
                                          SizedBox(width: 4),
                                          Text(
                                            'FULL 3D HALL VIEW',
                                            style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 0.6),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (widget.selectedSeatCodes.isNotEmpty)
                                    Positioned(
                                      right: 8,
                                      bottom: 8,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2563EB),
                                          borderRadius: BorderRadius.circular(999),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(0xFF38BDF8).withValues(alpha: 0.7),
                                              blurRadius: 10,
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.location_on_rounded, size: 11, color: Colors.white),
                                            const SizedBox(width: 3),
                                            Text(
                                              widget.selectedSeatCodes.join(', '),
                                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 10),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _LegendDot(Color(0xFF2B9BFF), 'Selected'),
                          _LegendDot(Color(0xFF6B7280), 'Available'),
                          _LegendDot(Color(0xFFDC2626), 'Occupied'),
                          _LegendDot(Color(0xFFF59E0B), 'Held'),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Row(
                        children: [
                          Text('LUMIERE', style: TextStyle(color: Color(0xFFD4AF66), fontWeight: FontWeight.w900, letterSpacing: 2.2, fontSize: 11.5)),
                          Spacer(),
                          Text('No account needed to view', style: TextStyle(color: Colors.white54, fontSize: 10)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // 4 Quick Share Channel Buttons: WhatsApp • Telegram • Copy Link • More
            Row(
              children: [
                _ShareActionBtn(
                  icon: Icons.chat_rounded,
                  label: 'WhatsApp',
                  color: const Color(0xFF25D366),
                  onTap: _sharing ? null : () => _shareImage(channelLabel: 'WhatsApp'),
                ),
                const SizedBox(width: 8),
                _ShareActionBtn(
                  icon: Icons.send_rounded,
                  label: 'Telegram',
                  color: const Color(0xFF229ED9),
                  onTap: _sharing ? null : () => _shareImage(channelLabel: 'Telegram'),
                ),
                const SizedBox(width: 8),
                _ShareActionBtn(
                  icon: Icons.link_rounded,
                  label: 'Copy Link',
                  color: const Color(0xFFD4AF66),
                  onTap: _copyLink,
                ),
                const SizedBox(width: 8),
                _ShareActionBtn(
                  icon: Icons.ios_share_rounded,
                  label: 'More',
                  color: context.ink,
                  onTap: _sharing ? null : () => _shareImage(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniModePill extends StatelessWidget {
  const _MiniModePill({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: active ? context.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: active ? context.bg : context.mutedText,
          ),
        ),
      ),
    );
  }
}

class _Mini2DMapPreview extends StatelessWidget {
  const _Mini2DMapPreview({required this.allSeats, required this.selectedCodes});
  final List<ShowSeat> allSeats;
  final Set<String> selectedCodes;

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<ShowSeat>>{};
    for (final s in allSeats) {
      grouped.putIfAbsent(s.rowLabel, () => []).add(s);
    }
    final rows = grouped.keys.toList()..sort();

    return AspectRatio(
      aspectRatio: 16 / 10,
      child: Container(
        color: const Color(0xFF131122),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 170,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF38BDF8),
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [BoxShadow(color: Color(0xFF38BDF8), blurRadius: 8)],
              ),
            ),
            const SizedBox(height: 3),
            const Text('SCREEN', style: TextStyle(color: Colors.white54, fontSize: 8, letterSpacing: 2)),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              const Text('Seat map preview', style: TextStyle(color: Colors.white54, fontSize: 11))
            else
              ...rows.map((r) {
                final seats = grouped[r]!..sort((a, b) => a.seatNumber.compareTo(b.seatNumber));
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 12,
                        child: Text(r, style: const TextStyle(color: Colors.white54, fontSize: 8.5, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 4),
                      ...seats.map((s) {
                        final sel = selectedCodes.contains(s.seatCode);
                        final col = sel
                            ? const Color(0xFF2B9BFF)
                            : s.status == SeatStatus.booked
                                ? const Color(0xFFDC2626)
                                : s.status == SeatStatus.held
                                    ? const Color(0xFFF59E0B)
                                    : const Color(0xFF3A3F52);
                        return Container(
                          margin: EdgeInsets.only(left: s.seatNumber == 3 || s.seatNumber == 9 ? 6 : 2),
                          width: 13,
                          height: 11,
                          decoration: BoxDecoration(
                            color: col,
                            borderRadius: BorderRadius.circular(3),
                            boxShadow: sel ? const [BoxShadow(color: Color(0xFF38BDF8), blurRadius: 6)] : null,
                          ),
                        );
                      }),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _ShareActionBtn extends StatelessWidget {
  const _ShareActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: LiquidTap(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: context.elevBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: context.borderCol),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: context.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ],
    );
  }
}
