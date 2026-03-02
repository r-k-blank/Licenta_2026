import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/user_repository.dart';
import '../../../auth/domain/entities/auth_user.dart';

// --- EVENTS ---
abstract class SearchEvent {}
class SearchQueryChanged extends SearchEvent {
  final String query;
  SearchQueryChanged(this.query);
}

// --- STATES ---
abstract class SearchState {}
class SearchInitial extends SearchState {}
class SearchLoading extends SearchState {}
class SearchLoaded extends SearchState {
  final List<AuthUser> users;
  SearchLoaded(this.users);
}
class SearchError extends SearchState {
  final String message;
  SearchError(this.message);
}

// --- BLOC ---
class SearchBloc extends Bloc<SearchEvent, SearchState> {
  final UserRepository _userRepository;

  SearchBloc({required UserRepository userRepository})
      : _userRepository = userRepository,
        super(SearchInitial()) {
    
    on<SearchQueryChanged>((event, emit) async {
      if (event.query.isEmpty) {
        emit(SearchInitial());
        return;
      }

      emit(SearchLoading());
      try {
        final users = await _userRepository.searchUsers(event.query);
        emit(SearchLoaded(users));
      } catch (e) {
        emit(SearchError(e.toString()));
      }
    });
  }
}