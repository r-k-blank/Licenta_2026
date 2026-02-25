abstract class SocialEvent {}

class LoadFeed extends SocialEvent {} // Latest (Default)

class LoadTrendingFeed extends SocialEvent {} // Trending (Nou)

class LoadMoreFeed extends SocialEvent {}
