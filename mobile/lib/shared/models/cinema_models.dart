enum SeatStatus { available, held, booked, unavailable }

enum SeatCategory { regular, premium, vip, recliner, accessible }

class CastMember {
  const CastMember({required this.name, required this.role});

  final String name;
  final String role;

  factory CastMember.fromJson(Map<String, dynamic> json) => CastMember(
        name: (json['name'] ?? '').toString(),
        role: (json['role'] ?? '').toString(),
      );
}

class MovieTrailer {
  const MovieTrailer({
    required this.id,
    required this.title,
    required this.videoUrl,
    required this.aspectRatio,
    required this.language,
    required this.isPrimary,
  });

  final String id;
  final String title;
  final String videoUrl;
  final double aspectRatio;
  final String language;
  final bool isPrimary;

  factory MovieTrailer.fromJson(Map<String, dynamic> json) => MovieTrailer(
        id: json['id'].toString(),
        title: (json['title'] ?? 'Official Trailer').toString(),
        videoUrl: (json['video_url'] ?? '').toString(),
        aspectRatio: ((json['aspect_ratio'] as num?) ?? 2.39).toDouble(),
        language: (json['language'] ?? 'English').toString(),
        isPrimary: json['is_primary'] == true,
      );
}

class Movie {
  const Movie({
    required this.id,
    required this.slug,
    required this.title,
    required this.synopsis,
    required this.posterUrl,
    required this.backdropUrl,
    required this.director,
    required this.cast,
    required this.genres,
    required this.languages,
    required this.formats,
    required this.durationMinutes,
    required this.rating,
    required this.certification,
    required this.releaseDate,
    required this.status,
    required this.isFeatured,
    required this.isTrending,
    this.trailers = const [],
  });

  final String id;
  final String slug;
  final String title;
  final String synopsis;
  final String posterUrl;
  final String backdropUrl;
  final String director;
  final List<CastMember> cast;
  final List<String> genres;
  final List<String> languages;
  final List<String> formats;
  final int durationMinutes;
  final double rating;
  final String certification;
  final DateTime releaseDate;
  final String status;
  final bool isFeatured;
  final bool isTrending;
  final List<MovieTrailer> trailers;

  MovieTrailer? get primaryTrailer =>
      trailers.isEmpty ? null : trailers.firstWhere((t) => t.isPrimary, orElse: () => trailers.first);

  String get formattedDuration {
    final h = durationMinutes ~/ 60;
    final m = durationMinutes % 60;
    return '${h}h ${m}m';
  }

  factory Movie.fromJson(Map<String, dynamic> json) => Movie(
        id: json['id'].toString(),
        slug: (json['slug'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        synopsis: (json['synopsis'] ?? '').toString(),
        posterUrl: (json['poster_url'] ?? '').toString(),
        backdropUrl: (json['backdrop_url'] ?? json['poster_url'] ?? '').toString(),
        director: (json['director'] ?? 'TBA').toString(),
        cast: ((json['cast_members'] as List?) ?? const [])
            .map((e) => CastMember.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        genres: ((json['genres'] as List?) ?? const []).map((e) => e.toString()).toList(),
        languages: ((json['languages'] as List?) ?? const []).map((e) => e.toString()).toList(),
        formats: ((json['formats'] as List?) ?? const []).map((e) => e.toString()).toList(),
        durationMinutes: ((json['duration_minutes'] as num?) ?? 120).toInt(),
        rating: ((json['rating'] as num?) ?? 0).toDouble(),
        certification: (json['certification'] ?? 'UA').toString(),
        releaseDate: DateTime.tryParse((json['release_date'] ?? '').toString()) ?? DateTime.now(),
        status: (json['status'] ?? 'now_showing').toString(),
        isFeatured: json['is_featured'] == true,
        isTrending: json['is_trending'] == true,
        trailers: ((json['movie_trailers'] as List?) ?? const [])
            .map((e) => MovieTrailer.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class Cinema {
  const Cinema({
    required this.id,
    required this.name,
    required this.city,
    required this.address,
    required this.amenities,
  });

  final String id;
  final String name;
  final String city;
  final String address;
  final List<String> amenities;

  factory Cinema.fromJson(Map<String, dynamic> json) => Cinema(
        id: json['id'].toString(),
        name: (json['name'] ?? '').toString(),
        city: (json['city'] ?? '').toString(),
        address: (json['address'] ?? '').toString(),
        amenities: ((json['amenities'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}

class CinemaHall {
  const CinemaHall({
    required this.id,
    required this.cinemaId,
    required this.name,
    required this.auditoriumType,
    required this.totalSeats,
    required this.screenAspectRatio,
    this.modelGlbUrl,
  });

  final String id;
  final String cinemaId;
  final String name;
  final String auditoriumType;
  final int totalSeats;
  final double screenAspectRatio;
  final String? modelGlbUrl;

  factory CinemaHall.fromJson(Map<String, dynamic> json) => CinemaHall(
        id: json['id'].toString(),
        cinemaId: (json['cinema_id'] ?? '').toString(),
        name: (json['name'] ?? 'Auditorium').toString(),
        auditoriumType: (json['auditorium_type'] ?? 'premium').toString(),
        totalSeats: ((json['total_seats'] as num?) ?? 68).toInt(),
        screenAspectRatio: ((json['screen_aspect_ratio'] as num?) ?? 2.39).toDouble(),
        modelGlbUrl: json['model_glb_url']?.toString(),
      );
}

class Showtime {
  const Showtime({
    required this.id,
    required this.movieId,
    required this.hall,
    required this.cinema,
    required this.language,
    required this.format,
    required this.startsAt,
    required this.endsAt,
    required this.convenienceFeePaise,
    required this.taxRatePercent,
    required this.holdDurationSeconds,
  });

  final String id;
  final String movieId;
  final CinemaHall hall;
  final Cinema cinema;
  final String language;
  final String format;
  final DateTime startsAt;
  final DateTime endsAt;
  final int convenienceFeePaise;
  final double taxRatePercent;
  final int holdDurationSeconds;

  factory Showtime.fromJson(Map<String, dynamic> json) {
    final hallJson = Map<String, dynamic>.from((json['cinema_halls'] as Map?) ?? {});
    final cinemaJson = Map<String, dynamic>.from((hallJson['cinemas'] as Map?) ?? {});
    return Showtime(
      id: json['id'].toString(),
      movieId: (json['movie_id'] ?? '').toString(),
      hall: CinemaHall.fromJson(hallJson),
      cinema: Cinema.fromJson(cinemaJson),
      language: (json['language'] ?? 'English').toString(),
      format: (json['format'] ?? '2D').toString(),
      startsAt: DateTime.parse(json['starts_at'].toString()).toLocal(),
      endsAt: DateTime.parse(json['ends_at'].toString()).toLocal(),
      convenienceFeePaise: ((json['convenience_fee_paise'] as num?) ?? 3500).toInt(),
      taxRatePercent: ((json['tax_rate_percent'] as num?) ?? 18).toDouble(),
      holdDurationSeconds: ((json['hold_duration_seconds'] as num?) ?? 300).toInt(),
    );
  }
}

class ShowSeat {
  const ShowSeat({
    required this.showSeatId,
    required this.seatId,
    required this.seatCode,
    required this.meshName,
    required this.rowLabel,
    required this.rowIndex,
    required this.seatNumber,
    required this.category,
    required this.pricePaise,
    required this.status,
    required this.isAccessible,
    this.heldBy,
    this.heldUntil,
  });

  final String showSeatId;
  final String seatId;
  final String seatCode;
  final String meshName;
  final String rowLabel;
  final int rowIndex;
  final int seatNumber;
  final SeatCategory category;
  final int pricePaise;
  final SeatStatus status;
  final bool isAccessible;
  final String? heldBy;
  final DateTime? heldUntil;

  bool isHeldByUser(String? userId) =>
      userId != null && status == SeatStatus.held && heldBy == userId;

  Map<String, dynamic> toBridgeJson({String? currentUserId}) => {
        'seatId': seatId,
        'seatCode': seatCode,
        'meshName': meshName,
        'rowLabel': rowLabel,
        'seatNumber': seatNumber,
        'category': category.name,
        'pricePaise': pricePaise,
        'status': status.name,
        'heldByCurrentUser': isHeldByUser(currentUserId),
        'isAccessible': isAccessible,
      };

  ShowSeat copyWith({SeatStatus? status, String? heldBy, DateTime? heldUntil}) => ShowSeat(
        showSeatId: showSeatId,
        seatId: seatId,
        seatCode: seatCode,
        meshName: meshName,
        rowLabel: rowLabel,
        rowIndex: rowIndex,
        seatNumber: seatNumber,
        category: category,
        pricePaise: pricePaise,
        status: status ?? this.status,
        isAccessible: isAccessible,
        heldBy: heldBy ?? this.heldBy,
        heldUntil: heldUntil ?? this.heldUntil,
      );

  static SeatStatus _parseStatus(String? s) => switch (s) {
        'held' => SeatStatus.held,
        'booked' => SeatStatus.booked,
        'unavailable' => SeatStatus.unavailable,
        _ => SeatStatus.available,
      };

  static SeatCategory _parseCategory(String? c) => switch (c) {
        'premium' => SeatCategory.premium,
        'vip' => SeatCategory.vip,
        'recliner' => SeatCategory.recliner,
        'accessible' => SeatCategory.accessible,
        _ => SeatCategory.regular,
      };

  factory ShowSeat.fromJson(Map<String, dynamic> json) {
    final seat = Map<String, dynamic>.from((json['seats'] as Map?) ?? {});
    return ShowSeat(
      showSeatId: json['id'].toString(),
      seatId: (json['seat_id'] ?? seat['id'] ?? '').toString(),
      seatCode: (seat['seat_code'] ?? '').toString(),
      meshName: (seat['mesh_name'] ?? 'Seat_${seat['seat_code']}').toString(),
      rowLabel: (seat['row_label'] ?? 'A').toString(),
      rowIndex: ((seat['row_index'] as num?) ?? 0).toInt(),
      seatNumber: ((seat['seat_number'] as num?) ?? 1).toInt(),
      category: _parseCategory(seat['category']?.toString()),
      pricePaise: ((json['price_paise'] as num?) ?? 0).toInt(),
      status: _parseStatus(json['status']?.toString()),
      isAccessible: seat['is_accessible'] == true,
      heldBy: json['held_by']?.toString(),
      heldUntil: json['held_until'] != null ? DateTime.tryParse(json['held_until'].toString()) : null,
    );
  }
}

class PendingBooking {
  const PendingBooking({
    required this.bookingId,
    required this.bookingCode,
    required this.expiresAt,
    required this.subtotalPaise,
    required this.convenienceFeePaise,
    required this.taxPaise,
    required this.totalPaise,
  });

  final String bookingId;
  final String bookingCode;
  final DateTime expiresAt;
  final int subtotalPaise;
  final int convenienceFeePaise;
  final int taxPaise;
  final int totalPaise;

  factory PendingBooking.fromJson(Map<String, dynamic> json) => PendingBooking(
        bookingId: json['booking_id'].toString(),
        bookingCode: json['booking_code'].toString(),
        expiresAt: DateTime.parse(json['expires_at'].toString()).toLocal(),
        subtotalPaise: ((json['subtotal_paise'] as num?) ?? 0).toInt(),
        convenienceFeePaise: ((json['convenience_fee_paise'] as num?) ?? 0).toInt(),
        taxPaise: ((json['tax_paise'] as num?) ?? 0).toInt(),
        totalPaise: ((json['total_paise'] as num?) ?? 0).toInt(),
      );
}

class BookingTicketRecord {
  const BookingTicketRecord({
    required this.bookingId,
    required this.bookingCode,
    required this.status,
    required this.movieTitle,
    required this.posterUrl,
    required this.cinemaName,
    required this.hallName,
    required this.startsAt,
    required this.seatCodes,
    required this.totalPaise,
    this.qrPayload,
  });

  final String bookingId;
  final String bookingCode;
  final String status;
  final String movieTitle;
  final String posterUrl;
  final String cinemaName;
  final String hallName;
  final DateTime startsAt;
  final List<String> seatCodes;
  final int totalPaise;
  final String? qrPayload;
}
