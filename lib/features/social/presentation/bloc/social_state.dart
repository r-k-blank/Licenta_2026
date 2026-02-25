import '../../data/models/post_model.dart';

abstract class SocialState {}
class SocialInitial extends SocialState {}
class SocialLoading extends SocialState {}
class SocialLoaded extends SocialState {
  final List<PostModel> posts;
  final bool hasMore;
  final bool isLoadingMore;
  final bool isTrending;

  SocialLoaded(
    this.posts, {
    this.hasMore = false,
    this.isLoadingMore = false,
    this.isTrending = false,
  });

  SocialLoaded copyWith({
    List<PostModel>? posts,
    bool? hasMore,
    bool? isLoadingMore,
    bool? isTrending,
  }) {
    return SocialLoaded(
      posts ?? this.posts,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isTrending: isTrending ?? this.isTrending,
    );
  }
}
class SocialError extends SocialState {
  final String message;
  SocialError(this.message);
}
