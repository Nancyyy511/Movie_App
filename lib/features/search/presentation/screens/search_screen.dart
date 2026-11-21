import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:movie/core/constants/app_dimens.dart';
import 'package:movie/core/widgets/app_text_field.dart';
import 'package:movie/core/widgets/empty_state.dart';
import 'package:movie/core/widgets/error_view.dart';
import 'package:movie/features/movies/presentation/widgets/movie_grid.dart';
import 'package:movie/features/search/presentation/cubit/search_cubit.dart';
import 'package:movie/features/search/presentation/cubit/search_state.dart';

/// Search tab. The text field sends every change to [SearchCubit]; the
/// area below shows whatever state the cubit is in.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  // The text field's controller is UI state, so it stays here.
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimens.screenPadding,
              AppDimens.screenPadding,
              AppDimens.screenPadding,
              8,
            ),
            child: AppTextField(
              hint: 'Search',
              prefixIcon: Icons.search,
              controller: _controller,
              textInputAction: TextInputAction.search,
              onChanged: context.read<SearchCubit>().search,
            ),
          ),
          Expanded(
            child: BlocBuilder<SearchCubit, SearchState>(
              builder: (context, state) => switch (state) {
                SearchInitial() => const EmptyState(),
                SearchLoading() => const Center(
                  child: CircularProgressIndicator(),
                ),
                SearchEmpty() => const EmptyState(
                  message: 'No movies match your search',
                ),
                SearchError(:final message) => ErrorView(
                  message: message,
                  onRetry: context.read<SearchCubit>().retry,
                ),
                SearchLoaded(:final results) => MovieGrid(
                  movies: results,
                  padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPadding + 16),
                ),
              },
            ),
          ),
        ],
      ),
    );
  }
}
