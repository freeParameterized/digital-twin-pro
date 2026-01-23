/// Levenshtein distance algorithm for fuzzy search
class SearchUtils {
  /// Calculate Levenshtein distance between two strings
  /// Returns the minimum number of single-character edits needed
  static int levenshteinDistance(String s1, String s2) {
    if (s1.isEmpty) return s2.length;
    if (s2.isEmpty) return s1.length;

    final matrix = List.generate(
      s1.length + 1,
      (i) => List.generate(s2.length + 1, (j) => 0),
    );

    // Initialize first row and column
    for (int i = 0; i <= s1.length; i++) {
      matrix[i][0] = i;
    }
    for (int j = 0; j <= s2.length; j++) {
      matrix[0][j] = j;
    }

    // Fill the matrix
    for (int i = 1; i <= s1.length; i++) {
      for (int j = 1; j <= s2.length; j++) {
        final cost = s1[i - 1] == s2[j - 1] ? 0 : 1;
        matrix[i][j] = [
          matrix[i - 1][j] + 1, // deletion
          matrix[i][j - 1] + 1, // insertion
          matrix[i - 1][j - 1] + cost, // substitution
        ].reduce((a, b) => a < b ? a : b);
      }
    }

    return matrix[s1.length][s2.length];
  }

  /// Calculate similarity score (0.0 to 1.0, where 1.0 is identical)
  static double similarity(String s1, String s2) {
    if (s1.isEmpty && s2.isEmpty) return 1.0;
    if (s1.isEmpty || s2.isEmpty) return 0.0;

    final maxLen = s1.length > s2.length ? s1.length : s2.length;
    final distance = levenshteinDistance(s1.toLowerCase(), s2.toLowerCase());
    return 1.0 - (distance / maxLen);
  }

  /// Search for totes matching query (case-insensitive, fuzzy)
  /// Returns list of (tote, similarityScore) sorted by score descending
  static List<MapEntry<String, double>> searchTotes(
    List<Map<String, dynamic>> totes,
    String query,
    {double threshold = 0.3}
  ) {
    if (query.isEmpty) return [];

    final results = <MapEntry<String, double>>[];

    for (final tote in totes) {
      final contents = (tote['contents'] as String? ?? '').toLowerCase();
      final score = similarity(contents, query.toLowerCase());
      
      if (score >= threshold) {
        results.add(MapEntry(tote['id'] as String, score));
      }
    }

    // Sort by score descending
    results.sort((a, b) => b.value.compareTo(a.value));
    return results;
  }
}

