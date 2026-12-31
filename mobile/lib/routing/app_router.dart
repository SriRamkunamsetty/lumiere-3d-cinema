import 'package:go_router/go_router.dart';

import '../features/authentication/presentation/auth_screen.dart';
import '../features/booking/presentation/booking_summary_screen.dart';
import '../features/cinema_3d/presentation/cinema_3d_screen.dart';
import '../features/movies/presentation/movie_details_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/showtimes/presentation/showtime_selection_screen.dart';
import '../features/tickets/presentation/ticket_screen.dart';
import '../shared/models/cinema_models.dart';
import '../shared/widgets/main_shell.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => const SplashScreen(),
    ),
    GoRoute(
      path: '/onboarding',
      builder: (_, __) => const OnboardingScreen(),
    ),
    GoRoute(
      path: '/auth',
      builder: (_, __) => const AuthScreen(),
    ),
    GoRoute(
      path: '/home',
      builder: (_, __) => const MainShell(),
    ),
    GoRoute(
      path: '/movie/:id',
      builder: (_, state) {
        final movie = state.extra as Movie;
        return MovieDetailsScreen(movie: movie);
      },
    ),
    GoRoute(
      path: '/showtimes/:id',
      builder: (_, state) {
        final movie = state.extra as Movie;
        return ShowtimeSelectionScreen(movie: movie);
      },
    ),
    GoRoute(
      path: '/cinema-3d',
      builder: (_, state) {
        final extra = (state.extra as Map?) ?? const {};
        return Cinema3DScreen(
          movie: extra['movie'] as Movie?,
          showtime: extra['showtime'] as Showtime?,
        );
      },
    ),
    GoRoute(
      path: '/booking-summary',
      builder: (_, state) {
        final extra = state.extra as Map<String, dynamic>;
        return BookingSummaryScreen(
          movie: extra['movie'] as Movie?,
          showtime: extra['showtime'] as Showtime,
          seats: extra['seats'] as List<ShowSeat>,
          pendingBooking: extra['pendingBooking'] as PendingBooking,
        );
      },
    ),
    GoRoute(
      path: '/tickets',
      builder: (_, __) => const TicketsScreen(),
    ),
  ],
);
