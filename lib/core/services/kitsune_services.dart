import 'package:flutter/widgets.dart';

import '../../features/auth/data/auth_service.dart';
import '../../features/detail/data/comment_repository.dart';
import '../../features/library/data/library_repository.dart';
import 'kitsune_preferences.dart';

/// Holds the auth, library, comments, and preferences backends for the whole app.
class KitsuneServices {
  KitsuneServices({
    required this.auth,
    required this.library,
    CommentRepository? comments,
    KitsunePreferences? preferences,
  })  : comments = comments ?? DemoCommentRepository(),
        preferences = preferences ?? KitsunePreferences(auth: auth);

  final KitsuneAuth auth;
  final LibraryRepository library;
  final CommentRepository comments;
  final KitsunePreferences preferences;
}

class KitsuneScope extends InheritedWidget {
  const KitsuneScope({
    required this.services,
    required super.child,
    super.key,
  });

  final KitsuneServices services;

  static KitsuneServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<KitsuneScope>();
    assert(scope != null, 'KitsuneScope is missing above this widget.');
    return scope!.services;
  }

  static KitsuneServices? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KitsuneScope>()?.services;

  @override
  bool updateShouldNotify(KitsuneScope oldWidget) =>
      oldWidget.services != services;
}
