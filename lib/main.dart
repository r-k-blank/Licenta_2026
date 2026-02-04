import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/notification_repository.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import 'package:my_atlas/features/social/data/repositories/user_repository.dart';
import 'package:my_atlas/features/social/presentation/bloc/search_bloc.dart';
import 'package:my_atlas/features/trips/domain/repositories/trip_repository.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'features/discover/domain/repositories/map_repository.dart';
import 'features/discover/data/repositories/map_repository_impl.dart';

import 'core/constants/app_colors.dart';
import 'core/services/push_notification_service.dart';
import 'core/services/connectivity_service.dart';
import 'core/services/offline_service.dart';

// --- IMPORTS SERVICES (NEW - Self-hosted backend) ---
import 'features/auth/data/datasources/auth_api_service.dart';

// --- IMPORTS REPOSITORIES ---
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/trips/data/repositories/trip_repository_impl.dart';


// --- IMPORTS BLOCS ---
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/social/presentation/bloc/social_bloc.dart';
import 'features/social/presentation/bloc/social_event.dart';
import 'features/trips/presentation/bloc/trip_bloc.dart';
import 'features/trips/presentation/bloc/trip_event.dart';
import 'features/chat/presentation/bloc/chat_bloc.dart';
import 'features/chat/presentation/bloc/chat_event.dart';

// 👇 IMPORTUL NOU (LIPSEA)
import 'features/discover/presentation/bloc/discover_bloc.dart';

import 'features/auth/presentation/screens/auth_screen.dart';
import 'navigation/main_navigation.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Încarcă variabilele de mediu (.env)
  await dotenv.load(fileName: ".env");
  
  // Inițializează serviciile backend (self-hosted)
  await _initializeServices();

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  runApp(const AtlasApp());
}

/// Inițializează serviciile pentru backend-ul self-hosted
Future<void> _initializeServices() async {
  print("LOG: 🚀 Inițializez serviciile backend...");
  
  // Initialize connectivity monitoring FIRST (needed for offline auth check)
  await ConnectivityService.instance.initialize();
  
  // Initialize offline service (database and tile cache path)
  await OfflineService.instance.initialize();
  await OfflineService.instance.initTileCachePath();
  
  // Verificăm dacă avem un token salvat și validăm sesiunea
  // Folosim singleton-ul global authApiService
  await authApiService.initializeFromStorage();
  
  // Inițializează push notifications
  await PushNotificationService().initialize();
  
  print("LOG: ✅ Servicii backend inițializate");
}

class AtlasApp extends StatelessWidget {
  const AtlasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>(create: (_) => AuthRepositoryImpl()),
        RepositoryProvider<TripRepository>(create: (_) => TripRepositoryImpl()),
        RepositoryProvider<PostRepository>(create: (_) => PostRepository()),
        RepositoryProvider<UserRepository>(create: (_) => UserRepository()),
        RepositoryProvider<NotificationRepository>(
          create: (_) => NotificationRepository(),
        ),
        RepositoryProvider<MapRepository>(
          create: (context) => MapRepositoryImpl(
            // Injectăm PostRepository pe care l-am creat mai sus
            postRepository: context.read<PostRepository>(),
          ),
        ),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>(
            create: (context) =>
                AuthBloc(authRepository: context.read<AuthRepository>())
                  ..add(AuthSubscriptionRequested()),
          ),
          BlocProvider<TripBloc>(
            create: (context) =>
                TripBloc(tripRepository: context.read<TripRepository>())
                  ..add(LoadTrips()),
          ),
          // 👇 UPDATE SOCIAL BLOC
          BlocProvider<SocialBloc>(
            create: (context) =>
                SocialBloc(repository: context.read<PostRepository>())
                  ..add(LoadFeed()),
          ),
          // 👇 UPDATE SEARCH BLOC
          BlocProvider<SearchBloc>(
            create: (context) =>
                SearchBloc(userRepository: context.read<UserRepository>()),
          ),
          BlocProvider<DiscoverBloc>(
            create: (context) => DiscoverBloc(
              mapRepository: context
                  .read<MapRepository>(), 
            ),
          ),
          // Chat BLoC
          BlocProvider<ChatBloc>(
            create: (context) => ChatBloc()..add(LoadConversations()),
          ),
        ],
        child: MaterialApp(
          title: 'ATLAS',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            primaryColor: AppColors.primary,
            scaffoldBackgroundColor: AppColors.surface,
            fontFamily: 'Montserrat',
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.secondary,
              primary: AppColors.primary,
              secondary: AppColors.secondary,
              surface: AppColors.surface,
            ),
            useMaterial3: true,
          ),
          home: const AuthWrapper(),
        ),
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authStatus = context.select((AuthBloc bloc) => bloc.state.status);

    if (authStatus == AuthStatus.authenticated) {
      return const MainNavigation();
    }
    return const AuthScreen();
  }
}
