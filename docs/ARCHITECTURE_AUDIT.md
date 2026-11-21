# Architecture Audit (before refactor)

Snapshot of the project **before** the Feature-First Clean Architecture refactor.
Written from a full read of all 56 Dart files plus their import graph.

## 1. Current shape

```
lib/
  app.dart, main.dart
  core/constants/  app_assets, app_colors, app_dimens, app_routes
  core/theme/      app_theme, app_text_styles
  core/utils/      validators, ui_helpers
  data/            sample_data.dart
  models/          movie, cast, user_model
  services/        library_service.dart
  screens/         one folder per screen (12 screens)
  widgets/         17 shared widgets (generic AND movie-specific mixed together)
```

It's organized by layer type ("all models here, all screens there"), not by feature.

## 2. State management today

| Where | Mechanism | Kind of state |
|---|---|---|
| `LibraryService` | global singleton holding 3 `ValueNotifier`s (user, watchList, history) | **app/business state**, shared between Register, Details, Profile and Update Profile |
| Home, Search, Browse, Details | read `SampleData` **synchronously** inside `build()` | **data loading**, with no loading/error handling |
| MainLayout | `setState` (tab index, browse genre) | navigation/UI state |
| Forms, password eye, carousels, language switch | `setState` / `StatefulWidget` | ephemeral widget state (fine as is) |

## 3. Problems found

1. **The UI reads the data source directly.** `home_screen`, `search_screen`, `browse_screen`, `movie_details_screen`, `main_layout` and even `onboarding_data` import `data/sample_data.dart`. Swapping in the YTS API would mean editing 6 UI files.
2. **Everything is synchronous.** A real API is async and can fail. No screen has loading or error states.
3. **`core` depends on features.** `core/constants/app_routes.dart` imports all 8 screens, while those screens import `core`. That's a dependency cycle, and `core` stops being reusable.
4. **Global mutable singleton.** `LibraryService.instance` is reached from 4 screens, which makes it hard to test (tests must call `reset()`) and hard to replace.
5. **Mixed responsibilities in `sample_data.dart`.** It holds raw data plus business queries (`search`, `similarTo`, `byGenre`) plus UI configuration (`homeSections`, `genres` order).
6. **`widgets/` mixes three kinds of widget:**
   - generic UI kit: `AppButton`, `AppTextField`, `AppImage`, `CustomAppBar`…
   - movie-domain widgets: `MovieCard`, `MovieGrid`, `GenreChip`…
   - single-feature widgets: `OrDivider` and `LanguageSwitch` (auth only), `HeadlineBanner` (home only), `StatChip` and `CastCard` (details only), `AvatarItem` (profile sheet only).
7. **Models are not entities.** `Movie`, `Cast` and `UserModel` are plain Dart (good), but they live in a global `models/` folder with no layer meaning.
8. **No duplicated code** worth flagging, and no unnecessary packages (only `cupertino_icons`).

## 4. File-by-file decision

| File | Current responsibility | Target layer | Decision | Depended on by |
|---|---|---|---|---|
| main.dart | entry point | app | keep, and now creates the DI container | – |
| app.dart | MaterialApp + theme + routes | app | **move** to `app/app.dart`, add app-wide BlocProviders | main, tests |
| core/constants/app_routes.dart | route names **and** route table (imports screens) | app + core | **split**: names → `core/routing/route_names.dart`, table → `app/routes/app_router.dart` | 8 screens, movie_card |
| core/constants/app_colors, app_dimens, app_assets | design tokens | core | keep | almost every UI file |
| core/theme/* | ThemeData, text styles | core | keep | app, widgets |
| core/utils/validators.dart | form rules | core | keep (shared by auth + profile) | login, register, forget, update profile |
| core/utils/ui_helpers.dart | snackbar helper | core | keep | 4 screens |
| data/sample_data.dart | sample movies + queries + UI config | movies/data | **split**: data → `movies/data/datasources/movie_sample_data_source.dart`; genres → domain; home sections → home presentation | 6 UI files (problem 1) |
| models/movie.dart, cast.dart | movie objects | movies/domain | **move** → `movies/domain/entities/` | ~12 files |
| models/user_model.dart | profile object | profile/domain | **move + rename** → `UserProfile` entity | register, profile, library_service |
| services/library_service.dart | profile + watch list + history state | profile (all 3 layers) | **split**: in-memory data source, repository contract + impl, use cases, `ProfileCubit` + `LibraryCubit` | register, details, profile, update profile |
| screens/splash | splash UI | splash/presentation | move | routes |
| screens/onboarding/* | onboarding UI + static content | onboarding/presentation | move; `onboarding_data` stops importing sample data | routes |
| screens/auth/* | login, register, forget UI | auth/presentation | move; register saves the profile through `ProfileCubit` | routes |
| screens/main_layout/* | tabs + nav bar | main_layout/presentation | move; provides Home/Search/Browse cubits | routes |
| screens/home/* | home UI | home/presentation | move + `HomeCubit` | main_layout |
| screens/search/search_screen | search UI + query logic | search/presentation | move + `SearchCubit` | main_layout |
| screens/browse/browse_screen | browse UI + filtering | browse/presentation | move + `BrowseCubit` | main_layout |
| screens/movie_details/* | details UI + similar lookup + history/bookmark calls | movie_details/presentation | move + `MovieDetailsCubit` | routes |
| screens/profile/* | profile + update profile UI | profile/presentation | move; read and write through cubits | main_layout, routes |
| widgets/app_button, app_text_field, app_image, app_logo, custom_app_bar, empty_state, section_title | generic UI kit | core/widgets | move | many |
| widgets/avatar_item.dart (`AvatarCircle`) | round avatar | core/widgets | **split**: `AvatarCircle` → core (used by auth + profile) | register carousel, profile |
| widgets/avatar_item.dart (`AvatarItem`) | sheet tile | profile/presentation | split → profile widgets | avatar sheet |
| widgets/movie_card, movie_grid, rating_badge, genre_chip | movie widgets | movies/presentation | move | home, search, browse, profile, details |
| widgets/cast_card, stat_chip | details-only widgets | movie_details/presentation | move | details |
| widgets/headline_banner | home-only widget | home/presentation | move | home |
| widgets/language_switch, or_divider | auth-only widgets | auth/presentation | move | login, register |

## 5. Decisions

- **State management:** migrate **app/business state** to **Cubit** (`flutter_bloc`): loading movies, search, browse, details, profile, watch list and history. Keep `setState` for **ephemeral widget state** (form fields, password eye, carousel page, language toggle, selected tab), as the official BLoC docs recommend. Full BLoC with events isn't needed: every interaction is a single method call.
- **DI:** a small hand-written container (`app/di/app_dependencies.dart`) instead of `get_it`. It has one place to swap the sample data source for the YTS one, and no extra package.
- **Errors:** `core/error/failure.dart`. Repositories convert any data-source exception into a `Failure`. Cubits turn a `Failure` into an error state.
- **Layers per feature:** only where they add value.
  - `movies`: data + domain + presentation (shared movie widgets)
  - `profile`: data + domain + presentation
  - splash, onboarding, auth, home, search, browse, movie_details, main_layout: **presentation only**. Search and browse reuse the movies use cases, so a `search/domain` would only duplicate them.
- **Why `movie_details` is its own feature:** it depends on both `movies` and `profile` (bookmark/history), and `profile` depends on `movies` (watch-list grid). Keeping details inside `movies` would create the cycle movies → profile → movies.
- **No `shared/` and no `core/network`:** `core/widgets` already holds the shared UI kit. `core/network` (an HTTP client) is added together with the first real endpoint, not before.
