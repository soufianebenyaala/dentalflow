/// Values that change between environments. They are given at build time:
/// `flutter run --dart-define-from-file=config/dev.json`.
class AppConfig {
  const AppConfig({
    required this.environment,
    required this.supabaseUrl,
    required this.supabasePublishableKey,
  });

  factory AppConfig.fromEnvironment() => const AppConfig(
    environment: String.fromEnvironment('APP_ENV', defaultValue: 'development'),
    supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
    supabasePublishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
  );

  /// Where links in e-mails bring the person back.
  static const authRedirectUrl = 'tn.dentalflow.app://auth-callback';

  final String environment;
  final String supabaseUrl;
  final String supabasePublishableKey;

  bool get isProduction => environment == 'production';

  bool get isComplete =>
      supabaseUrl.startsWith('https://') && supabasePublishableKey.isNotEmpty;
}
