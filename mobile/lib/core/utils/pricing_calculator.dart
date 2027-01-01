import '../../shared/models/cinema_models.dart';

/// Real dynamic pricing calculation shared across the 3D Seat Selection Dock,
/// Shareable Seat Map Card, and Payment checkout screen (zero hardcoded totals).
class CinemaPriceBreakdown {
  const CinemaPriceBreakdown({
    required this.seatCount,
    required this.originalSubtotalPaise,
    required this.discountPercent,
    required this.discountLabel,
    required this.discountPaise,
    required this.discountedSubtotalPaise,
    required this.convenienceFeePaise,
    required this.taxPaise,
    required this.totalPaise,
  });

  final int seatCount;
  final int originalSubtotalPaise;
  final int discountPercent;
  final String? discountLabel;
  final int discountPaise;
  final int discountedSubtotalPaise;
  final int convenienceFeePaise;
  final int taxPaise;
  final int totalPaise;

  bool get hasDiscount => discountPercent > 0 && discountPaise > 0;

  static CinemaPriceBreakdown calculate({
    required List<ShowSeat> seats,
    int perSeatFeePaise = 3500,
    double taxRatePercent = 18,
  }) {
    final count = seats.length;
    if (count == 0) {
      return const CinemaPriceBreakdown(
        seatCount: 0,
        originalSubtotalPaise: 0,
        discountPercent: 0,
        discountLabel: null,
        discountPaise: 0,
        discountedSubtotalPaise: 0,
        convenienceFeePaise: 0,
        taxPaise: 0,
        totalPaise: 0,
      );
    }

    final originalSubtotal = seats.fold<int>(0, (sum, s) => sum + s.pricePaise);

    // Real dynamic promotional rule based on seat count
    final int discountPct;
    final String? label;
    if (count >= 3) {
      discountPct = 25;
      label = 'Group Offer • 3+ seats';
    } else if (count == 2) {
      discountPct = 10;
      label = 'Duo Offer • 2 seats';
    } else {
      discountPct = 0;
      label = null;
    }

    final discountPaise = ((originalSubtotal * discountPct) / 100).round();
    final discountedSubtotal = originalSubtotal - discountPaise;
    final feePaise = count * perSeatFeePaise;
    final taxPaise = ((feePaise * taxRatePercent) / 100).round();
    final totalPaise = discountedSubtotal + feePaise + taxPaise;

    return CinemaPriceBreakdown(
      seatCount: count,
      originalSubtotalPaise: originalSubtotal,
      discountPercent: discountPct,
      discountLabel: label,
      discountPaise: discountPaise,
      discountedSubtotalPaise: discountedSubtotal,
      convenienceFeePaise: feePaise,
      taxPaise: taxPaise,
      totalPaise: totalPaise,
    );
  }
}
