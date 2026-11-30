# Movies App: Architecture

Feature-First Clean Architecture with **Presentation / Domain / Data** layers,
**Cubit** (`flutter_bloc`) for state, and a small hand-written DI container.
Movies come from the YTS API; accounts, profiles and the per-user Watch List /
History use Firebase Auth and Cloud Firestore.
The pre-refactor audit is in [docs/ARCHITECTURE_AUDIT.md](docs/ARCHITECTURE_AUDIT.md).

---

## 1. Folder structure (as implemented)

```
lib/
├── main.dart                         initializes Firebase (Android/iOS), creates
│                                     AppDependencies.remote(firebase: ...), runs MoviesApp
├── firebase_options.dart             FlutterFire client configuration (Android, iOS)
├── app/                              composition root (the only place that knows every feature)
│   ├── app.dart                      MaterialApp + app-wide cubits (Auth, Profile, Library)
│   │                                 + the session listener (restore / sign-out)
│   ├── di/app_dependencies.dart      data sources → repositories → use cases → cubits
│   └── routes/
│       ├── app_router.dart           route table + per-route cubits (and their page sizes)
│       └── current_route_observer.dart   remembers the top route (sign-out redirect)
├── core/                             shared by all features; imports NO feature
│   ├── constants/                    app_colors, app_dimens, app_assets (+ image sources)
│   ├── error/failure.dart            the single error type that leaves the data layer
│   ├── network/                      api_constants (base URL, endpoints, timeouts),
│   │                                 dio_factory (configured Dio), api_exception (network errors)
│   ├── routing/app_routes.dart       route NAMES only
│   ├── theme/                        app_theme, app_text_styles
│   ├── utils/                        validators, ui_helpers (snackbar)
│   └── widgets/                      generic UI kit: AppButton, AppTextField, AppImage, AppLogo,
│                                     CustomAppBar, EmptyState, ErrorView, SectionTitle, AvatarCircle
└── features/
    ├── movies/          data + domain + presentation(widgets, paging)
    │   ├── data/datasources/         MovieDataSource (interface),
    │   │                             MovieApiService (Retrofit, + generated .g.dart),
    │   │                             MovieRemoteDataSource (YTS API, used by the app),
    │   │                             MovieSampleDataSource (offline sample data, used by tests)
    │   ├── data/models/              MovieModel, CastModel (json_serializable, + generated .g.dart)
    │   ├── data/repositories/        MovieRepositoryImpl
    │   ├── domain/entities/          Movie, Cast, MovieGenres
    │   ├── domain/repositories/      MovieRepository (contract)
    │   ├── domain/usecases/          GetMovies, SearchMovies, GetMovieDetails,
    │   │                             GetSimilarMovies, GetMoviesByGenre
    │   ├── presentation/paging/      PagedMovies (one paginated feed),
    │   │                             LoadMoreScrollListener + PaginationConfig (scroll trigger)
    │   └── presentation/widgets/     MovieCard, MovieGrid, LoadMoreFooter, RatingBadge, GenreChip
    ├── auth/            data + domain + presentation
    │   ├── data/datasources/         AuthRemoteDataSource (interface),
    │   │                             FirebaseAuthRemoteDataSource (Firebase Auth + Google Sign-In),
    │   │                             UnavailableAuthRemoteDataSource (no Firebase: web/desktop, tests)
    │   ├── data/                     AuthErrorMapper (Firebase error codes → messages),
    │   │                             repositories/AuthRepositoryImpl
    │   ├── domain/entities/          AuthUser, AuthFailure + AuthErrorCode
    │   ├── domain/repositories/      AuthRepository (contract), GoogleSignInResult
    │   ├── domain/usecases/          Register, Login, GoogleSignIn, ForgotPassword, Logout,
    │   │                             GetCurrentUser, WatchAuthState
    │   └── presentation/             AuthCubit (session), LoginCubit, RegisterCubit,
    │                                 ForgotPasswordCubit, Login / Register / Forget Password
    │                                 screens, AvatarCarousel, LanguageSwitch, OrDivider, AuthLinkText
    ├── profile/         data + domain + presentation
    │   ├── data/datasources/         ProfileRemoteDataSource (interface):
    │   │                             FirestoreProfileRemoteDataSource, UnavailableProfileRemoteDataSource
    │   │                             LibraryDataSource (interface):
    │   │                             FirestoreLibraryDataSource, InMemoryLibraryDataSource
    │   ├── data/models/              UserProfileModel, LibraryMovieModel (Firestore documents)
    │   ├── data/repositories/        ProfileRepositoryImpl
    │   ├── domain/entities/          UserProfile, ProfileRules
    │   ├── domain/repositories/      ProfileRepository (contract)
    │   ├── domain/usecases/          profile_usecases (Get/Create/Ensure/UpdateProfile),
    │   │                             library_usecases (GetLibrary, ToggleWatchList, AddToHistory)
    │   └── presentation/             ProfileCubit, LibraryCubit, Profile + Update Profile screens,
    │                                 ProfileHeader, AvatarPickerSheet, AvatarItem
    ├── home/            presentation: HomeCubit, HomeScreen, carousel, category row, headline banner
    ├── search/          presentation: SearchCubit, SearchScreen
    ├── browse/          presentation: BrowseCubit, BrowseScreen
    ├── movie_details/   presentation: MovieDetailsCubit, MovieDetailsScreen, hero, screenshots, stat chip, cast card
    ├── main_layout/     presentation: MainLayout (4 tabs), AppBottomNavBar
    ├── onboarding/      presentation: OnboardingScreen, pages, OnboardingData,
    │                                 OnboardingImagePreloader (images prepared during Splash)
    └── splash/          presentation: SplashScreen (session check + onboarding image preload)
```

**Why some features have only `presentation/`:** layers exist only where they do real work.
- **Search and Browse** reuse the movies use cases. A `search/domain` would only copy them.
- **Splash, Onboarding and MainLayout** have no data of their own. Onboarding's images are TMDB URLs listed in `OnboardingData`.

**Why `movie_details` is separate from `movies`:** it depends on both `movies` and `profile`. `profile` already depends on `movies`, so putting details inside `movies` would create the cycle movies → profile → movies.

**Why there's no `shared/` folder:** `core/widgets` is the one place for widgets that know nothing about movies. Widgets that use the `Movie` entity live in `features/movies/presentation/widgets`.

**Why `core/network` holds no movie code:** it only configures HTTP (Dio, base URL, timeouts, error types). The YTS endpoints, JSON models and response checks belong to the movies data layer (see §8).

---

## 2. Layer responsibilities

| Layer | Contains | May import | Must NOT import |
|---|---|---|---|
| **Domain** | entities, repository **contracts**, use cases, business rules | other features' domain, `core/error` | Flutter, `flutter_bloc`, HTTP, JSON, Firebase, data, presentation |
| **Data** | data sources, Retrofit API service, Firebase/Firestore access, models, repository **implementations** | domain, `core/error`, `core/network` | presentation |
| **Presentation** | screens, widgets, cubits + states | domain (entities + use cases), `core`, other features' presentation | data |
| **core** | design tokens, theme, generic widgets, error, network setup, utils, route names | Flutter, Dio | `features/`, `app/` |
| **app** | DI, router, MaterialApp, session listener | everything | nothing imports `app/` except `main.dart` (and tests) |

Business rules live in the **domain**:
- a blank search query never hits the repository (`SearchMoviesUseCase`)
- toggling the watch list saves the movie or removes it, based on what the user currently sees (`ToggleWatchListUseCase`)
- history keeps one entry per movie, newest first (`AddToHistoryUseCase`)
- profile text is saved trimmed and validated: name 1-100 characters, phone up to 20, avatar index 0-8 (`ProfileRules`, used by `CreateProfileUseCase` / `UpdateProfileUseCase`)
- an existing profile is never overwritten by sign-in data (`EnsureProfileUseCase` creates a default profile only when none exists)
- a registration whose profile cannot be created removes the half-created account (`RegisterUseCase`)

## 3. Dependency flow

```
 UI widget ──calls──► Cubit ──calls──► UseCase ──calls──► Repository (contract, domain)
                                                              ▲ implements
                                                   RepositoryImpl (data) ──► DataSource (interface)
                                                                                  ▲ implements
   movies   app:   MovieRemoteDataSource ──► MovieApiService (Retrofit) ──► Dio (DioFactory) ──► YTS
            tests: MovieSampleDataSource (local sample movies, no network)
   auth     app:   FirebaseAuthRemoteDataSource ──► Firebase Auth (+ Google Sign-In)
            tests / no Firebase: UnavailableAuthRemoteDataSource, or the fakes in test/helpers
   profile  app:   FirestoreProfileRemoteDataSource, FirestoreLibraryDataSource ──► Cloud Firestore
            tests / no Firebase: UnavailableProfileRemoteDataSource, InMemoryLibraryDataSource
```

- **Dependency inversion:** the domain defines the repository contracts (`MovieRepository`, `AuthRepository`, `ProfileRepository`), and the data layer implements them. Arrows point **inward**, toward the domain.
- **Errors:** `MovieRemoteDataSource` throws only `ApiException` (network/HTTP errors, a YTS `"status": "error"`, malformed JSON, unknown movie id). Firebase errors are mapped by `AuthErrorMapper` (auth) and `ProfileRepositoryImpl` (Firestore). Each repository's `_guard` converts any error into a `Failure` with one user-facing message, and the cubit catches the `Failure` and emits an error state. Screens show `ErrorView` with "Try Again", a Retry footer for a failed next page, or a snackbar.
- **Wiring** happens only in `app/di/app_dependencies.dart`. Cubits are created in `app/app.dart` (app-wide) or `app/routes/app_router.dart` (per route), so screens never construct their own dependencies.

Cross-feature imports, checked with grep:
```
auth → profile          profile → auth, movies          splash → auth, onboarding
main_layout → home, search, browse, profile          movie_details → movies, profile
home/search/browse → movies          movies, onboarding → (no other feature)
```
`movies` imports no other feature. There is one cycle, between `auth` and `profile`:
- `auth → profile`: Register / Login / Google sign-in create or load the user's profile (`CreateProfileUseCase`, `EnsureProfileUseCase`), and the auth screens pass the result to `ProfileCubit`.
- `profile → auth`: the Profile and Update Profile screens sign out through `AuthCubit`.

## 4. State management

**Cubit (`flutter_bloc`) handles app and business state:**

| Cubit | Scope | States |
|---|---|---|
| `AuthCubit` | app-wide (above MaterialApp) | `AuthInitial / AuthAuthenticated{user, restored} / AuthUnauthenticated{signedOut}`. It only mirrors Firebase's auth state stream; `logout()` signs out of Firebase and Google |
| `ProfileCubit` | app-wide | `ProfileInitial` (nobody signed in) `/ ProfileLoading / ProfileLoaded / ProfileError` |
| `LibraryCubit` | app-wide | `LibraryState{uid, watchList, history, isLoading, errorMessage}`. Changes show at once and are saved in the background; a failed save is undone |
| `LoginCubit` | Login route | `LoginInitial / LoginLoading{method: email or google} / LoginSuccess{profile} / LoginFailure` |
| `RegisterCubit` | Register route | `RegisterInitial / RegisterLoading / RegisterSuccess{profile} / RegisterFailure` |
| `ForgotPasswordCubit` | Forget Password route | `ForgotPasswordInitial / Loading / Success / Failure` |
| `HomeCubit` | MainLayout route | `HomeLoading / HomeLoaded{featuredFeed, sections} / HomeError` (+ an empty view in the UI). The 4 first pages load in parallel, all or nothing; each feed then pages on its own |
| `SearchCubit` | MainLayout route | `SearchInitial / Loading / Loaded{feed} / Empty / Error`. Typing is debounced (400 ms); the keyboard "Search" button searches at once |
| `BrowseCubit` | MainLayout route | `BrowseState{genres, selectedGenre, status, feed}` |
| `MovieDetailsCubit` | each Details route | `MovieDetailsState{movie, status, similar, similarStatus}`: the passed movie shows instantly; details and similar movies load in parallel, fail and retry independently |

**Outdated answers are ignored** and no cubit emits after `close()`:
- `HomeCubit`, `SearchCubit`, `BrowseCubit` and `MovieDetailsCubit` use a **generation counter** (a newer request of the same feed/part makes older answers stale).
- `ProfileCubit` and `LibraryCubit` check the **UID** instead: an answer for a user who has signed out, or been replaced by another user, is dropped, so one user's data is never shown to the next.

**The session listener** (`MoviesApp` in `app/app.dart`) reacts to `AuthCubit`:
- `AuthAuthenticated` → `LibraryCubit.load(uid)`, plus `ProfileCubit.restore(...)` for a restored session (explicit sign-ins already passed their profile);
- `AuthUnauthenticated(signedOut: true)` → clear the profile and lists in memory and return to Login, unless the top route is already public (`CurrentRouteObserver`).

**`setState` stays for ephemeral widget state:** form fields, the password eye, carousel position, the language toggle, the selected bottom tab, and avatar selection before saving. This follows the BLoC docs' guidance. Full `Bloc` with events wasn't used, because every interaction is a single method call and a Cubit is simpler with nothing lost.

The **app-wide** cubits are provided above `MaterialApp` because Login, Register, Details and Profile live on different routes but share them. When you bookmark on Details, the `LibraryCubit` emits and the Profile tab rebuilds.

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

| File(s) | Covers |
|---|---|
| `test/features/movies/movies_domain_data_test.dart` | all 5 movie use cases, repository error mapping, pagination |
| `test/features/movies/movie_cubits_test.dart` | Home, Search, Browse and Details cubits, both online and offline (error states) |
| `test/features/auth/**` | auth data (repository, error mapping), use cases (register rollback, login, Google, profile creation), cubits, and the Login / Register / sign-out flows |
| `test/features/profile/profile_domain_test.dart`, `profile_data_test.dart`, `library_test.dart` | profile and library rules, Firestore models and repository, storage failures, Profile / Library cubits (per-UID loading, undo on a failed save) |
| `test/features/profile/presentation/*` | the Delete Account notice and the optional phone on Update Profile |
| `test/features/onboarding/onboarding_preload_test.dart` | Splash waiting for the onboarding images (2 s minimum, time limit, offline, signed-in users), the preloader, no spinners, release on close |
| `test/widget_test.dart` | end-to-end flows: onboarding, login, register → profile, tabs, search, See More → Browse, details bookmark, profile and avatar sheet, exit |
| `test/small_screen_test.dart` | no overflow on 320×568 and 430×932, on every screen |
| `test/core/network/*`, `test/features/movies/data/**` | DioFactory, ApiException, MovieApiService requests, MovieRemoteDataSource, MovieModel / CastModel parsing |
| `test/app/di/app_dependencies_test.dart` | `AppDependencies()` uses sample data; `.remote()` sends requests through the injected Dio; without Firebase, profile storage reports "not available" |
| `test/features/<feature>/presentation/cubit/*_cubit_test.dart` | each cubit with a controlled fake data source: paging, retries, stale answers, closing |
| `test/features/<feature>/presentation/**/*_remote_test.dart` | each feature (cubit and screen) through the PRODUCTION wiring (`AppDependencies.remote`) against a fake YTS server |
| `test/features/movies/presentation/{paging,widgets}/*` | `PagedMovies`, `LoadMoreScrollListener` (thresholds, auto-load guard), `MovieGrid` |
| `firestore_tests/rules_suite.mjs` (not a Flutter test) | the Firestore security rules against the local emulator (see §9) |

Test helpers: `test/helpers/test_app.dart` (pumps the app), `fake_firebase.dart` (fake auth, profile and library storage, signed-in / signed-out sessions), `fake_http_adapter.dart` (a fake network for Dio) and `fake_yts_server.dart` (canned YTS answers per endpoint/feed/page, held-back answers, network errors).

Each widget test creates a fresh `AppDependencies`, so no state leaks between tests. No Flutter test touches the network or a real Firebase project.

## 8. The YTS API integration (as implemented)

The movies come from the YTS API. The domain kept its entities and
contracts (the list methods take a 1-based `page`); the presentation layer
gained pagination, a debounced search and independent loading of the
Details parts.

### 8.1 Wiring

```
main.dart ──► AppDependencies.remote(firebase: ...)        app/di/app_dependencies.dart
                ├─ DioFactory.create()                     core/network/dio_factory.dart
                ├─ MovieApiService(dio)                    features/movies/data/datasources/movie_api_service.dart
                ├─ MovieRemoteDataSource(api)              features/movies/data/datasources/movie_remote_data_source.dart
                └─ MovieRepositoryImpl → 5 use cases       (one instance each, shared by every movie feature)
AppRouter ──► HomeCubit / SearchCubit / BrowseCubit (MainLayout route), MovieDetailsCubit (Details route)
```

- **`AppDependencies.remote({Dio? dio, bool firebase = false})`** builds ONE Dio, ONE `MovieApiService` and ONE `MovieRemoteDataSource` per container. Tests pass their own `dio` (with a fake adapter); the app passes none. `firebase` selects the Firebase data sources (§9).
- **`AppDependencies()`** (no arguments) still uses `MovieSampleDataSource`, `UnavailableAuthRemoteDataSource`, `UnavailableProfileRemoteDataSource` and `InMemoryLibraryDataSource`. Tests pass fakes when they need a signed-in user.
- **`DioFactory.create()`**: base URL `ApiConstants.baseUrl` = `https://movies-api.accel.li/api/v2/`, 30 s connect / receive timeouts, JSON responses, a `LogInterceptor` in debug builds only.
- **`MovieApiService`** (Retrofit) declares the 3 endpoints and returns the raw JSON envelope. Its implementation is generated in `movie_api_service.g.dart`.
- Android: `android/app/src/main/AndroidManifest.xml` declares the `INTERNET` permission (needed by release builds).

### 8.2 Endpoints

| `MovieDataSource` method | Request (relative to the base URL) | Used by |
|---|---|---|
| `getMovies(limit, page)` | `list_movies.json?limit=&page=&sort_by=like_count` (limit clamped to 1-50) | Home carousel (limit 8) |
| `getMoviesByGenre(genre, page)` | `list_movies.json?genre=&limit=20&page=` | Home rows, Browse |
| `searchMovies(query, page)` | `list_movies.json?query_term=<trimmed>&limit=20&page=` (a blank query sends nothing) | Search |
| `getMovieDetails(id)` | `movie_details.json?movie_id=&with_cast=true&with_images=true` | Details |
| `getSimilarMovies(id, limit)` | `movie_suggestions.json?movie_id=` (cut to `limit`, 4) | Details "Similar" |

`MovieRemoteDataSource` checks every answer in the same order: `"status": "ok"` first (YTS reports errors with HTTP 200), then `data`, then parses the movies strictly with `MovieModel` (one malformed movie fails the whole response). An unknown movie id (YTS answers `id: 0`) becomes `ApiErrorType.notFound`. It throws only `ApiException`.

### 8.3 JSON models

`MovieModel` and `CastModel` (`features/movies/data/models/`) use `json_serializable`; `toEntity()` maps them to `Movie` / `Cast`. These are the only places that know JSON keys.
- Required: movie `id`, `title`, `year`. Defaults: rating / runtime / likes `0`, genres / cast `[]`. Poster: large → medium → small cover. Summary: `summary` → `description_full`.
- `CastModel.name` is lenient: missing or `null` becomes `''`, so one nameless actor does not fail a whole movie.

**Generated code** (`*.g.dart`) is committed. After changing an annotated class, regenerate it:

```
dart run build_runner build
```

and review the diff of the `.g.dart` files (a source edited without regenerating silently keeps the OLD behavior).

### 8.4 Pagination

- `PagedMovies` (`movies/presentation/paging/paged_movies.dart`) is one paginated feed: movies deduplicated by id, next page, `hasMore`, load-more loading / error. A retry asks for the SAME page.
- **Page size (opt-in):** when a feed knows how many movies it requested, a shorter page is the last one (on YTS only the last page is short), so no extra empty request is sent. `AppRouter` passes the real sizes: carousel `GetMoviesUseCase.defaultLimit` (8); rows, Browse and Search `MovieDataSource.pageSize` (20). Without a size (as in most cubit tests) only an empty page ends a feed.
- `LoadMoreScrollListener` triggers the next page when less than one screen of content is left (grids, horizontal rows), also when the content does not fill the screen. Guard: at most 2 automatic loads in a row that add no new movie; user scrolling always works. It ignores nested scroll views and hidden `IndexedStack` tabs.
- `MovieGrid(pagination: ...)` adds the listener and a `LoadMoreFooter` (spinner / Retry). Without `pagination` (Profile, Similar) it is the plain `GridView`.
- Home carousel: `MoviesCarousel(onNearEnd:)` prefetches at `length - 3`; a failed page shows a Retry row under the carousel.

### 8.5 Why `MovieSampleDataSource` must NOT be deleted

It is the default of `AppDependencies()`, used by `test/widget_test.dart`, `test/small_screen_test.dart`, `test/features/movies/movie_cubits_test.dart` and others: they run the real repository, use cases, cubits and screens offline and deterministically. Deleting it breaks those tests; the app itself never uses it.

### 8.6 Adding another endpoint

1. `MovieApiService`: add the Retrofit method, then regenerate (`dart run build_runner build`).
2. `MovieDataSource` + `MovieRemoteDataSource` (+ `MovieSampleDataSource`, which also implements the interface): the method, using the same `_request` / `_dataOf` / `_parse` steps.
3. Repository contract method + `MovieRepositoryImpl` (wrapped in `_guard`).
4. A use case, registered in `AppDependencies`.
5. Call it from a cubit; test it with `FakeYtsServer` through `AppDependencies.remote(dio:)`.

## 9. Firebase: authentication, profiles and the library

### 9.1 Initialization

`main.dart` calls `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` only on Android and iOS (`_isFirebaseConfigured`), then creates `AppDependencies.remote(firebase: _isFirebaseConfigured)`. On other platforms Firebase is not initialized: the `Unavailable…` data sources report that sign-in is not available, while movies still load from YTS.

The client configuration (`lib/firebase_options.dart`, `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`) was generated by `flutterfire configure`. It contains public client identifiers, not admin credentials; access to user data is enforced by the Firestore rules (§9.4).

### 9.2 Authentication

- `FirebaseAuthRemoteDataSource` wraps Firebase Auth: email/password registration and login, password reset email, Google sign-in (`google_sign_in` 7, initialized once), sign-out (Firebase and Google), and the auth state stream.
- `AuthRepositoryImpl` converts Firebase errors into `AuthFailure` (`AuthErrorMapper`).
- Use cases combine auth with the profile: `RegisterUseCase` creates the account, then the profile (and removes the account again if the profile cannot be created); `LoginUseCase` and `GoogleSignInUseCase` sign in, then load the profile or create a default one (`EnsureProfileUseCase`).
- `AuthCubit` mirrors the session; the sign-in screens use `LoginCubit`, `RegisterCubit` and `ForgotPasswordCubit`, then go to MainLayout with the loaded profile.
- **Delete Account** is not implemented: the dialog on Update Profile explains this and offers a normal sign-out. The only account deletion in the code is the rollback of a failed registration.

### 9.3 Profile, Watch List and History (Cloud Firestore)

```
users/{uid}                          profile (UserProfileModel)
users/{uid}/watchlist/{movieId}      saved movies    (LibraryMovieModel, savedAt)
users/{uid}/watchHistory/{movieId}   watched movies  (LibraryMovieModel, watchedAt)
```

- Everything is keyed by the Firebase Auth UID and persists across logout, restarts and devices; logout only clears the lists in memory (`LibraryCubit.clear()`).
- Lists are read newest first; saving the same movie again updates its single entry.
- `ProfileRepositoryImpl` maps Firestore errors (`permission-denied`, `unavailable`, `not-found`, …) to safe messages.

### 9.4 Security rules and their tests

- `firestore.rules`: each signed-in user can read and write only `users/{their uid}` and its two sub-collections; documents must have exactly the expected fields and types (mirroring `ProfileRules`), movie entries use the movie id as document id and the server time; everything else is denied.
- `firebase.json` points the Firebase CLI to `firestore.rules`. Publishing (requires access to the Firebase project): `firebase deploy --only firestore:rules --project movie-app-cbf6f`.
- `firestore_tests/rules_suite.mjs` checks the rules against the **local emulator** with a `demo-*` project ID (no real project, data or credentials):

  ```
  firebase emulators:exec --only firestore --project demo-movie-rules-check "node firestore_tests/rules_suite.mjs demo-movie-rules-check"
  ```

  Requirements: Firebase CLI, Java 11+, Node 18+ (see `firestore_tests/README.md`).

## 10. Splash and onboarding

- `SplashScreen` starts a 2-second minimum (`SplashScreen.defaultMinimumDisplay`) and waits for the first auth state.
- **Signed in** (a saved session): it goes to MainLayout after the minimum, without downloading anything for Onboarding.
- **Signed out:** it preloads the onboarding images at the same time as the minimum, then opens Onboarding. `OnboardingImagePreloader` loads every URL in `OnboardingData.imageUrls` into Flutter's image cache in parallel; failures are counted, never thrown, and the wait is capped at 8 seconds (`OnboardingImagePreloader.defaultTimeout`).
- One preloader instance is created by `AppDependencies.remote()` and passed by `AppRouter` to both Splash and Onboarding. `AppDependencies()` (tests) has none, so nothing is downloaded.
- Onboarding shows the images without loading spinners (`AppImage(showLoadingIndicator: false)`) and releases them from the image cache when it closes.
- Navigation happens once, only if Splash is still mounted and its route is still the current one.

## 11. Platform branding

- **Launcher icons:** generated from `assets/launcher_icon/movie_app_icon_source.png` by `tooling/generate_launcher_icons.ps1` (Windows PowerShell + `System.Drawing`): the Android legacy icons, the Android adaptive-icon foreground (`mipmap-anydpi-v26`, background colour in `values/ic_launcher_background.xml`) and every image of the iOS `AppIcon` catalog.
- **Native splash:** `flutter_native_splash` (dev dependency), configured in `pubspec.yaml`: black background with the logo, including Android 12+ (`values-v31`) and dark-mode resources, and the iOS `LaunchScreen.storyboard` / `LaunchImage` / `LaunchBackground`. Regenerate with `dart run flutter_native_splash:create`.
- **Display name:** "Movie App" on Android (`android:label`) and iOS (`CFBundleDisplayName`).

## 12. Known limitations

- Every movie API error shows the same message ("Could not load movies. Please try again.").
- At startup, Home's Action row and Browse both request Action page 1 (an accepted duplicate request).
- Streaming is not supported (the Watch button shows a message).
- Delete Account shows a notice and offers sign-out; it does not delete the account.
- Google Sign-In on Android works only with a signing certificate registered in the Firebase project.
- iOS: the bundle identifier is still `com.example.movie`, Google Sign-In has no URL scheme configured, the 1024×1024 App Store icon contains an alpha channel, and no iOS build has been verified.
