import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart'; 
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/constants/app_colors.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/auth/presentation/screens/auth_screen.dart';
import 'navigation/main_navigation.dart'; 
import 'features/trips/data/repositories/trip_repository_impl.dart'; // Import
import 'features/trips/presentation/bloc/trip_bloc.dart'; // Import
import 'features/trips/presentation/bloc/trip_event.dart'; // Import
import 'features/social/data/repositories/social_repository.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Firebase.initializeApp();

  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  
  runApp(const AtlasApp());
}

class AtlasApp extends StatelessWidget {
  const AtlasApp({super.key});

  @override
  Widget build(BuildContext context) {
     return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>(create: (_) => AuthRepositoryImpl()),
        // 👇 1. Adăugăm TripRepository
        RepositoryProvider<TripRepository>(create: (_) => TripRepositoryImpl()),
        RepositoryProvider<SocialRepository>(create: (_) => SocialRepository()),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>(
            create: (context) => AuthBloc(
              authRepository: context.read<AuthRepository>(),
            )..add(AuthSubscriptionRequested()),
          ),
          // 👇 2. Adăugăm TripBloc
          BlocProvider<TripBloc>(
            create: (context) => TripBloc(
              tripRepository: context.read<TripRepository>(),
            )..add(LoadTrips()), // Îi zicem să încarce lista imediat ce pornește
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
          // Folosim Wrapper-ul pentru a decide pagina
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
    // Ascultăm starea autentificării
    final authStatus = context.select((AuthBloc bloc) => bloc.state.status);

    if (authStatus == AuthStatus.authenticated) {
      return const MainNavigation();
    }
    
    return const AuthScreen();
  }
}