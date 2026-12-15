/// String constants used as keys in the structured log `additionalData` map.
///
/// Using constants instead of inline strings prevents typos and enables
/// rename-safe refactoring across the package.
abstract final class DbLogKeys {
  static const statement = 'statement';
  static const statementDigest = 'statementDigest';
  static const table = 'table';
  static const key = 'key';
  static const args = 'args';
  static const namedArgs = 'namedArgs';
  static const affected = 'affected';
  static const items = 'items';
  static const sizeBytes = 'sizeBytes';
  static const cacheHit = 'cacheHit';
  static const value = 'value';
  static const userMeta = 'userMeta';
  static const dbError = 'dbError';
}

/// Log key values used to categorize DB log entries.
abstract final class DbLogCategory {
  static const error = 'db-error';
  static const query = 'db-query';
  static const result = 'db-result';
}

/// Default source fallback for [dbStart]/[dbEnd].
const dbDefaultSource = 'custom';

/// Default operation fallback for [dbStart]/[dbEnd].
const dbDefaultOperation = 'custom';

/// Human-readable labels for [buildMessage] output.
abstract final class DbMessageLabels {
  static const keyPrefix = 'Key: ';
  static const valuePrefix = 'Value: ';
  static const itemsPrefix = 'Items: ';
  static const affectedPrefix = 'Affected: ';
  static const sizePrefix = 'Size: ';
  static const durationSuffix = 'ms';
  static const durationPrefix = 'Duration: ';
  static const successPrefix = 'Success: ';
  static const cacheHit = 'Cache: HIT';
  static const cacheMiss = 'Cache: MISS';
}
