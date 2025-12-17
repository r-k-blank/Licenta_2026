import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart'; // 👈 1. IMPORT OBLIGATORIU
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/constants/app_colors.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_event.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/auth/presentation/screens/auth_screen.dart';
import 'navigation/main_navigation.dart'; 

// 👈 2. Funcția TREBUIE să fie 'async'
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // 👈 3. LINIA MAGICĂ CARE LIPSEA SAU NU ERA EXECUTATĂ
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
    return RepositoryProvider<AuthRepository>(
      create: (context) => AuthRepositoryImpl(),
      child: BlocProvider<AuthBloc>(
        create: (context) => AuthBloc(
          authRepository: context.read<AuthRepository>(),
        )..add(AuthSubscriptionRequested()),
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