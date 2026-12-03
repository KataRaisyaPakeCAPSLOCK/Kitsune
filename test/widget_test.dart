import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kitsune/app/kitsune_app.dart';
import 'package:kitsune/core/config/supabase_config.dart';
import 'package:kitsune/core/services/kitsune_services.dart';
import 'package:kitsune/features/auth/data/auth_service.dart';
import 'package:kitsune/features/detail/data/comment_repository.dart';
import 'package:kitsune/features/detail/presentation/detail_screen.dart';
import 'package:kitsune/features/explore/data/anizen_api.dart';
import 'package:kitsune/features/explore/presentation/explore_screen.dart';
import 'package:kitsune/features/library/data/library_repository.dart';
import 'package:kitsune/features/library/presentation/library_screen.dart';
import 'package:kitsune/features/notification/presentation/notification_screen.dart';
import 'package:kitsune/features/player/presentation/player_screen.dart';
import 'package:kitsune/features/profile/presentation/profile_screen.dart';
import 'package:kitsune/features/profile/presentation/profile_settings_screen.dart';
import 'package:kitsune/features/schedule/presentation/schedule_screen.dart';

const _homeJson = '''
{"success":true,"results":{
  "spotlights":[{"id":"one-piece-odmau","title":"One Piece","poster":null,"tvInfo":{"showType":"TV","releaseDate":"1999","duration":"24 min","episodeInfo":{"sub":"1180","dub":"1162"}}}],
  "trending":[{"id":"bleach-yaa9n","title":"Bleach","poster":null}],
  "mostPopular":[{"id":"naruto-eybxz","title":"Naruto","poster":null,"adultContent":false,"tvInfo":{"showType":"TV","sub":"220","dub":"220"}}],
  "genres":["action","romance"]
}}''';

const _scheduleJson = '''
{"success":true,"date":"2026-12-02","results":[
  {"id":"ep-48","title":"Mofusand","releaseDate":"2026-12-02","time":"05:00","episode_no":48,"poster":null,"adultContent":0}
]}''';

const _detailJson = '''
{"success":true,"results":{
  "data":{
    "id":"naruto-eybxz",
    "title":"Naruto",
    "jname":"Naruto",
    "poster":null,
    "showType":"TV",
    "adultContent":0,
    "animeInfo":{
      "Overview":"A ninja story.",
      "Japanese":"Naruto",
      "Aired":"Oct 3, 2002 to Feb 8, 2007",
      "Premiered":"FALL 2002",
      "Duration":"23m min",
      "Status":"Finished Airing",
      "MAL Score":"7.89",
      "Genres":["Action","Adventure"],
      "Studios":["Studio Pierrot"],
      "Producers":["Aniplex"],
      "tvInfo":{"showType":"TV","duration":"23m min","quality":"HD","rating":"PG-13","sub":"220","dub":"220"}
    },
    "episodes":{
      "totalEpisodes":1,
      "episodes":[{
        "episode_no":1,
        "id":"abc",
        "malId":"20",
        "hasSub":true,
        "hasDub":true,
        "title":"Enter Naruto",
        "filler":false,
        "streams":{
          "sub":[{"server_name":"HD-1","server_id":"s1","embed":"https://api.anizen.tr/player/sub"}],
          "dub":[{"server_name":"HD-1","server_id":"s2","embed":"https://api.anizen.tr/player/dub"}]
        }
      }]
    },
    "recommended_data":[{"id":"one-piece-odmau","title":"One Piece","poster":null,"tvInfo":{"showType":"TV","sub":"1180"},"adultContent":false}]
  },
  "seasons":[{"id":"naruto-ova","data_number":0,"season":"OVA","title":"Naruto OVA","season_poster":null}]
}}''';

const _streamJson = '''
{"success":true,"results":{
  "streamingLink":{"server":"VidCloud-1","type":"sub","link":{"file":"https://api.anizen.tr/player/stream","type":"hls"}},
  "servers":[{"name":"VidCloud-1"}]
}}''';

const _randomJson = '''
{"success":true,"results":{"data":{
  "id":"berserk-1997-pzaxm",
  "title":"Berserk (1997)",
  "poster":null,
  "showType":"TV",
  "adultContent":0,
  "animeInfo":{"Genres":["Action","Adventure"],"MAL Score":"8.5"}
}}}''';

http.Response _json(String body) => http.Response(
      body,
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

AnizenApi _appApi() => AnizenApi(
      client: MockClient((request) async {
        switch (request.url.path) {
          case '/api/home':
            return _json(_homeJson);
          case '/api/schedule':
            return _json(_scheduleJson);
          case '/api/info':
            return _json(_detailJson);
          case '/api/stream':
            return _json(_streamJson);
          case '/api/random':
            return _json(_randomJson);
          default:
            return _json('{"success":true,"results":{"data":[]}}');
        }
      }),
    );

Widget _scoped(KitsuneServices services, Widget child) => KitsuneScope(
      services: services,
      child: MaterialApp(home: child),
    );

/// Production wiring uses Supabase; tests inject in-memory doubles explicitly.
KitsuneApp _testApp({AnizenApi? api}) => KitsuneApp(
      api: api ?? _appApi(),
      auth: DemoAuth(),
      library: DemoLibraryRepository(),
    );

Future<void> finishSplash(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 4200));
  await tester.pump(const Duration(milliseconds: 16));
}

Future<void> createDemoAccount(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('create-account-button')));
  await tester.pumpAndSettle();
  await tester.enterText(
      find.byKey(const ValueKey('username-field')), 'Raisya');
  await tester.enterText(
      find.byKey(const ValueKey('password-field')), 'password123');
  await tester.tap(find.byKey(const ValueKey('submit-auth-button')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('splash hands off to login and account creation opens home',
      (WidgetTester tester) async {
    await tester.pumpWidget(_testApp());
    expect(find.text('KITSUNE'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('KITSUNE'), findsOneWidget);
    await finishSplash(tester);
    expect(find.text('Masuk ke Kitsune'), findsOneWidget);
    await createDemoAccount(tester);
    expect(find.text('Konnichiwa,'), findsOneWidget);
    expect(find.text('Sedang Trending'), findsOneWidget);
    expect(find.text('Bleach'), findsOneWidget);
  });

  testWidgets('login validates username and password',
      (WidgetTester tester) async {
    await tester.pumpWidget(_testApp());
    await finishSplash(tester);
    expect(find.text('Masuk ke Kitsune'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('submit-auth-button')));
    await tester.pumpAndSettle();
    expect(find.text('Username wajib diisi'), findsOneWidget);
    expect(find.text('Password minimal 8 karakter'), findsOneWidget);
  });

  testWidgets('Kitsune home is gated by account creation',
      (WidgetTester tester) async {
    await tester.pumpWidget(_testApp());
    await finishSplash(tester);
    expect(find.text('Masuk ke Kitsune'), findsOneWidget);
    await createDemoAccount(tester);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Konnichiwa,'), findsOneWidget);
    expect(find.text('Sedang Trending'), findsOneWidget);
    expect(find.text('Populer'), findsOneWidget);
    expect(find.text('Lanjut Tontonan'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('continue-moonlit-blade')), findsOneWidget);
  });

  testWidgets('profile settings open a working video quality selector',
      (WidgetTester tester) async {
    await tester.pumpWidget(_testApp());
    await finishSplash(tester);
    await createDemoAccount(tester);
    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kualitas Video'));
    await tester.pumpAndSettle();

    expect(find.text('Kualitas Video'), findsOneWidget);
    expect(find.text('Otomatis'), findsOneWidget);
    expect(find.text('1080p'), findsOneWidget);
    await tester.tap(find.text('720p'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quality-720p')), findsOneWidget);
  });

  testWidgets('account settings confirm logout', (WidgetTester tester) async {
    var loggedOut = false;
    await tester.pumpWidget(MaterialApp(
      home: ProfileSettingsScreen(
        title: 'Pengaturan Akun',
        onLogout: () => loggedOut = true,
      ),
    ));
    final logoutButton = find.byKey(const ValueKey('logout-button'));
    await tester.ensureVisible(logoutButton);
    await tester.tap(logoutButton);
    await tester.pumpAndSettle();
    expect(loggedOut, isFalse);
    await tester.tap(find.text('Keluar').last);
    await tester.pumpAndSettle();
    expect(loggedOut, isTrue);
  });

  testWidgets('Explore shows anime from Anizen API response',
      (WidgetTester tester) async {
    final api = AnizenApi(
      client: MockClient((request) async => _json(
            '{"success":true,"results":{"data":[{"id":"one-piece-odmau","title":"One Piece","poster":"https://aniapi.anizen.tr/poster/one-piece-odmau.jpg","adultContent":false,"tvInfo":{"showType":"TV","sub":"1180"}}]}}',
          )),
    );
    await tester.pumpWidget(MaterialApp(home: ExploreScreen(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('One Piece'), findsOneWidget);
    expect(find.byKey(const ValueKey('anime-one-piece-odmau')), findsOneWidget);
    expect(find.text('TV • Sub 1180'), findsOneWidget);
  });

  testWidgets('Anizen API decodes safe anime search results',
      (WidgetTester tester) async {
    final items = AnizenApi.decodeListResponse(
      '{"success":true,"results":{"data":[{"id":"one-piece-odmau","title":"One Piece","poster":"https://aniapi.anizen.tr/poster/one-piece-odmau.jpg","tvInfo":{"showType":"TV","sub":"1180"}},{"id":"adult-title","title":"Adult title","adultContent":true}]}}',
    );
    expect(items, hasLength(1));
    expect(items.single.id, 'one-piece-odmau');
    expect(items.single.title, 'One Piece');
    expect(items.single.type, 'TV');
    expect(items.single.subCount, '1180');
  });

  test('Anizen API rewrites the dead poster host to the live image host', () {
    final item = AnimeItem.fromJson(const {
      'id': 'black-clover-season-2',
      'title': 'Black Clover Season 2',
      'poster': 'https://aniapi.anizen.tr/poster/black-clover-season-2.jpg',
    });
    expect(
        item.poster, 'https://api.anizen.tr/poster/black-clover-season-2.jpg');
  });

  test('Anizen API parses detail, episodes, streams, and recommendations',
      () async {
    final api = _appApi();
    final detail = await api.info('naruto-eybxz');

    expect(detail.anime.title, 'Naruto');
    expect(detail.anime.type, 'TV');
    expect(detail.anime.score, '7.89');
    expect(detail.anime.genres, contains('Action'));
    expect(detail.totalEpisodes, 1);
    expect(detail.episodes, hasLength(1));

    final episode = detail.episodes.single;
    expect(episode.displayTitle, 'Enter Naruto');
    expect(episode.hasSub, isTrue);
    expect(episode.hasDub, isTrue);
    expect(episode.streams['sub']!.single.embed,
        'https://api.anizen.tr/player/sub');
    expect(detail.recommended.single.title, 'One Piece');
    expect(detail.seasons.single.season, 'OVA');
    api.close();
  });

  test('Anizen API requests a schedule for the selected date', () async {
    String? requestedDate;
    final api = AnizenApi(
      client: MockClient((request) async {
        requestedDate = request.url.queryParameters['date'];
        return _json(_scheduleJson);
      }),
    );
    final items = await api.schedule(date: '2026-12-01');
    expect(requestedDate, '2026-12-01');
    expect(items.single.title, 'Mofusand');
    expect(items.single.episode, 48);
    api.close();
  });

  test('Anizen API resolves an episode stream server', () async {
    final api = AnizenApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/stream');
        expect(request.url.queryParameters['id'], 'naruto-eybxz?ep=1');
        expect(request.url.queryParameters['type'], 'sub');
        return _json(_streamJson);
      }),
    );
    final server = await api.stream('naruto-eybxz', 1);
    expect(server?.name, 'VidCloud-1');
    expect(server?.embed, 'https://api.anizen.tr/player/stream');
    api.close();
  });

  testWidgets('detail screen renders live anime metadata',
      (WidgetTester tester) async {
    final api = _appApi();
    await tester.pumpWidget(MaterialApp(
      home: DetailScreen(
        anime: const AnimeItem(id: 'naruto-eybxz', title: 'Naruto'),
        api: api,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Naruto'), findsOneWidget);
    expect(find.text('A ninja story.'), findsOneWidget);
    expect(find.text('Action'), findsOneWidget);
    expect(find.text('Tonton Eps 1'), findsOneWidget);
    expect(find.text('Enter Naruto'), findsOneWidget);
    expect(find.text('Rekomendasi'), findsOneWidget);
    expect(find.text('One Piece'), findsOneWidget);
    api.close();
  });

  testWidgets('profile settings screen can be opened directly',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: ProfileSettingsScreen(title: 'Notifikasi'),
    ));
    expect(find.text('Pilih kabar yang ingin kamu terima.'), findsOneWidget);
    expect(find.byKey(const ValueKey('notification-anime')), findsOneWidget);
    final animeSwitch = find.byKey(const ValueKey('notification-anime'));
    expect(tester.widget<SwitchListTile>(animeSwitch).value, isTrue);
    await tester.tap(animeSwitch);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(animeSwitch).value, isFalse);
  });

  testWidgets('player explains when the API has no stream for an episode',
      (WidgetTester tester) async {
    final api = AnizenApi(
      client: MockClient((request) async =>
          _json('{"success":false,"message":"Stream tidak tersedia."}')),
    );
    const detail = AnimeDetail(
      anime: AnimeItem(id: 'naruto-eybxz', title: 'Naruto'),
      episodes: [
        AnimeEpisode(
          episodeNumber: 1,
          id: 'abc',
          title: 'Enter Naruto',
          hasSub: true,
        ),
      ],
      totalEpisodes: 1,
    );
    await tester.pumpWidget(MaterialApp(
      home: PlayerScreen(
        detail: detail,
        episode: detail.episodes.single,
        api: api,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Stream tidak tersedia.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    api.close();
  });

  testWidgets('library tabs show favorites, history, and downloads',
      (WidgetTester tester) async {
    await tester.pumpWidget(_testApp());
    await finishSplash(tester);
    await createDemoAccount(tester);

    await tester.tap(find.text('Koleksi').last);
    await tester.pumpAndSettle();
    expect(find.text('Anime Favorit'), findsOneWidget);
    expect(find.text('Berserk (1997)'), findsOneWidget);
    expect(find.byKey(const ValueKey('random-favorite-berserk-1997-pzaxm')),
        findsOneWidget);

    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Tontonan'), findsOneWidget);
    expect(find.text('Moonlit Blade'), findsOneWidget);

    await tester.tap(find.text('Unduhan'));
    await tester.pumpAndSettle();
    expect(find.text('Penyimpanan Unduhan'), findsOneWidget);
    expect(find.text('0.0 GB / 8 GB'), findsOneWidget);
    expect(find.text('Belum ada unduhan'), findsOneWidget);
    expect(
        find.textContaining('hanya menyediakan pemutar embed'), findsOneWidget);
  });

  testWidgets('app shows setup instructions without Supabase credentials',
      (WidgetTester tester) async {
    await tester.pumpWidget(const KitsuneApp());
    expect(find.byKey(const ValueKey('missing-config-screen')), findsOneWidget);
    expect(find.text('Supabase belum dikonfigurasi'), findsOneWidget);
  });

  test('Supabase username mapping uses an internal email', () {
    expect(SupabaseConfig.emailFor(' Raisya '), 'raisya@kitsune.app');
    expect(SupabaseConfig.usernameFromEmail('raisya@kitsune.app'), 'raisya');
    expect(SupabaseConfig.usernameFromEmail('other@example.com'),
        'other@example.com');
  });

  test('demo auth signs up, signs out, and signs back in', () async {
    final auth = DemoAuth();
    await expectLater(
      auth.signIn('Raisya', 'password123'),
      throwsA(isA<KitsuneAuthException>()),
    );

    final created = await auth.signUp('Raisya', 'password123');
    expect(created.username, 'Raisya');
    expect(auth.currentUser?.id, created.id);

    await auth.signOut();
    expect(auth.currentUser, isNull);

    await expectLater(
      auth.signIn('Raisya', 'wrong-password'),
      throwsA(isA<KitsuneAuthException>()),
    );
    final signedIn = await auth.signIn('raisya', 'password123');
    expect(signedIn.id, created.id);
  });

  test('demo library stores favorites and watch history', () async {
    final library = DemoLibraryRepository(seedHistory: false);
    expect(await library.loadFavorites(), isEmpty);

    await library.addFavorite(
      const AnimeItem(id: 'one-piece', title: 'One Piece', genres: ['Action']),
    );
    expect(await library.isFavorite('one-piece'), isTrue);
    expect((await library.loadFavorites()).single.title, 'One Piece');

    await library.recordWatch(
      anime: const AnimeItem(id: 'one-piece', title: 'One Piece'),
      episodeNumber: 3,
      episodeTitle: 'Episode 3',
    );
    final history = await library.loadHistory();
    expect(history.single.episodeNumber, 3);
    expect(history.single.title, 'One Piece');

    await library.removeFavorite('one-piece');
    await library.removeHistory('one-piece');
    expect(await library.isFavorite('one-piece'), isFalse);
    expect(await library.loadHistory(), isEmpty);
  });

  testWidgets('detail bookmark saves and removes a Supabase favorite',
      (WidgetTester tester) async {
    final api = _appApi();
    final library = DemoLibraryRepository(seedHistory: false);
    final services = KitsuneServices(auth: DemoAuth(), library: library);

    await tester.pumpWidget(_scoped(
      services,
      DetailScreen(
        anime: const AnimeItem(id: 'naruto-eybxz', title: 'Naruto'),
        api: api,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.bookmark_border_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.bookmark_border_rounded));
    await tester.pumpAndSettle();

    expect(await library.isFavorite('naruto-eybxz'), isTrue);
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bookmark_rounded));
    await tester.pumpAndSettle();
    expect(await library.isFavorite('naruto-eybxz'), isFalse);
    api.close();
  });

  testWidgets('library shows saved favorites and can remove them',
      (WidgetTester tester) async {
    final api = _appApi();
    final library = DemoLibraryRepository(seedHistory: false);
    await library.addFavorite(
      const AnimeItem(
        id: 'one-piece',
        title: 'One Piece',
        type: 'TV',
        score: '9.0',
      ),
    );
    final services = KitsuneServices(auth: DemoAuth(), library: library);

    await tester.pumpWidget(_scoped(services, LibraryScreen(api: api)));
    await tester.pumpAndSettle();

    expect(find.text('Anime Favorit'), findsOneWidget);
    expect(find.byKey(const ValueKey('favorite-one-piece')), findsOneWidget);
    expect(find.text('One Piece'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bookmark_rounded).first);
    await tester.pumpAndSettle();
    expect(await library.loadFavorites(), isEmpty);
    api.close();
  });

  testWidgets('opening the player records watch history',
      (WidgetTester tester) async {
    final library = DemoLibraryRepository(seedHistory: false);
    final services = KitsuneServices(auth: DemoAuth(), library: library);
    final api = AnizenApi(
      client: MockClient((request) async =>
          _json('{"success":false,"message":"Stream tidak tersedia."}')),
    );
    const detail = AnimeDetail(
      anime: AnimeItem(id: 'naruto-eybxz', title: 'Naruto'),
      episodes: [
        AnimeEpisode(
          episodeNumber: 1,
          id: 'abc',
          title: 'Enter Naruto',
          hasSub: true,
        ),
      ],
      totalEpisodes: 1,
    );

    await tester.pumpWidget(_scoped(
      services,
      PlayerScreen(
        detail: detail,
        episode: detail.episodes.single,
        api: api,
      ),
    ));
    await tester.pumpAndSettle();

    final history = await library.loadHistory();
    expect(history.single.animeId, 'naruto-eybxz');
    expect(history.single.episodeNumber, 1);
    expect(history.single.subtitle, contains('Enter Naruto'));
    api.close();
  });

  testWidgets('profile stats start at zero for a new account',
      (WidgetTester tester) async {
    final library = DemoLibraryRepository(seedHistory: false);
    final services = KitsuneServices(auth: DemoAuth(), library: library);

    await tester.pumpWidget(
      _scoped(services, const ProfileScreen(username: 'baru')),
    );
    await tester.pumpAndSettle();

    String stat(String key) =>
        tester.widget<Text>(find.byKey(ValueKey(key))).data!;
    expect(stat('profile-stat-watched'), '0');
    expect(stat('profile-stat-favorites'), '0');
    expect(stat('profile-stat-time'), '0 j');
  });

  testWidgets('profile stats follow the account favorites and history',
      (WidgetTester tester) async {
    final library = DemoLibraryRepository(seedHistory: false);
    final services = KitsuneServices(auth: DemoAuth(), library: library);

    await tester.pumpWidget(
      _scoped(services, const ProfileScreen(username: 'raisa')),
    );
    await tester.pumpAndSettle();

    await library.addFavorite(
      const AnimeItem(id: 'naruto-eybxz', title: 'Naruto'),
    );
    await library.recordWatch(
      anime: const AnimeItem(id: 'naruto-eybxz', title: 'Naruto'),
      episodeNumber: 6,
      episodeTitle: 'Episode 6',
    );

    await tester.pumpWidget(
      _scoped(services, const ProfileScreen(username: 'raisa', reloadToken: 1)),
    );
    await tester.pumpAndSettle();

    String stat(String key) =>
        tester.widget<Text>(find.byKey(ValueKey(key))).data!;
    expect(stat('profile-stat-watched'), '1');
    expect(stat('profile-stat-favorites'), '1');
    expect(stat('profile-stat-time'), '2,4 j');
  });

  testWidgets('new account is Free and can activate the Pro trial',
      (WidgetTester tester) async {
    final auth = DemoAuth();
    final user = await auth.signUp('Raisya', 'password123');
    final services = KitsuneServices(
      auth: auth,
      library: DemoLibraryRepository(seedHistory: false),
    );

    await tester.pumpWidget(
      _scoped(services, ProfileScreen(user: user, username: user.username)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Paket Free'), findsOneWidget);
    expect(find.text('Kitsune Pro'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('trial-button')));
    await tester.pumpAndSettle();
    expect(find.text('Aktifkan Kitsune Pro?'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('confirm-trial-button')));
    await tester.pumpAndSettle();
    expect(find.text('Kitsune Pro'), findsOneWidget);
    expect(find.text('Paket Free'), findsNothing);
    expect(find.byKey(const ValueKey('pro-active-card')), findsOneWidget);
    expect(auth.currentUser?.isPro, isTrue);

    await tester.tap(find.text('Kelola langganan'));
    await tester.pumpAndSettle();
    expect(find.text('Kitsune Pro'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('premium-plan-action')));
    await tester.pumpAndSettle();
    expect(find.text('Mulai uji coba Pro 7 hari'), findsOneWidget);
    expect(auth.currentUser?.isPro, isFalse);
  });

  testWidgets('account settings use and persist the real username',
      (WidgetTester tester) async {
    final auth = DemoAuth();
    final library = DemoLibraryRepository(seedHistory: false);
    final user = await auth.signUp('Raisya', 'password123');
    final services = KitsuneServices(auth: auth, library: library);

    await tester.pumpWidget(
      _scoped(
        services,
        ProfileSettingsScreen(
          title: 'Pengaturan Akun',
          displayName: user.name,
          onDisplayNameChanged: (name) => auth.updateDisplayName(name),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Raisya Surya'), findsNothing);
    expect(find.text('Raisya'), findsOneWidget);

    await tester.tap(find.text('Nama tampilan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Raisya S.');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Raisya S.'), findsOneWidget);
    expect(auth.currentUser?.name, 'Raisya S.');

    await tester.pumpWidget(
      _scoped(
        KitsuneServices(auth: auth, library: library),
        ProfileScreen(
          user: auth.currentUser,
          username: auth.currentUser?.username ?? '',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Raisya S.'), findsOneWidget);
  });

  testWidgets('history row opens the player at the watched episode',
      (WidgetTester tester) async {
    const historyDetail = '''
{"success":true,"results":{"data":{
  "id":"moonlit-blade",
  "title":"Moonlit Blade",
  "episodes":{"totalEpisodes":12,"episodes":[
    {"episode_no":12,"id":"e12","title":"Final","hasSub":true,"streams":{}}
  ]},
  "recommended_data":[]
},"seasons":[]}}''';
    final api = AnizenApi(
      client: MockClient((request) async {
        if (request.url.path == '/api/info') return _json(historyDetail);
        return _json('{"success":false,"message":"Stream tidak tersedia."}');
      }),
    );

    await tester.pumpWidget(_testApp(api: api));
    await finishSplash(tester);
    await createDemoAccount(tester);

    await tester.tap(find.text('Koleksi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('history-moonlit-blade'));
    expect(row, findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(find.byType(PlayerScreen), findsOneWidget);
    expect(find.text('Moonlit Blade'), findsWidgets);
    api.close();
  });

  testWidgets(
      'schedule reminder persists to notification screen and opens id directly',
      (WidgetTester tester) async {
    var searchCalled = false;
    final api = AnizenApi(
      client: MockClient((request) async {
        if (request.url.path == '/api/schedule') return _json(_scheduleJson);
        if (request.url.path == '/api/info') return _json(_detailJson);
        if (request.url.path == '/api/search') searchCalled = true;
        return _json('{"success":true,"results":{"data":[]}}');
      }),
    );
    final services = KitsuneServices(
      auth: DemoAuth(),
      library: DemoLibraryRepository(seedHistory: false),
    );

    await tester.pumpWidget(_scoped(services, ScheduleScreen(api: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Pasang pengingat'));
    await tester.pumpAndSettle();
    expect(services.preferences.reminders, hasLength(1));

    await tester.tap(find.text('Mofusand'));
    await tester.pumpAndSettle();
    expect(searchCalled, isFalse);
    expect(find.byType(DetailScreen), findsOneWidget);

    await tester.pumpWidget(
      KitsuneScope(
        services: services,
        child: const MaterialApp(
          key: ValueKey('notif-app'),
          home: NotificationScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mofusand'), findsOneWidget);
    expect(find.textContaining('Episode 48'), findsOneWidget);
    api.close();
  });

  testWidgets(
      'profile settings persist preferences and open downloads tab in shell',
      (WidgetTester tester) async {
    await tester.pumpWidget(_testApp());
    await finishSplash(tester);
    await createDemoAccount(tester);

    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kualitas Video'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1080p'));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.drag(
        find.byType(CustomScrollView).last, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unduhan & Penyimpanan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kelola berkas unduhan'));
    await tester.pumpAndSettle();

    expect(find.text('Penyimpanan Unduhan'), findsOneWidget);
    expect(find.text('Belum ada unduhan'), findsOneWidget);

    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kualitas Video'));
    await tester.pumpAndSettle();
    final tile1080 = tester.widget<ListTile>(
      find.byKey(const ValueKey('quality-1080p')),
    );
    expect((tile1080.leading as Icon).icon, Icons.radio_button_checked);
  });

  testWidgets('explore filter sheet queries /api/filter',
      (WidgetTester tester) async {
    Uri? lastUri;
    final api = AnizenApi(
      client: MockClient((request) async {
        lastUri = request.url;
        return _json('{"success":true,"results":{"data":[]}}');
      }),
    );
    await tester.pumpWidget(MaterialApp(home: ExploreScreen(api: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('explore-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Movie'));
    await tester.tap(find.text('Terapkan'));
    await tester.pumpAndSettle();

    expect(lastUri?.path, '/api/filter');
    expect(lastUri?.queryParameters['type'], 'movie');
    api.close();
  });

  test('demo comment repository validates, stores, and deletes comments',
      () async {
    final repo = DemoCommentRepository();
    expect(await repo.loadComments('naruto-eybxz'), isEmpty);

    await expectLater(
      repo.addComment(
        animeId: 'naruto-eybxz',
        body: '   ',
        username: 'Raisya',
      ),
      throwsA(isA<CommentException>()),
    );

    final added = await repo.addComment(
      animeId: 'naruto-eybxz',
      body: 'Episode pembukanya seru!',
      username: 'Raisya',
      userId: 'u1',
    );
    expect((await repo.loadComments('naruto-eybxz')).single.body,
        'Episode pembukanya seru!');

    await repo.deleteComment(added.id);
    expect(await repo.loadComments('naruto-eybxz'), isEmpty);
  });

  testWidgets('detail screen posts and deletes comments in Komentar tab',
      (WidgetTester tester) async {
    final api = _appApi();
    final auth = DemoAuth();
    await auth.signUp('Raisya', 'password123');
    final comments = DemoCommentRepository();
    final services = KitsuneServices(
      auth: auth,
      library: DemoLibraryRepository(seedHistory: false),
      comments: comments,
    );

    await tester.pumpWidget(_scoped(
      services,
      DetailScreen(
        anime: const AnimeItem(id: 'naruto-eybxz', title: 'Naruto'),
        api: api,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -450));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Komentar'));
    await tester.pumpAndSettle();

    expect(
        find.text('Belum ada komentar. Jadilah yang pertama!'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('comment-input')),
      'Anime favorit sepanjang masa!',
    );
    await tester.tap(find.byKey(const ValueKey('comment-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Anime favorit sepanjang masa!'), findsOneWidget);
    expect(find.text('Raisya'), findsOneWidget);
    expect(find.text('Komentar (1)'), findsOneWidget);

    final stored = await comments.loadComments('naruto-eybxz');
    expect(stored, hasLength(1));

    await tester
        .tap(find.byKey(ValueKey('delete-comment-${stored.single.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Anime favorit sepanjang masa!'), findsNothing);
    expect(await comments.loadComments('naruto-eybxz'), isEmpty);
    api.close();
  });
}
