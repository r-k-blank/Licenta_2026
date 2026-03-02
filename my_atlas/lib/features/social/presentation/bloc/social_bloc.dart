import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:my_atlas/features/social/data/repositories/post_repository.dart';
import 'social_event.dart';
import 'social_state.dart';

class SocialBloc extends Bloc<SocialEvent, SocialState> {
  final PostRepository _repository;

  SocialBloc({required PostRepository repository})
      : _repository = repository,
        super(SocialInitial()) {
    on<LoadFeed>((event, emit) async {
      emit(SocialLoading());
      try {
        final posts = await _repository.loadInitialCommunityFeed();
        emit(
          SocialLoaded(
            posts,
            hasMore: _repository.hasMoreCommunity,
            isTrending: false,
          ),
        );
      } catch (e) {
        emit(SocialError(e.toString()));
      }
    });

    on<LoadTrendingFeed>((event, emit) async {
      emit(SocialLoading());
      try {
        final posts = await _repository.getTrendingFeed(reset: true);
        emit(
          SocialLoaded(
            posts,
            hasMore: _repository.hasMoreTrending,
            isTrending: true,
          ),
        );
      } catch (e) {
        emit(SocialError(e.toString()));
      }
    });

    on<LoadMoreFeed>((event, emit) async {
      final currentState = state;
      if (currentState is! SocialLoaded ||
          currentState.isLoadingMore ||
          !currentState.hasMore) {
        return;
      }

      emit(currentState.copyWith(isLoadingMore: true));
      try {
        final posts = currentState.isTrending
            ? await _repository.loadMoreTrendingFeed()
            : await _repository.loadMoreCommunityFeed();

        emit(
          currentState.copyWith(
            posts: posts,
            isLoadingMore: false,
            hasMore: currentState.isTrending
                ? _repository.hasMoreTrending
                : _repository.hasMoreCommunity,
          ),
        );
      } catch (e) {
        emit(SocialError(e.toString()));
      }
    });
  }
}
