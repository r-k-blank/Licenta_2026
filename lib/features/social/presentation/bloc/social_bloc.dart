import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import 'social_event.dart';
import 'social_state.dart';

class SocialBloc extends Bloc<SocialEvent, SocialState> {
  final PostRepository _repository;

  SocialBloc({required PostRepository repository})
      : _repository = repository,
        super(SocialInitial()) {
    
    // 1. LATEST FEED (STREAM)
    on<LoadFeed>((event, emit) async {
      emit(SocialLoading());
      await emit.forEach(
        _repository.getCommunityFeed(),
        onData: (posts) => SocialLoaded(posts),
        onError: (error, stack) => SocialError(error.toString()),
      );
    });

    // 2. TRENDING FEED (FUTURE)
    on<LoadTrendingFeed>((event, emit) async {
      emit(SocialLoading());
      try {
        final posts = await _repository.getTrendingFeed();
        emit(SocialLoaded(posts));
      } catch (e) {
        emit(SocialError(e.toString()));
      }
    });
  }
}