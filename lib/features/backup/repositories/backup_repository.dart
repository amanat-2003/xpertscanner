import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/config/app_config.dart';

class BackupRepository {
  late final GoogleSignIn _googleSignIn;

  BackupRepository() {
    final scope = AppConfig.gdBackupScope == GDriveScope.appData
        ? 'https://www.googleapis.com/auth/drive.appdata'
        : 'https://www.googleapis.com/auth/drive.file';

    _googleSignIn = GoogleSignIn(
      serverClientId: AppConfig.googleWebClientId,
      scopes: [scope],
    );
  }

  Future<GoogleSignInAccount?> signIn() async {
    return await _googleSignIn.signIn();
  }

  Future<GoogleSignInAccount?> signInSilently() async {
    return await _googleSignIn.signInSilently();
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
  }
  
  /// Helper to get the current account directly if needed
  GoogleSignInAccount? get currentAccount => _googleSignIn.currentUser;
}
