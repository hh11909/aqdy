/// Temporary chat-feature copy of the offline JSON cache port from issue #190.
///
/// Issue #190 will land the real interface at
/// `lib/core/services/storage/json_cache.dart` and register it in DI. Until
/// then, the chat feature depends on this matching port so it can be built and
/// tested with a fake. Once #190 is merged, replace imports of this file with
/// the core interface and delete this file.
abstract interface class JsonCache {
  /// Opens the cache for the current signed-in user.
  ///
  /// Call this before the request whose answer will be saved. Returns null
  /// when nobody is signed in. After sign-out or a user change, an already
  /// returned [UserJsonCache] reads null and writes nothing.
  UserJsonCache? open();

  /// Clears every cached group for the current user.
  Future<void> clear();
}

/// One user's cached JSON documents, grouped by feature.
///
/// No method throws: a storage error behaves like "no saved copy".
abstract interface class UserJsonCache {
  /// Reads [name] from [group], or null when missing or unreadable.
  Future<Map<String, dynamic>?> read(String group, String name);

  /// Saves [json] as [name] in [group].
  Future<void> write(String group, String name, Map<String, dynamic> json);

  /// Deletes [group] and ignores later writes to it until restart.
  Future<void> deleteGroup(String group);
}
