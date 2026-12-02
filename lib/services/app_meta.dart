/// 当前 APP 版本。CI 构建时用 `--dart-define=APP_VERSION=x.y.z` 从 pubspec 传入，
/// 本地直接跑没有 define 时用 defaultValue。
const String kAppVersion =
    String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

/// 整数版本号（对应 pubspec 的 `+N`），强更比较只用它
const int kAppVersionCode =
    int.fromEnvironment('APP_VERSION_CODE', defaultValue: 1);
