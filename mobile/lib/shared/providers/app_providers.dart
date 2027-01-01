import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/cinema_models.dart';
import '../services/cinema_repository.dart';

final cinemaRepositoryProvider = Provider<CinemaRepository>((ref) {
  return CinemaRepository();
});

class LocalUserProfile {
  const LocalUserProfile({required this.name, required this.email, this.phone});
  final String name;
  final String email;
  final String? phone;

  Map<String, dynamic> toJson() => {'name': name, 'email': email, 'phone': phone};
  factory LocalUserProfile.fromJson(Map<String, dynamic> j) => LocalUserProfile(
        name: (j['name'] ?? 'Guest').toString(),
        email: (j['email'] ?? '').toString(),
        phone: j['phone']?.toString(),
      );
}

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.dark) {
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final v = p.getString('lumiere_theme_mode');
    state = switch (v) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    final p = await SharedPreferences.getInstance();
    await p.setString('lumiere_theme_mode', mode.name);
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

class CityNotifier extends StateNotifier<String> {
  CityNotifier() : super('Hyderabad') {
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final saved = p.getString('lumiere_city');
    if (saved != null && saved.isNotEmpty) state = saved;
  }

  Future<void> setCity(String city) async {
    state = city;
    final p = await SharedPreferences.getInstance();
    await p.setString('lumiere_city', city);
  }
}

final selectedCityProvider = StateNotifierProvider<CityNotifier, String>((ref) {
  return CityNotifier();
});

class OnboardingNotifier extends StateNotifier<bool> {
  OnboardingNotifier() : super(false) {
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    state = p.getBool('lumiere_onboarding_done') ?? false;
  }

  Future<void> markCompleted() async {
    state = true;
    final p = await SharedPreferences.getInstance();
    await p.setBool('lumiere_onboarding_done', true);
  }

  Future<void> reset() async {
    state = false;
    final p = await SharedPreferences.getInstance();
    await p.setBool('lumiere_onboarding_done', false);
  }
}

final onboardingDoneProvider = StateNotifierProvider<OnboardingNotifier, bool>((ref) {
  return OnboardingNotifier();
});

class LocalUserNotifier extends StateNotifier<LocalUserProfile?> {
  LocalUserNotifier() : super(null) {
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('lumiere_local_user');
    if (raw != null && raw.isNotEmpty) {
      state = LocalUserProfile.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    }
  }

  Future<void> save(LocalUserProfile user) async {
    state = user;
    final p = await SharedPreferences.getInstance();
    await p.setString('lumiere_local_user', jsonEncode(user.toJson()));
  }

  Future<void> clear() async {
    state = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('lumiere_local_user');
  }
}

final localUserProvider = StateNotifierProvider<LocalUserNotifier, LocalUserProfile?>((ref) {
  return LocalUserNotifier();
});

final graphicsQualityProvider = StateProvider<String>((ref) => 'medium');
final notificationsEnabledProvider = StateProvider<bool>((ref) => true);
final navTabProvider = StateProvider<int>((ref) => 0);

const kSupportedCities = [
  'Hyderabad',
  'Ongole',
  'Mumbai',
  'Bengaluru',
  'Delhi NCR',
  'Chennai',
  'Visakhapatnam',
  'Kolkata',
];

/// Location-based cinema directory indexed by city (merges cleanly with Supabase cinemas when configured).
final Map<String, List<Cinema>> kCityCinemas = {
  'Ongole': [
    Cinema(
      id: 'ogl-1',
      name: 'Ravi Priya Mall and Multiplex, Ongole',
      city: 'Ongole',
      address: '2.3 km • No cancellation',
      amenities: ['4K Dolby Atmos', 'Recliners', 'Luxury Sofas'],
    ),
    Cinema(
      id: 'ogl-2',
      name: 'Krishna Theatre A/C 4K Dolby Atmos, Ongole',
      city: 'Ongole',
      address: '0.2 km • No cancellation',
      amenities: ['4K Dolby Atmos', 'A/C', 'Parking'],
    ),
    Cinema(
      id: 'ogl-3',
      name: 'Sai Balaji A/C Dolby Surround, Santhanutalapadu',
      city: 'Ongole',
      address: '12.8 km • No cancellation',
      amenities: ['Dolby Surround', 'Laser 2D', 'Parking'],
    ),
  ],
  'Hyderabad': [
    Cinema(
      id: 'hyd-1',
      name: 'Lumiere Royale — Banjara Hills',
      city: 'Hyderabad',
      address: 'Road No. 12, Banjara Hills • 1.8 km away',
      amenities: ['IMAX Laser', 'Dolby Atmos', 'Luxury Sofas', 'Valet Parking'],
    ),
    Cinema(
      id: 'hyd-2',
      name: 'AMB Cinemas — Gachibowli',
      city: 'Hyderabad',
      address: 'Sarath City Capital Mall • 4.2 km away',
      amenities: ['Laser 4K', 'Dolby Atmos', 'M-Lounges', 'Gourmet Food'],
    ),
    Cinema(
      id: 'hyd-3',
      name: 'Prasads Multiplex — Necklace Road',
      city: 'Hyderabad',
      address: 'NTR Marg, Hussain Sagar • 5.6 km away',
      amenities: ['PCX Large Screen', 'Dolby Atmos', 'Wheelchair Access'],
    ),
  ],
  'Mumbai': [
    Cinema(
      id: 'mum-1',
      name: 'Lumiere Flagship — Palladium',
      city: 'Mumbai',
      address: 'High Street Palladium, Lower Parel • 2.1 km away',
      amenities: ['IMAX 3D', 'Dolby Atmos', 'Luxury Sofas', 'Valet Parking'],
    ),
    Cinema(
      id: 'mum-2',
      name: 'PVR Maison — Jio World Drive',
      city: 'Mumbai',
      address: 'Bandra Kurla Complex • 4.9 km away',
      amenities: ['Director\'s Cut', 'Laser 4K', 'Chef Lounge'],
    ),
  ],
  'Bengaluru': [
    Cinema(
      id: 'blr-1',
      name: 'Lumiere Royale — UB City',
      city: 'Bengaluru',
      address: 'Vittal Mallya Road • 2.4 km away',
      amenities: ['IMAX Laser', 'Dolby Atmos', 'Private Suites'],
    ),
    Cinema(
      id: 'blr-2',
      name: 'Cinepolis — Orion Mall',
      city: 'Bengaluru',
      address: 'Rajajinagar • 6.1 km away',
      amenities: ['4DX', 'Dolby Atmos', 'Recliners'],
    ),
  ],
  'Delhi NCR': [
    Cinema(
      id: 'del-1',
      name: 'Lumiere Grand — Chanakyapuri',
      city: 'Delhi NCR',
      address: 'Yashwant Place • 3.0 km away',
      amenities: ['IMAX Laser', 'Luxury Sofas', 'Valet'],
    ),
    Cinema(
      id: 'del-2',
      name: 'Director\'s Cut — Ambience Mall',
      city: 'Delhi NCR',
      address: 'Vasant Kunj • 7.4 km away',
      amenities: ['Butler Service', 'Dolby Atmos', '4K Laser'],
    ),
  ],
  'Chennai': [
    Cinema(
      id: 'chn-1',
      name: 'Sathyam Luxe — Royapettah',
      city: 'Chennai',
      address: 'Thiru-Vi-Ka Road • 2.9 km away',
      amenities: ['Dolby Atmos', 'Laser 4K', 'Iconic Popcorn'],
    ),
  ],
  'Visakhapatnam': [
    Cinema(
      id: 'vzg-1',
      name: 'Lumiere Coastal — Beach Road',
      city: 'Visakhapatnam',
      address: 'RK Beach Promenade • 1.5 km away',
      amenities: ['Dolby Atmos', 'Luxury Sofas', 'Ocean Lounge'],
    ),
    Cinema(
      id: 'vzg-2',
      name: 'Varun INOX — Beach Road',
      city: 'Visakhapatnam',
      address: 'Maharanipeta • 3.1 km away',
      amenities: ['Laser 4K', 'Recliners', 'Food Court'],
    ),
  ],
  'Kolkata': [
    Cinema(
      id: 'kol-1',
      name: 'Lumiere Heritage — South City',
      city: 'Kolkata',
      address: 'Prince Anwar Shah Rd • 3.3 km away',
      amenities: ['IMAX 3D', 'Dolby Atmos', 'Luxury Sofas'],
    ),
  ],
};

final nearbyCinemasProvider = Provider<List<Cinema>>((ref) {
  final city = ref.watch(selectedCityProvider);
  return kCityCinemas[city] ?? kCityCinemas['Hyderabad']!;
});

final moviesProvider = FutureProvider<List<Movie>>((ref) async {
  return ref.read(cinemaRepositoryProvider).fetchMovies();
});

final movieSearchQueryProvider = StateProvider<String>((ref) => '');
final selectedGenreFilterProvider = StateProvider<String>((ref) => 'All');

final showtimesProvider = FutureProvider.family<List<Showtime>, String>((ref, movieId) async {
  final city = ref.watch(selectedCityProvider);
  return ref.read(cinemaRepositoryProvider).fetchShowtimes(movieId, city: city);
});

final userTicketsProvider = FutureProvider<List<BookingTicketRecord>>((ref) async {
  return ref.read(cinemaRepositoryProvider).fetchUserTickets();
});
