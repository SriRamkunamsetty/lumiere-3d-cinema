import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/models/cinema_models.dart';

/// Screen-reader friendly 2D auditorium seating fallback synced with 3D state.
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

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<ShowSeat>>{};
    for (final s in seats) {
      grouped.putIfAbsent(s.rowLabel, () => []).add(s);
    }
    final rows = grouped.keys.toList()..sort();

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
          height: 22,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(
              colors: [
                AppColors.gold.withValues(alpha: 0.05),
                AppColors.gold.withValues(alpha: 0.35),
                AppColors.gold.withValues(alpha: 0.05),
              ],
            ),
          ),
          alignment: Alignment.center,
          child: const Text(
            'CINEMASCOPE SCREEN',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 2.2,
              fontWeight: FontWeight.w600,
              color: AppColors.gold,
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            itemCount: rows.length,
            itemBuilder: (context, idx) {
              final rowLabel = rows[idx];
              final rowSeats = grouped[rowLabel]!
                ..sort((a, b) => a.seatNumber.compareTo(b.seatNumber));
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 24,
                      child: Text(
                        rowLabel,
                        style: const TextStyle(
                          color: AppColors.gold,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: rowSeats.map((seat) {
                          final selected = selectedSeatIds.contains(seat.seatId);
                          final color = _seatColor(seat.status, selected);
                          final enabled = seat.status == SeatStatus.available || selected;
                          return Semantics(
                            button: enabled,
                            selected: selected,
                            label:
                                'Seat ${seat.seatCode}, ${seat.category.name}, ${CurrencyFormatter.formatPaise(seat.pricePaise)}, ${selected ? 'selected' : seat.status.name}',
                            child: InkWell(
                              onTap: enabled ? () => onToggleSeat(seat) : null,
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                width: 32,
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: selected ? 1 : 0.25),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: color,
                                    width: selected ? 1.8 : 1,
                                  ),
                                ),
                                child: Text(
                                  '${seat.seatNumber}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: enabled ? AppColors.textPrimary : AppColors.textTertiary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Color _seatColor(SeatStatus status, bool selected) {
    if (selected) return AppColors.seatSelected;
    return switch (status) {
      SeatStatus.available => AppColors.seatAvailable,
      SeatStatus.held => AppColors.seatHeld,
      SeatStatus.booked => AppColors.seatBooked,
      SeatStatus.unavailable => AppColors.seatUnavailable,
    };
  }
}
