/// A key-value storage of the application that ISpect can browse.
///
/// Extend it and register the instance to let a tester see its keys.
abstract base class ISpectStorage {
  const ISpectStorage({
    required this.id,
    required this.name,
    this.hidesValues = false,
    this.allowsChanges = false,
  });

  /// Identifies the storage across rebuilds.
  final String id;

  /// The name shown to the tester.
  final String name;

  /// Whether the values are secret. ISpect then never calls [read] or [write].
  final bool hidesValues;

  /// Whether ISpect may call [write] and [delete].
  ///
  /// Passing the storage to `ISpectNetworkRules.restorePinned` also lets ISpect
  /// write the pinned rules key, whatever this says.
  final bool allowsChanges;

  /// The keys the storage holds.
  Future<List<String>> keys();

  /// The value of [key], or null when there is none.
  Future<Object?> read(String key);

  /// Saves [value] under [key].
  ///
  /// [value] has the type that [read] returned for this key.
  Future<void> write(String key, Object value);

  /// Removes [key].
  Future<void> delete(String key);
}
