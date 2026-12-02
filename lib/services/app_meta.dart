/// 当前 APP 版本。CI 构建时用 `--dart-define=APP_VERSION=x.y.z` 从 pubspec 传入，
/// 本地直接跑没有 define 时用 defaultValue。
const String kAppVersion =
    String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');
