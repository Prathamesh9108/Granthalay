/// Shared query normalization and matching helpers for book and transaction search.
class SearchUtils {
  SearchUtils._();

  /// Matches [rawQuery] against a book code/index or ISBN, supporting `#` prefix and ignoring hyphens/spaces for ISBN.
  static bool matchesCodeOrIsbn(
    String rawQuery, {
    required String code,
    required String isbn,
  }) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return true;

    final strippedHash = query.startsWith('#') ? query.substring(1).trim() : query;
    if (strippedHash.isEmpty) return false;

    final compactQuery = strippedHash.replaceAll(RegExp(r'[\s-]+'), '');
    final normalizedIsbn = isbn.toLowerCase();
    final compactIsbn = normalizedIsbn.replaceAll(RegExp(r'[\s-]+'), '');

    return code.toLowerCase().contains(strippedHash) ||
        normalizedIsbn.contains(strippedHash) ||
        (compactQuery.isNotEmpty && compactIsbn.contains(compactQuery));
  }
}
