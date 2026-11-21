# Movies App: Architecture

Feature-First Clean Architecture with **Presentation / Domain / Data** layers,
**Cubit** (`flutter_bloc`) for state, and a small hand-written DI container.
The pre-refactor audit is in [docs/ARCHITECTURE_AUDIT.md](docs/ARCHITECTURE_AUDIT.md).

---

## 1. Folder structure (as implemented)

```
lib/
├── main.dart                         creates AppDependencies, runs Movies
├── app/                              composition root (the only place that knows every feature)
│   ├── app.dart                      MaterialApp + app-wide cubits (Profile, Library)
│   ├── di/app_dependencies.dart      data source → repository → use cases wiring
│   └── routes/app_router.dart        route table + per-route cubits
├── core/                             shared by all features; imports NO feature
│   ├── constants/                    app_colors, app_dimens, app_assets
│   ├── error/failure.dart            the single error type that leaves the data layer
│   ├── routing/app_routes.dart       route NAMES only
│   ├── theme/                        app_theme, app_text_styles
│   ├── utils/                        validators, ui_helpers (snackbar)
│   └── widgets/                      generic UI kit: AppButton, AppTextField, AppImage, AppLogo,
│                                     CustomAppBar, EmptyState, ErrorView, SectionTitle, AvatarCircle
└── features/
    ├── movies/          data + domain + presentation(widgets)
    │   ├── data/datasources/         MovieDataSource (interface), MovieSampleDataSource (temporary)
    │   ├── data/repositories/        MovieRepositoryImpl
    │   ├── domain/entities/          Movie, Cast, MovieGenres
    │   ├── domain/repositories/      MovieRepository (contract)
    │   ├── domain/usecases/          GetMovies, SearchMovies, GetMovieDetails,
    │   │                             GetSimilarMovies, GetMoviesByGenre
    │   └── presentation/widgets/     MovieCard, MovieGrid, RatingBadge, GenreChip
    ├── profile/         data + domain + presentation
    │   ├── data/datasources/         ProfileLocalDataSource (interface), InMemoryProfileDataSource
    │   ├── data/repositories/        ProfileRepositoryImpl
    │   ├── domain/entities/          UserProfile
    │   ├── domain/repositories/      ProfileRepository (contract)
    │   ├── domain/usecases/          profile_usecases (Get/UpdateProfile),
    │   │                             library_usecases (GetLibrary, ToggleWatchList, AddToHistory, ClearLibrary)
    │   └── presentation/             ProfileCubit, LibraryCubit, Profile + Update Profile screens,
    │                                 ProfileHeader, AvatarPickerSheet, AvatarItem
    ├── home/            presentation: HomeCubit, HomeScreen, carousel, category row, headline banner
    ├── search/          presentation: SearchCubit, SearchScreen
    ├── browse/          presentation: BrowseCubit, BrowseScreen
    ├── movie_details/   presentation: MovieDetailsCubit, MovieDetailsScreen, hero, screenshots, stat chip, cast card
    ├── main_layout/     presentation: MainLayout (4 tabs), AppBottomNavBar
    ├── auth/            presentation: Login, Register, Forget Password, auth widgets
    ├── onboarding/      presentation: OnboardingScreen, pages, static content
    └── splash/          presentation: SplashScreen
```

**Why some features have only `presentation/`:** layers exist only where they do real work.
- **Search and Browse** reuse the movies use cases. A `search/domain` would only copy them.
- **Auth** has no backend yet. Register saves the profile through `ProfileCubit`. The data and domain layers get added together with real authentication.
- **Splash, Onboarding and MainLayout** are pure UI.

**Why `movie_details` is separate from `movies`:** it depends on both `movies` and `profile`. `profile` already depends on `movies`, so putting details inside `movies` would create the cycle movies → profile → movies.

**Why there's no `shared/` folder:** `core/widgets` is the one place for widgets that know nothing about movies. Widgets that use the `Movie` entity live in `features/movies/presentation/widgets`.

**Why there's no `core/network` yet:** an HTTP client is added together with the first real endpoint (see §8).

---

## 2. Layer responsibilities

| Layer | Contains | May import | Must NOT import |
|---|---|---|---|
| **Domain** | entities, repository **contracts**, use cases, business rules | other features' domain, `core/error` | Flutter, `flutter_bloc`, HTTP, JSON, data, presentation |
| **Data** | data sources, (future) JSON models, repository **implementations** | domain, `core/error` | presentation |
| **Presentation** | screens, widgets, cubits + states | domain (entities + use cases), `core`, other features' presentation | data |
| **core** | design tokens, theme, generic widgets, error, utils, route names | Flutter only | `features/`, `app/` |
| **app** | DI, router, MaterialApp | everything | nothing imports `app/` except `main.dart` (and tests) |

Business rules live in the **domain**:
- a blank search query never hits the repository (`SearchMoviesUseCase`)
- toggling the watch list adds the movie to the top, or removes it (`ToggleWatchListUseCase`)
- history is newest-first with no duplicates (`AddToHistoryUseCase`)
- profile text is saved trimmed (`UpdateProfileUseCase`)

## 3. Dependency flow

```
 UI widget ──calls──► Cubit ──calls──► UseCase ──calls──► Repository (contract, domain)
                                                              ▲ implements
                                                   RepositoryImpl (data) ──► DataSource (interface)
                                                                                  ▲ implements
                                              MovieSampleDataSource  /  (future) MovieRemoteDataSource
```

- **Dependency inversion:** the domain defines `MovieRepository`, and the data layer implements it. Arrows point **inward**, toward the domain.
- **Errors:** a data source may throw anything. The repository's `_guard` converts it into a `Failure`, and the cubit catches the `Failure` and emits an error state. Screens show `ErrorView` with "Try Again".
- **Wiring** happens only in `app/di/app_dependencies.dart`. Cubits are created in `app/app.dart` (app-wide) or `app/routes/app_router.dart` (per route), so screens never construct their own dependencies.

Cross-feature imports, checked with grep:
```
auth → profile          main_layout → home, search, browse, profile
home/search/browse → movies          movie_details → movies, profile          profile → movies
```
`movies` imports no other feature, and there are no cycles.

## 4. State management

**Cubit (`flutter_bloc`) handles app and business state:**

| Cubit | Scope | States |
|---|---|---|
| `ProfileCubit` | app-wide (above MaterialApp) | `ProfileLoading / ProfileLoaded / ProfileError` |
| `LibraryCubit` | app-wide | `LibraryState{watchList, history, errorMessage}` |
| `HomeCubit` | MainLayout route | `HomeLoading / HomeLoaded / HomeError` (+ an empty view in the UI) |
| `SearchCubit` | MainLayout route | `SearchInitial / Loading / Loaded / Empty / Error` (ignores outdated answers) |
| `BrowseCubit` | MainLayout route | `BrowseState{genres, selectedGenre, status, movies}` |
| `MovieDetailsCubit` | each Details route | `MovieDetailsState{movie, status, similar}`: the passed movie shows instantly, extra data loads after |

**`setState` stays for ephemeral widget state:** form fields, the password eye, carousel position, the language toggle, the selected bottom tab, and avatar selection before saving. This follows the BLoC docs' guidance. Full `Bloc` with events wasn't used, because every interaction is a single method call and a Cubit is simpler with nothing lost.

The **app-wide** cubits are provided above `MaterialApp` because Register, Details and Profile live on different routes but share them. When you bookmark on Details, the `LibraryCubit` emits and the Profile tab rebuilds.

## 5. Shared widgets strategy

1. **Generic** (no domain knowledge) → `core/widgets/`
2. **Uses a `Movie`** and is used by several features → `features/movies/presentation/widgets/`
3. **Used by one feature only** → that feature's `presentation/widgets/`

A widget moves "up" only when a second feature needs it.

## 6. How to add a new feature

1. Create `lib/features/<name>/presentation/screens/<name>_screen.dart`.
2. **If it needs data:**
   - **domain:** entity, repository contract, use cases (pure Dart)
   - **data:** data source interface and implementation, plus a repository impl that converts errors with `Failure`
3. If it has async or business state, add `presentation/cubit/<name>_cubit.dart` + `<name>_state.dart`. Inject the use cases through the constructor.
4. Register the data source, repository and use cases in `AppDependencies`.
5. Add the route name to `core/routing/app_routes.dart`. Add the builder, plus a `BlocProvider` if needed, to `AppRouter`.
6. Add tests: use-case/cubit unit tests and a widget flow test (`test/helpers/test_app.dart`).

## 7. Tests

| File | Covers |
|---|---|
| `test/features/movies/movies_domain_data_test.dart` | all 5 movie use cases, repository error mapping |
| `test/features/movies/movie_cubits_test.dart` | Home, Search, Browse and Details cubits, both online and offline (error states) |
| `test/features/profile/profile_domain_test.dart` | library and profile rules, storage failure, Profile/Library cubits |
| `test/widget_test.dart` | end-to-end flows: onboarding, login, register → profile, tabs, search, See More → Browse, details bookmark, profile and avatar sheet, exit |
| `test/small_screen_test.dart` | no overflow on 320×568 and 430×932, on every screen |

Each widget test creates a fresh `AppDependencies`, so no state leaks between tests.

## 8. How to add the YTS API (next step)

Nothing in `domain/` or `presentation/` needs to change.

1. `flutter pub add http` (or `dio`).
2. `core/network/api_client.dart`: base URL `https://yts.mx/api/v2/`, timeouts, and a `get(path, query)` that throws on non-200 or `status != "ok"`.
3. `features/movies/data/models/movie_model.dart` and `cast_model.dart`: `fromJson` factories mapping the YTS fields to the **entity** (`MovieModel.fromJson(json).toEntity()`). This is the only place JSON keys appear.
4. `features/movies/data/datasources/movie_remote_data_source.dart` implements `MovieDataSource`:

   | Method | Endpoint |
   |---|---|
   | `getMovies` | `list_movies.json?limit=` |
   | `searchMovies` | `list_movies.json?query_term=` |
   | `getMoviesByGenre` | `list_movies.json?genre=` |
   | `getMovieDetails` | `movie_details.json?movie_id=&with_images=true&with_cast=true` |
   | `getSimilarMovies` | `movie_suggestions.json?movie_id=` |

5. In `AppDependencies`: `movieDataSource: MovieRemoteDataSource(ApiClient())`.
6. Delete `movie_sample_data_source.dart`, and point the tests at a fake `MovieDataSource`, like the offline sources already used in `movie_cubits_test.dart`.

To add one more endpoint later, follow this chain:
1. data source method
2. repository contract method + impl
3. use case
4. register it in `AppDependencies`
5. call it from a cubit

Possible improvements once the API exists:
- debounce search typing (with real network latency)
- pagination for Browse
- persist the profile and library with `shared_preferences` or Firebase, through a new `ProfileLocalDataSource` implementation
