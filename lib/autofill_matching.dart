String? _normalizedHost(String value) {
  final candidate = value.trim();
  if (candidate.isEmpty) return null;
  final uri = Uri.tryParse(
    candidate.contains('://') ? candidate : 'https://$candidate',
  );
  if (uri == null || uri.host.isEmpty) return null;
  return uri.host
      .toLowerCase()
      .replaceFirst(RegExp(r'^www\.'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

/// Exact host matching prevents credentials for example.com being offered to
/// example.com.attacker.test or an unrelated subdomain.
bool matchesVerifiedWebDomain(String savedWebsite, String verifiedDomain) {
  final savedHost = _normalizedHost(savedWebsite);
  final requestedHost = _normalizedHost(verifiedDomain);
  return savedHost != null &&
      requestedHost != null &&
      savedHost == requestedHost;
}

/// Native-app credentials are matched only to an exact Android package ID.
bool matchesTrustedAppPackage(String savedPackage, String trustedPackage) {
  final saved = savedPackage.trim();
  final requested = trustedPackage.trim();
  if (saved.isEmpty || requested.isEmpty) return false;
  final pattern = RegExp(r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$');
  return pattern.hasMatch(saved) &&
      pattern.hasMatch(requested) &&
      saved == requested;
}
