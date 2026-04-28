/// Validates user-input names that double as filesystem folder names.
///
/// Per plan D1, custom folder physical names are the literal user-typed
/// display name. We must reject any character that would produce an invalid
/// path on Android, iOS, or future cloud-synced filesystems.
class NameSanitizer {
  NameSanitizer._();

  /// Reserved on Windows (NTFS) and unsafe on POSIX path joins. Superset.
  static final RegExp _illegal = RegExp(r'[\\/:*?"<>|\x00-\x1F]');

  /// Returns null if valid, else a user-facing error message.
  static String? validateFolderName(String? raw) {
    final name = raw?.trim() ?? '';
    if (name.isEmpty) return 'Name cannot be empty.';
    if (name.length > 64) return 'Name must be 64 characters or fewer.';
    if (_illegal.hasMatch(name)) {
      return r'Name cannot contain \ / : * ? " < > | or control characters.';
    }
    if (name == '.' || name == '..') return 'Name cannot be "." or "..".';
    return null;
  }

  /// True when [name] is a legal folder name.
  static bool isValidFolderName(String? name) =>
      validateFolderName(name) == null;
}
