import 'package:aqdy/features/chat/data/datasources/json_cache.dart';

/// In-memory stand-in for the offline JSON cache port.
class FakeJsonCache implements JsonCache {
  /// When true, [open] returns null and already-opened handles become inert.
  bool signedOut = false;

  int openCalls = 0;
  int clearCalls = 0;

  /// group -> name -> JSON document.
  final Map<String, Map<String, Map<String, dynamic>>> groups = {};

  /// Groups deleted since the last restart; later writes are ignored.
  final Set<String> deletedGroups = {};

  /// Ordered log of cache operations, used to assert open-before-request.
  final List<String> events = [];

  @override
  UserJsonCache? open() {
    openCalls++;
    events.add('open');
    if (signedOut) return null;
    return _FakeUserJsonCache(this);
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    groups.clear();
    deletedGroups.clear();
  }

  /// Seeds a document directly, bypassing deleted-group protection.
  void seed(String group, String name, Map<String, dynamic> json) {
    groups.putIfAbsent(group, () => {})[name] = Map<String, dynamic>.from(json);
  }

  Map<String, dynamic>? raw(String group, String name) {
    final value = groups[group]?[name];
    return value == null ? null : Map<String, dynamic>.from(value);
  }
}

class _FakeUserJsonCache implements UserJsonCache {
  _FakeUserJsonCache(this._cache);

  final FakeJsonCache _cache;

  @override
  Future<Map<String, dynamic>?> read(String group, String name) async {
    _cache.events.add('read:$group/$name');
    if (_cache.signedOut || _cache.deletedGroups.contains(group)) return null;
    final value = _cache.groups[group]?[name];
    return value == null ? null : Map<String, dynamic>.from(value);
  }

  @override
  Future<void> write(
    String group,
    String name,
    Map<String, dynamic> json,
  ) async {
    _cache.events.add('write:$group/$name');
    if (_cache.signedOut || _cache.deletedGroups.contains(group)) return;
    _cache.groups.putIfAbsent(group, () => {})[name] =
        Map<String, dynamic>.from(json);
  }

  @override
  Future<void> deleteGroup(String group) async {
    _cache.events.add('delete:$group');
    _cache.groups.remove(group);
    _cache.deletedGroups.add(group);
  }
}
