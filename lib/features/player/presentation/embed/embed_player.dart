export 'embed_player_stub.dart'
    if (dart.library.io) 'embed_player_mobile.dart'
    if (dart.library.html) 'embed_player_web.dart';
