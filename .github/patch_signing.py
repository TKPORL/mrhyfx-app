"""CI 专用：把 Flutter 生成的 Android 模板从 debug 签名换成正式签名。

android/ 目录由 `flutter create` 现场生成，所以每次构建都要重新打补丁。
keystore 由 build.yml 解码到 android/release.jks，密码走环境变量。
"""
import os
import sys

f = 'android/app/build.gradle.kts'
if not os.path.exists(f):
    print('缺少 ' + f)
    sys.exit(1)

s = open(f, encoding='utf-8').read()

if 'create("release")' not in s:
    block = '''signingConfigs {
        create("release") {
            storeFile = file("../release.jks")
            storePassword = System.getenv("KEYSTORE_PASSWORD")
            keyAlias = System.getenv("KEY_ALIAS")
            keyPassword = System.getenv("KEY_PASSWORD")
        }
    }

    '''
    # 插到 buildTypes 前：它一定在 android {} 内，避免插到文件顶部导致作用域不对
    s = s.replace('buildTypes {', block + 'buildTypes {', 1)

s = s.replace(
    'signingConfig = signingConfigs.getByName("debug")',
    'signingConfig = signingConfigs.getByName("release")',
)

open(f, 'w', encoding='utf-8').write(s)
print('signing patched')
