import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import 'package:movie/core/network/api_constants.dart';

part 'movie_api_service.g.dart';

@RestApi()
abstract class MovieApiService {
  factory MovieApiService(Dio dio) = _MovieApiService;

  @GET(ApiConstants.listMovies)
  Future<Map<String, Object?>> getMovies({
    @Query('limit') int? limit,
    @Query('page') int? page,
    @Query('query_term') String? queryTerm,
    @Query('genre') String? genre,
    @Query('sort_by') String? sortBy,
  });

  @GET(ApiConstants.movieDetails)
  Future<Map<String, Object?>> getMovieDetails(
    @Query('movie_id') int movieId, {
    @Query('with_cast') bool withCast = true,
    @Query('with_images') bool withImages = true,
  });

  @GET(ApiConstants.movieSuggestions)
  Future<Map<String, Object?>> getSuggestions(@Query('movie_id') int movieId);
}
