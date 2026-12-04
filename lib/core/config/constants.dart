// Build-time settings. Override with `--dart-define`, for example:
//
//   flutter run --dart-define=APP_MODE=live \
//     --dart-define=API_BASE_URL=http://127.0.0.1:5099/api/v1 \
//     --dart-define=FIREBASE_EMULATOR=127.0.0.1:9099

/// Live mode only; includes `/api/v1`. It never defaults to a production server.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://api-testing.mygoldonline.tech/api/v1',
);

/// "host:port" of a local Firebase Auth emulator. Empty uses the real project.
const firebaseEmulator = String.fromEnvironment('FIREBASE_EMULATOR');

/// Code the local Auth emulator accepts. Real SMS codes are unchanged.
const localEmulatorOtp = '123456';

/// Local Firebase project used with the Auth emulator.
const firebaseProjectId = 'demo-mgo-merchant';
