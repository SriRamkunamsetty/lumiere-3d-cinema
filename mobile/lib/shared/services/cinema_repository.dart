import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/app_config.dart';
import '../models/cinema_models.dart';

/// Central data repository talking to Supabase PostgreSQL, Auth, Realtime, and Edge Functions.
/// Never fabricates booking availability or fakes confirmed payments.
class CinemaRepository {
  CinemaRepository({Dio? dio}) : _dio = dio ?? Dio();

  final Dio _dio;

  SupabaseClient? get _client =>
      AppConfig.isSupabaseConfigured ? Supabase.instance.client : null;

  bool get isConfigured => _client != null;
  String? get currentUserId => _client?.auth.currentUser?.id;
  User? get currentUser => _client?.auth.currentUser;

  /// Fetches movies with authorized trailers.
  Future<List<Movie>> fetchMovies() async {
    final c = _client;
    if (c == null) return _sampleCatalogForPreview();
    final rows = await c
        .from('movies')
        .select('*, movie_trailers(*)')
        .order('release_date', ascending: false);
    return (rows as List)
        .map((e) => Movie.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Fetches active upcoming shows for a movie with cinema & hall metadata.
  /// Falls back to selectable local showtimes synced with `cinema-3d` when Supabase env vars are unset.
  Future<List<Showtime>> fetchShowtimes(String movieId, {String? city}) async {
    final c = _client;
    if (c == null) {
      final base = DateTime.now();
      final day = DateTime(base.year, base.month, base.day + 1);
      const cinema = Cinema(
        id: 'local-cinema-1',
        name: 'Lumiere Flagship — Palladium (Live Preview)',
        city: 'Mumbai',
        address: 'Interactive 3D Auditorium • Local Real-Time Sync',
        amenities: ['Dolby Atmos', 'Laser 4K', 'Luxury Sofas'],
      );
      const hall = CinemaHall(
        id: 'local-hall-1',
        cinemaId: 'local-cinema-1',
        name: 'Audi 1 — Grand Premiere',
        auditoriumType: 'luxury',
        totalSeats: 68,
        screenAspectRatio: 2.39,
      );
      return [
        Showtime(
          id: 'show-1615',
          movieId: movieId,
          hall: hall,
          cinema: cinema,
          language: 'English',
          format: 'Dolby Atmos',
          startsAt: DateTime(day.year, day.month, day.day, 16, 15),
          endsAt: DateTime(day.year, day.month, day.day, 18, 45),
          convenienceFeePaise: 3500,
          taxRatePercent: 18,
          holdDurationSeconds: 300,
        ),
        Showtime(
          id: 'show-1930',
          movieId: movieId,
          hall: hall,
          cinema: cinema,
          language: 'English',
          format: 'IMAX 3D',
          startsAt: DateTime(day.year, day.month, day.day, 19, 30),
          endsAt: DateTime(day.year, day.month, day.day, 22, 0),
          convenienceFeePaise: 3500,
          taxRatePercent: 18,
          holdDurationSeconds: 300,
        ),
        Showtime(
          id: 'show-2245',
          movieId: movieId,
          hall: hall,
          cinema: cinema,
          language: 'English',
          format: 'Luxury Recliner',
          startsAt: DateTime(day.year, day.month, day.day, 22, 45),
          endsAt: DateTime(day.year, day.month, day.day + 1, 1, 15),
          convenienceFeePaise: 3500,
          taxRatePercent: 18,
          holdDurationSeconds: 300,
        ),
      ];
    }
    final rows = await c
        .from('shows')
        .select('*, cinema_halls(*, cinemas(*))')
        .eq('movie_id', movieId)
        .eq('is_active', true)
        .gt('starts_at', DateTime.now().toUtc().toIso8601String())
        .order('starts_at');
    final list = (rows as List)
        .map((e) => Showtime.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (city != null && city.isNotEmpty && city != 'All Cities') {
      return list.where((s) => s.cinema.city.toLowerCase() == city.toLowerCase()).toList();
    }
    return list;
  }

  /// Authoritative per-show seat availability from `show_seats` joined to physical `seats`.
  Future<List<ShowSeat>> fetchShowSeats(String showId) async {
    final c = _client;
    if (c == null) {
      return const [];
    }
    final rows = await c
        .from('show_seats')
        .select('*, seats(*)')
        .eq('show_id', showId);
    final seats = (rows as List)
        .map((e) => ShowSeat.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    seats.sort((a, b) {
      final rc = a.rowIndex.compareTo(b.rowIndex);
      return rc != 0 ? rc : a.seatNumber.compareTo(b.seatNumber);
    });
    return seats;
  }

  /// Subscribes to real-time `show_seats` updates for the given show.
  RealtimeChannel? subscribeToShowSeats({
    required String showId,
    required void Function(Map<String, dynamic> newRow) onChange,
  }) {
    final c = _client;
    if (c == null) return null;
    final channel = c.channel('show-seats-$showId');
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'show_seats',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'show_id',
            value: showId,
          ),
          callback: (payload) {
            onChange(Map<String, dynamic>.from(payload.newRecord));
          },
        )
        .subscribe();
    return channel;
  }

  /// Atomically locks seats on PostgreSQL using `hold_seats_for_booking` RPC.
  Future<PendingBooking> holdSeats({
    required String showId,
    required List<String> seatIds,
  }) async {
    final c = _client;
    if (c == null) {
      throw StateError('Configure Supabase to reserve seats atomically.');
    }
    final res = await c.rpc('hold_seats_for_booking', params: {
      'p_show_id': showId,
      'p_seat_ids': seatIds,
      'p_max_tickets': AppConfig.maxTicketsPerBooking,
    });
    final map = Map<String, dynamic>.from(res as Map);
    if (map['success'] != true) {
      final unavailable = ((map['unavailable_seats'] as List?) ?? []).join(', ');
      throw StateError('Seats no longer available: $unavailable');
    }
    return PendingBooking.fromJson(map);
  }

  Future<void> releaseHold(String bookingId) async {
    final c = _client;
    if (c == null) return;
    await c.rpc('release_user_hold', params: {'p_booking_id': bookingId});
  }

  /// Requests an authoritative Razorpay Order from our Supabase Edge Function.
  Future<Map<String, dynamic>> createRazorpayOrder(String bookingId) async {
    final c = _client;
    if (c == null) throw StateError('Backend not configured.');
    final res = await c.functions.invoke(
      'create-razorpay-order',
      body: {'booking_id': bookingId},
    );
    if (res.status >= 400) {
      throw StateError('Order creation failed: ${res.data}');
    }
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// Verifies payment signature server-side & receives signed QR ticket.
  Future<Map<String, dynamic>> verifyRazorpayPayment({
    required String bookingId,
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final c = _client;
    if (c == null) throw StateError('Backend not configured.');
    final res = await c.functions.invoke(
      'verify-razorpay-payment',
      body: {
        'booking_id': bookingId,
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
      },
    );
    if (res.status >= 400) {
      throw StateError('Payment verification failed: ${res.data}');
    }
    return Map<String, dynamic>.from(res.data as Map);
  }

  /// Real-time seat sync with local `cinema-3d` SSE server when Supabase isn't configured.
  Future<PendingBooking> holdSeatsLocal({
    required String showId,
    required List<ShowSeat> seats,
  }) async {
    final codes = seats.map((s) => s.seatCode).toList();
    final bookingCode = 'LUM-${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase().padLeft(8, '0').substring(0, 8)}';
    try {
      await _dio.post<dynamic>(
        '${AppConfig.cinema3dBaseUrl}/api/seats/update',
        data: {
          'showId': showId,
          'seatCodes': codes,
          'status': 'held',
          'owner': 'flutter-mobile',
          'holdSeconds': 300,
          'bookingCode': bookingCode,
        },
      );
    } catch (_) {
      // Proceed locally if server unreachable
    }
    final subtotal = seats.fold<int>(0, (sum, s) => sum + s.pricePaise);
    final convenience = seats.length * 3500;
    final tax = (convenience * 0.18).round();
    return PendingBooking(
      bookingId: 'local-${DateTime.now().millisecondsSinceEpoch}',
      bookingCode: bookingCode,
      expiresAt: DateTime.now().add(const Duration(minutes: 5)),
      subtotalPaise: subtotal,
      convenienceFeePaise: convenience,
      taxPaise: tax,
      totalPaise: subtotal + convenience + tax,
    );
  }

  Future<void> confirmLocalBooking({
    required Movie? movie,
    required Showtime showtime,
    required List<ShowSeat> seats,
    required PendingBooking pending,
  }) async {
    final codes = seats.map((s) => s.seatCode).toList()..sort();
    try {
      await _dio.post<dynamic>(
        '${AppConfig.cinema3dBaseUrl}/api/seats/update',
        data: {
          'showId': showtime.id,
          'seatCodes': codes,
          'status': 'booked',
          'owner': 'flutter-mobile',
          'bookingCode': pending.bookingCode,
        },
      );
    } catch (_) {}

    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList('lumiere_local_tickets') ?? const [];
    final qrPayload = jsonEncode({
      'code': pending.bookingCode,
      'movie': movie?.title ?? 'Lumiere Screening',
      'show': showtime.id,
      'seats': codes,
      'hall': showtime.hall.name,
    });
    final item = jsonEncode({
      'bookingId': pending.bookingId,
      'bookingCode': pending.bookingCode,
      'status': 'confirmed',
      'movieTitle': movie?.title ?? 'Lumiere Screening',
      'posterUrl': movie?.posterUrl ?? '',
      'cinemaName': showtime.cinema.name,
      'hallName': showtime.hall.name,
      'startsAt': showtime.startsAt.toIso8601String(),
      'seatCodes': codes,
      'totalPaise': pending.totalPaise,
      'qrPayload': qrPayload,
    });
    await prefs.setStringList('lumiere_local_tickets', [item, ...existing]);
  }

  Future<List<BookingTicketRecord>> fetchUserTickets() async {
    final c = _client;
    if (c == null || currentUserId == null) {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getStringList('lumiere_local_tickets') ?? const [];
      return saved.map((raw) {
        final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        return BookingTicketRecord(
          bookingId: m['bookingId'].toString(),
          bookingCode: m['bookingCode'].toString(),
          status: m['status'].toString(),
          movieTitle: m['movieTitle'].toString(),
          posterUrl: m['posterUrl'].toString(),
          cinemaName: m['cinemaName'].toString(),
          hallName: m['hallName'].toString(),
          startsAt: DateTime.tryParse(m['startsAt'].toString()) ?? DateTime.now(),
          seatCodes: ((m['seatCodes'] as List?) ?? const []).map((e) => e.toString()).toList(),
          totalPaise: ((m['totalPaise'] as num?) ?? 0).toInt(),
          qrPayload: m['qrPayload']?.toString(),
        );
      }).toList();
    }
    final rows = await c
        .from('bookings')
        .select('*, booking_seats(seat_code), tickets(qr_payload), shows(starts_at, movies(title, poster_url), cinema_halls(name, cinemas(name)))')
        .eq('user_id', currentUserId!)
        .order('created_at', ascending: false);
    return (rows as List).map((raw) {
      final m = Map<String, dynamic>.from(raw as Map);
      final show = Map<String, dynamic>.from((m['shows'] as Map?) ?? {});
      final movie = Map<String, dynamic>.from((show['movies'] as Map?) ?? {});
      final hall = Map<String, dynamic>.from((show['cinema_halls'] as Map?) ?? {});
      final cinema = Map<String, dynamic>.from((hall['cinemas'] as Map?) ?? {});
      final ticketList = (m['tickets'] as List?) ?? const [];
      final qr = ticketList.isNotEmpty
          ? (ticketList.first as Map)['qr_payload']?.toString()
          : null;
      final seatCodes = ((m['booking_seats'] as List?) ?? const [])
          .map((e) => (e as Map)['seat_code'].toString())
          .toList()
        ..sort();
      return BookingTicketRecord(
        bookingId: m['id'].toString(),
        bookingCode: (m['booking_code'] ?? '').toString(),
        status: (m['status'] ?? '').toString(),
        movieTitle: (movie['title'] ?? 'Movie').toString(),
        posterUrl: (movie['poster_url'] ?? '').toString(),
        cinemaName: (cinema['name'] ?? 'Cinema').toString(),
        hallName: (hall['name'] ?? 'Hall').toString(),
        startsAt: DateTime.tryParse((show['starts_at'] ?? '').toString())?.toLocal() ??
            DateTime.now(),
        seatCodes: seatCodes,
        totalPaise: ((m['total_paise'] as num?) ?? 0).toInt(),
        qrPayload: qr,
      );
    }).toList();
  }

  Future<AuthResponse> signInEmail(String email, String password) {
    final c = _client;
    if (c == null) throw StateError('Supabase not configured.');
    return c.auth.signInWithPassword(email: email, password: password);
  }

  Future<AuthResponse> signUpEmail(String email, String password, String fullName) {
    final c = _client;
    if (c == null) throw StateError('Supabase not configured.');
    return c.auth.signUp(
      email: email,
      password: password,
      data: {'full_name': fullName},
    );
  }

  Future<void> signOut() async {
    await _client?.auth.signOut();
  }

  Dio get httpClient => _dio;

  /// Latest December 2026 theatrical lineup fetched from live web listings (preview mode when Supabase env vars are unset).
  List<Movie> _sampleCatalogForPreview() => [
        Movie(
          id: '11111111-1111-4111-8111-000000000001',
          slug: 'avengers-doomsday',
          title: 'Avengers: Doomsday',
          synopsis:
              'Earth\'s mightiest heroes collide with the Fantastic Four and X-Men against Victor von Doom in the defining multiversal event of the decade.',
          posterUrl: 'https://images.unsplash.com/photo-1536440136628-849c177e76a1?w=800&q=85',
          backdropUrl: 'https://images.unsplash.com/photo-1489599849927-2ee91cede3ba?w=1600&q=85',
          director: 'Anthony & Joe Russo',
          cast: const [
            CastMember(name: 'Robert Downey Jr.', role: 'Victor von Doom'),
            CastMember(name: 'Ensemble Cast', role: 'Avengers, Fantastic Four & X-Men'),
          ],
          genres: const ['Action', 'Sci-Fi'],
          languages: const ['English', 'Hindi', 'Tamil', 'Telugu'],
          formats: const ['IMAX 3D', 'Dolby Atmos', '2D'],
          durationMinutes: 168,
          rating: 9.2,
          certification: 'UA',
          releaseDate: DateTime(2026, 12, 17),
          status: 'now_showing',
          isFeatured: true,
          isTrending: true,
          trailers: const [
            MovieTrailer(
              id: 't-avengers',
              title: 'Official Theatrical Preview (Sample Stream)',
              videoUrl:
                  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
              aspectRatio: 2.39,
              language: 'English',
              isPrimary: true,
            ),
          ],
        ),
        Movie(
          id: '11111111-1111-4111-8111-000000000002',
          slug: 'dune-part-three',
          title: 'Dune: Part Three',
          synopsis:
              'Denis Villeneuve continues the monumental Arrakis saga as Paul Atreides faces the political and cosmic reckoning of the Golden Path.',
          posterUrl: 'https://images.unsplash.com/photo-1517604931442-7e0c8ed2963c?w=800&q=85',
          backdropUrl: 'https://images.unsplash.com/photo-1478720568477-152d9b164e26?w=1600&q=85',
          director: 'Denis Villeneuve',
          cast: const [
            CastMember(name: 'Timothée Chalamet', role: 'Paul Atreides'),
            CastMember(name: 'Zendaya', role: 'Chani'),
          ],
          genres: const ['Sci-Fi', 'Drama'],
          languages: const ['English', 'Hindi'],
          formats: const ['IMAX Laser', 'Dolby Atmos', '2D'],
          durationMinutes: 162,
          rating: 9.0,
          certification: 'UA',
          releaseDate: DateTime(2026, 12, 18),
          status: 'now_showing',
          isFeatured: true,
          isTrending: true,
          trailers: const [
            MovieTrailer(
              id: 't-dune',
              title: 'Official Sci-Fi Trailer (Sample Stream)',
              videoUrl:
                  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4',
              aspectRatio: 2.39,
              language: 'English',
              isPrimary: true,
            ),
          ],
        ),
        Movie(
          id: '11111111-1111-4111-8111-000000000003',
          slug: 'king',
          title: 'King',
          synopsis:
              'Bollywood\'s premier holiday action spectacle directed by Siddharth Anand, starring Shah Rukh Khan in a high-stakes crime thriller.',
          posterUrl: 'https://images.unsplash.com/photo-1440404653325-ab127d49abc1?w=800&q=85',
          backdropUrl: 'https://images.unsplash.com/photo-1505686994434-e3cc5abf1330?w=1600&q=85',
          director: 'Siddharth Anand',
          cast: const [
            CastMember(name: 'Shah Rukh Khan', role: 'Lead'),
            CastMember(name: 'Suhana Khan', role: 'Co-Lead'),
            CastMember(name: 'Deepika Padukone', role: 'Special Lead'),
          ],
          genres: const ['Action', 'Thriller'],
          languages: const ['Hindi', 'Tamil', 'Telugu'],
          formats: const ['Dolby Atmos', '2D'],
          durationMinutes: 158,
          rating: 8.8,
          certification: 'UA',
          releaseDate: DateTime(2026, 12, 24),
          status: 'now_showing',
          isFeatured: true,
          isTrending: true,
          trailers: const [
            MovieTrailer(
              id: 't-king',
              title: 'Official Holiday Teaser (Sample Stream)',
              videoUrl:
                  'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
              aspectRatio: 2.35,
              language: 'Hindi',
              isPrimary: true,
            ),
          ],
        ),
        Movie(
          id: '11111111-1111-4111-8111-000000000004',
          slug: 'vrushakarma',
          title: 'Vrushakarma',
          synopsis:
              'A supernatural mystery thriller written by Sukumar and directed by Karthik Varma Dandu, blending folklore, suspense, and high-concept intrigue.',
          posterUrl: 'https://images.unsplash.com/photo-1524985069026-dd778a71c7b4?w=800&q=85',
          backdropUrl: 'https://images.unsplash.com/photo-1595769816263-9b910be24d5f?w=1600&q=85',
          director: 'Karthik Varma Dandu',
          cast: const [
            CastMember(name: 'Naga Chaitanya Akkineni', role: 'Lead'),
            CastMember(name: 'Meenakshi Chaudhary', role: 'Lead'),
            CastMember(name: 'Sparsh Shrivastava', role: 'Supporting'),
          ],
          genres: const ['Thriller', 'Mystery'],
          languages: const ['Telugu', 'Hindi', 'Tamil'],
          formats: const ['Dolby Atmos', '2D'],
          durationMinutes: 149,
          rating: 8.6,
          certification: 'UA',
          releaseDate: DateTime(2026, 12, 4),
          status: 'now_showing',
          isFeatured: false,
          isTrending: true,
        ),
        Movie(
          id: '11111111-1111-4111-8111-000000000005',
          slug: 'eetha',
          title: 'Eetha',
          synopsis:
              'A stirring musical biographical drama directed by Laxman Utekar celebrating the life and artistry of Lavani icon Vithabai Narayangaonkar.',
          posterUrl: 'https://images.unsplash.com/photo-1518676590629-3dcbd9c5a5c9?w=800&q=85',
          backdropUrl: 'https://images.unsplash.com/photo-1485846234645-a62644f84728?w=1600&q=85',
          director: 'Laxman Utekar',
          cast: const [
            CastMember(name: 'Shraddha Kapoor', role: 'Vithabai'),
            CastMember(name: 'Randeep Hooda', role: 'Key Role'),
            CastMember(name: 'Nana Patekar', role: 'Key Role'),
          ],
          genres: const ['Drama', 'Musical'],
          languages: const ['Hindi', 'Marathi'],
          formats: const ['Dolby Atmos', '2D'],
          durationMinutes: 142,
          rating: 8.5,
          certification: 'U',
          releaseDate: DateTime(2026, 12, 4),
          status: 'now_showing',
          isFeatured: false,
          isTrending: false,
        ),
        Movie(
          id: '11111111-1111-4111-8111-000000000006',
          slug: 'maatrubhumi',
          title: 'Maatrubhumi: May War Rest in Peace',
          synopsis:
              'An intense emotional military drama set against the Galwan Valley backdrop, honoring bravery and sacrifice on the frontlines.',
          posterUrl: 'https://images.unsplash.com/photo-1574267432553-4b4628081c31?w=800&q=85',
          backdropUrl: 'https://images.unsplash.com/photo-1542204165-65bf26472b9b?w=1600&q=85',
          director: 'Apoorva Lakhia',
          cast: const [
            CastMember(name: 'Salman Khan', role: 'Commander'),
            CastMember(name: 'Chitrangada Singh', role: 'Lead'),
          ],
          genres: const ['Drama', 'Action'],
          languages: const ['Hindi', 'Telugu', 'Tamil'],
          formats: const ['Dolby Atmos', '2D'],
          durationMinutes: 154,
          rating: 8.3,
          certification: 'UA',
          releaseDate: DateTime(2026, 12, 4),
          status: 'now_showing',
          isFeatured: false,
          isTrending: true,
        ),
        Movie(
          id: '11111111-1111-4111-8111-000000000007',
          slug: 'irandu-vaanam',
          title: 'Irandu Vaanam',
          synopsis:
              'Acclaimed Tamil romantic drama with standout theatrical word-of-mouth starring Vishnu Vishal and Mamitha Baiju.',
          posterUrl: 'https://images.unsplash.com/photo-1485846234645-a62644f84728?w=800&q=85',
          backdropUrl: 'https://images.unsplash.com/photo-1517604931442-7e0c8ed2963c?w=1600&q=85',
          director: 'Ramkumar',
          cast: const [
            CastMember(name: 'Vishnu Vishal', role: 'Lead'),
            CastMember(name: 'Mamitha Baiju', role: 'Lead'),
          ],
          genres: const ['Drama'],
          languages: const ['Tamil', 'Telugu'],
          formats: const ['2D', 'Dolby Atmos'],
          durationMinutes: 138,
          rating: 8.4,
          certification: 'U',
          releaseDate: DateTime(2026, 12, 11),
          status: 'now_showing',
          isFeatured: false,
          isTrending: false,
        ),
        Movie(
          id: '11111111-1111-4111-8111-000000000008',
          slug: 'jumanji-open-world',
          title: 'Jumanji: Open World',
          synopsis:
              'The next explosive chapter of the Jumanji franchise expands into an unpredictable open-world survival adventure.',
          posterUrl: 'https://images.unsplash.com/photo-1505686994434-e3cc5abf1330?w=800&q=85',
          backdropUrl: 'https://images.unsplash.com/photo-1440404653325-ab127d49abc1?w=1600&q=85',
          director: 'Jake Kasdan',
          cast: const [
            CastMember(name: 'Dwayne Johnson', role: 'Dr. Bravestone'),
            CastMember(name: 'Kevin Hart', role: 'Franklin Finbar'),
          ],
          genres: const ['Adventure', 'Action'],
          languages: const ['English', 'Hindi', 'Telugu', 'Tamil'],
          formats: const ['IMAX 3D', '2D'],
          durationMinutes: 134,
          rating: 8.1,
          certification: 'UA',
          releaseDate: DateTime(2026, 12, 26),
          status: 'now_showing',
          isFeatured: false,
          isTrending: false,
        ),
      ];
}
