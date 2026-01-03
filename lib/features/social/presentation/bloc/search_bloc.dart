import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../auth/domain/entities/auth_user.dart';
import '../../data/repositories/social_repository.dart';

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
  final SocialRepository _socialRepository;

  SearchBloc({required SocialRepository socialRepository})
      : _socialRepository = socialRepository,
        super(SearchInitial()) {
    
    on<SearchQueryChanged>((event, emit) async {
      if (event.query.isEmpty) {
        emit(SearchInitial());
        return;
      }

      emit(SearchLoading());
      try {
        final users = await _socialRepository.searchUsers(event.query);
        emit(SearchLoaded(users));
      } catch (e) {
        emit(SearchError(e.toString()));
      }
    });
  }
}