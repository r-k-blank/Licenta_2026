import '../../data/models/post_model.dart';

abstract class SocialState {}
class SocialInitial extends SocialState {}
class SocialLoading extends SocialState {}
class SocialLoaded extends SocialState {
  final List<PostModel> posts;
  SocialLoaded(this.posts);
}
class SocialError extends SocialState {
  final String message;
  SocialError(this.message);
}