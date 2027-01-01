import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/widgets/liquid_motion.dart';

/// Theme-aware, screen-reader friendly 2D auditorium seating map synced 1:1 with the 3D hall.
/// Focus-mode selection: when 1+ seats are selected, only selected seats glow vividly while
/// remaining seats sit quietly muted so your pick stands out unmistakably.
class AccessibleSeatMapView extends StatelessWidget {
  const AccessibleSeatMapView({
    super.key,
    required this.seats,
    required this.selectedSeatIds,
    required this.onToggleSeat,
  });

  final List<ShowSeat> seats;
  final Set<String> selectedSeatIds;
  final void Function(ShowSeat seat) onToggleSeat;

  static const Set<String> _bestSeats = {'D4', 'D5', 'D6', 'D7', 'E4', 'E5', 'E6', 'E7'};

  @override
  Widget build(BuildContext context) {
    final hasAnySelection = selectedSeatIds.isNotEmpty;
    final grouped = <String, List<ShowSeat>>{};
    for (final s in seats) {
      grouped.putIfAbsent(s.rowLabel, () => []).add(s);
    }
    final rows = grouped.keys.toList()..sort();

    return Container(
      color: context.bg,
      child: Column(
        children: [
          // Curved CinemaScope Screen Header
          Container(
            margin: const EdgeInsets.fromLTRB(32, 18, 32, 6),
            height: 6,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF38BDF8).withValues(alpha: 0.1),
                  const Color(0xFF38BDF8),
                  const Color(0xFF38BDF8).withValues(alpha: 0.1),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.35),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
          Text(
            'EYES THIS WAY  •  CINEMASCOPE 4K LASER',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1.8,
              fontWeight: FontWeight.w700,
              color: context.mutedText,
            ),
          ),
          const SizedBox(height: 12),

          if (rows.isEmpty)
            Expanded(
              child: Center(
                child: Text(
                  'Loading auditorium seats...',
                  style: TextStyle(color: context.mutedText, fontSize: 13.5),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                itemCount: rows.length,
                itemBuilder: (context, idx) {
                  final rowLabel = rows[idx];
                  final rowSeats = grouped[rowLabel]!
                    ..sort((a, b) => a.seatNumber.compareTo(b.seatNumber));
                  final headerSeat = rowSeats.firstWhere(
                    (s) => s.category != SeatCategory.accessible,
                    orElse: () => rowSeats.first,
                  );
                  final catLabel = _categoryTitle(headerSeat.category, headerSeat.pricePaise);

                  return Column(
                    children: [
                      if (idx == 0 ||
                          catLabel !=
                              _categoryTitle(
                                grouped[rows[idx - 1]]!
                                    .firstWhere(
                                      (s) => s.category != SeatCategory.accessible,
                                      orElse: () => grouped[rows[idx - 1]]!.first,
                                    )
                                    .category,
                                grouped[rows[idx - 1]]!.first.pricePaise,
                              ))
                        Padding(
                          padding: const EdgeInsets.fromLTRB(0, 12, 0, 6),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(width: 24, height: 1, color: context.borderCol),
                              const SizedBox(width: 8),
                              Text(
                                catLabel,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: context.mutedText,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(width: 24, height: 1, color: context.borderCol),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 18,
                              child: Text(
                                rowLabel,
                                style: TextStyle(
                                  color: context.mutedText,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: rowSeats.map((seat) {
                                  final selected = selectedSeatIds.contains(seat.seatId);
                                  final isBest = _bestSeats.contains(seat.seatCode) &&
                                      seat.status == SeatStatus.available &&
                                      !hasAnySelection;
                                  final enabled = seat.status == SeatStatus.available || selected;

                                  Color bgColor;
                                  Color borderColor;
                                  Color textColor;

                                  if (selected) {
                                    bgColor = const Color(0xFF2563EB);
                                    borderColor = const Color(0xFF38BDF8);
                                    textColor = Colors.white;
                                  } else if (hasAnySelection) {
                                    // Quiet remaining seats while a selection is active
                                    bgColor = context.isDark
                                        ? const Color(0xFF18181E)
                                        : const Color(0xFFF1F1F5);
                                    borderColor = context.borderCol;
                                    textColor = context.mutedText.withValues(alpha: 0.55);
                                  } else if (isBest) {
                                    bgColor = const Color(0xFF38BDF8).withValues(alpha: 0.2);
                                    borderColor = const Color(0xFF38BDF8);
                                    textColor = context.isDark
                                        ? const Color(0xFFBAE6FD)
                                        : const Color(0xFF0369A1);
                                  } else if (seat.status == SeatStatus.booked) {
                                    bgColor = const Color(0xFFDC2626).withValues(alpha: 0.16);
                                    borderColor = const Color(0xFFDC2626).withValues(alpha: 0.55);
                                    textColor = const Color(0xFFDC2626);
                                  } else if (seat.status == SeatStatus.held) {
                                    bgColor = AppColors.seatHeld.withValues(alpha: 0.16);
                                    borderColor = AppColors.seatHeld.withValues(alpha: 0.6);
                                    textColor = AppColors.seatHeld;
                                  } else {
                                    bgColor = context.cardBg;
                                    borderColor = context.borderCol;
                                    textColor = context.ink;
                                  }

                                  return Padding(
                                    padding: EdgeInsets.only(
                                      left: seat.seatNumber == 3 || seat.seatNumber == 9 ? 6 : 2,
                                      right: 2,
                                    ),
                                    child: Semantics(
                                      button: enabled,
                                      selected: selected,
                                      label:
                                          'Seat ${seat.seatCode}, ${seat.category.name}, ${CurrencyFormatter.formatPaise(seat.pricePaise)}, ${selected ? 'selected' : seat.status.name}',
                                      child: LiquidTap(
                                        onTap: enabled ? () => onToggleSeat(seat) : null,
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 160),
                                          width: 28,
                                          height: 28,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: bgColor,
                                            borderRadius: BorderRadius.circular(7),
                                            border: Border.all(
                                              color: borderColor,
                                              width: selected ? 1.8 : 1.0,
                                            ),
                                            boxShadow: selected
                                                ? [
                                                    BoxShadow(
                                                      color: const Color(0xFF38BDF8)
                                                          .withValues(alpha: 0.55),
                                                      blurRadius: 9,
                                                    ),
                                                  ]
                                                : null,
                                          ),
                                          child: Text(
                                            '${seat.seatNumber}',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                              color: textColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  String _categoryTitle(SeatCategory cat, int pricePaise) {
    final name = switch (cat) {
      SeatCategory.recliner => 'CLUB RECLINER',
      SeatCategory.vip => 'VIP SOFA',
      SeatCategory.premium => 'PREMIUM LOUNGE',
      SeatCategory.accessible => 'ACCESSIBLE',
      SeatCategory.regular => 'EXECUTIVE CLASSIC',
    };
    return '$name • ${CurrencyFormatter.formatPaise(pricePaise)}';
  }
}
