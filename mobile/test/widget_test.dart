import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumiere_cinema/core/theme/app_theme.dart';
import 'package:lumiere_cinema/core/utils/currency_formatter.dart';
import 'package:lumiere_cinema/features/seat_selection/presentation/accessible_seat_map_view.dart';
import 'package:lumiere_cinema/shared/models/cinema_models.dart';

void main() {
  test('CurrencyFormatter formats paise into INR rupees accurately', () {
    expect(CurrencyFormatter.formatPaise(48000), '₹480');
    expect(CurrencyFormatter.formatPaise(115000), '₹1,150');
  });

  test('ShowSeat JSON bridge serialization preserves exact Blender meshName', () {
    const seat = ShowSeat(
      showSeatId: 'ss-1',
      seatId: 's-1',
      seatCode: 'D5',
      meshName: 'Seat_D5',
      rowLabel: 'D',
      rowIndex: 3,
      seatNumber: 5,
      category: SeatCategory.premium,
      pricePaise: 52000,
      status: SeatStatus.available,
      isAccessible: false,
    );

    final json = seat.toBridgeJson();
    expect(json['meshName'], 'Seat_D5');
    expect(json['seatCode'], 'D5');
    expect(json['category'], 'premium');
    expect(json['status'], 'available');
  });

  testWidgets('AccessibleSeatMapView toggles available seats and blocks booked seats', (tester) async {
    ShowSeat? tapped;
    const seats = [
      ShowSeat(
        showSeatId: 'ss-a1',
        seatId: 's-a1',
        seatCode: 'A1',
        meshName: 'Seat_A1',
        rowLabel: 'A',
        rowIndex: 0,
        seatNumber: 1,
        category: SeatCategory.regular,
        pricePaise: 32000,
        status: SeatStatus.available,
        isAccessible: false,
      ),
      ShowSeat(
        showSeatId: 'ss-a2',
        seatId: 's-a2',
        seatCode: 'A2',
        meshName: 'Seat_A2',
        rowLabel: 'A',
        rowIndex: 0,
        seatNumber: 2,
        category: SeatCategory.regular,
        pricePaise: 32000,
        status: SeatStatus.booked,
        isAccessible: false,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: AccessibleSeatMapView(
            seats: seats,
            selectedSeatIds: const {},
            onToggleSeat: (s) => tapped = s,
          ),
        ),
      ),
    );

    await tester.tap(find.text('2')); // Booked seat must not fire toggle
    await tester.pump();
    expect(tapped, isNull);

    await tester.tap(find.text('1')); // Available seat fires toggle
    await tester.pump();
    expect(tapped?.seatCode, 'A1');
  });
}
