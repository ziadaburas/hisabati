# توثيق مشكلة بناء Release APK على Termux وحلها

## 1. تفاصيل المشكلة والخطأ

عند تنفيذ الأمر:

```bash
flutter build apk --release -v
```

على بيئة **Termux** (معمارية الجهاز `aarch64` / `linux-arm64`) باستخدام حزمة `flutter` (`3.24.1` من مشروع `mumumusuc/termux-flutter`)، فشل البناء في مهمة Gradle `:app:compileFlutterBuildRelease` مع الأخطاء التالية:

```text
Target android_aot_release_android-arm failed: ProcessException: Failed to find "/data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-arm-release/linux-arm64/gen_snapshot" in the search path.
Target android_aot_release_android-arm64 failed: ProcessException: Failed to find "/data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-arm64-release/linux-arm64/gen_snapshot" in the search path.
Target android_aot_release_android-x64 failed: ProcessException: Failed to find "/data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-x64-release/linux-arm64/gen_snapshot" in the search path.

> Task :app:compileFlutterBuildRelease FAILED
FAILURE: Build failed with an exception.
* What went wrong:
Execution failed for task ':app:compileFlutterBuildRelease'.
> Process 'command '/data/data/com.termux/files/usr/opt/flutter/bin/flutter'' finished with non-zero exit value 1
```

### السبب الجذري للمشكلة

1. عند بناء نسخة **Release**، يقوم Flutter بترجمة كود Dart بوضع **AOT (Ahead-Of-Time)** لكل معمارية أندرويد (`armeabi-v7a`, `arm64-v8a`, `x86_64`) عبر الأداة `gen_snapshot`.
2. لأن النظام يعمل على معمارية `aarch64`، يبحث Flutter تلقائياً عن `gen_snapshot` داخل المجلد الفرعي `linux-arm64/` تحت كل هدف من أهداف محرك أندرويد:
   - `.../engine/android-arm-release/linux-arm64/gen_snapshot`
   - `.../engine/android-arm64-release/linux-arm64/gen_snapshot`
   - `.../engine/android-x64-release/linux-arm64/gen_snapshot`
3. لكن حزم محرك Flutter الرسمية من Google لا توفر سوى نسخ `linux-x64` من `gen_snapshot` لأهداف الأندرويد، وهي كانت موجودة فعلياً على الجهاز في المسارات:
   - `.../engine/android-arm-release/linux-x64/gen_snapshot`
   - `.../engine/android-arm64-release/linux-x64/gen_snapshot`
   - `.../engine/android-x64-release/linux-x64/gen_snapshot`
4. وبفحص المكتبات التي تعتمد عليها هذه الملفات عبر `readelf -d`، تبيّن أنها تعتمد فقط على مكتبات `glibc` القياسية (`libc.so.6`, `libm.so.6`, `libpthread.so.0`, `libdl.so.2`, `ld-linux-x86-64.so.2`).

### لماذا لم نستخدم `linux-arm64/gen_snapshot` الموجود في الكاش مباشرةً؟

الملف `.../engine/linux-arm64/gen_snapshot` المرفق مع حزمة Termux Flutter مبني بوضع غير Product (ولمعمارية `linux-arm64` فقط). استخدامه لإنتاج APK بصيغة Release يؤدي إلى انهيار التطبيق عند تشغيله على الهاتف بالخطأ:

```text
Error while initializing the Dart VM: Flag dedup_instructions is false in snapshot, but dedup_instructions is always true in product mode
```

لذلك الحل السليم هو تشغيل ملفات `linux-x64/gen_snapshot` الرسمية المطابقة تماماً لإصدار Flutter (`3.24.1` / محرك `c9b9d5780da342eb3f0f5e439a7db06f7d112575`) وبوضع Product الرسمي عبر المحاكي **`box64-glibc`**.

---

## 2. خطوات الحل كاملة

### الخطوة 1: تشخيص الكاش وفحص ملفات `gen_snapshot`

تم التحقق من الملفات الموجودة داخل كاش محرك Flutter وفحص معماريتها واعتمادياتها:

- وجود ملفات `gen_snapshot` الرسمية لـ `linux-x64` داخل مجلدات `android-*-release` و `android-*-profile`.
- توفر مستودع `glibc-repo` في Termux وحزمة `box64-glibc`.

### الخطوة 2: تثبيت حزمة `box64-glibc`

تم تثبيت `box64-glibc` لتشغيل ملفات `x86_64` المعتمدة على `glibc` مباشرة على معمارية `aarch64` بأداء عالٍ (Dynarec) دون الحاجة لـ rootfs خارجي.

### الخطوة 3: إنشاء سكربتات Wrapper داخل مجلدات `linux-arm64`

تم إنشاء سكربت تنفيذي باسم `gen_snapshot` داخل المجلد `linux-arm64/` لكل من الأهداف الستة:
- `android-arm-release`
- `android-arm64-release`
- `android-x64-release`
- `android-arm-profile`
- `android-arm64-profile`
- `android-x64-profile`

محتوى كل سكربت wrapper:

```sh
#!/data/data/com.termux/files/usr/bin/sh
unset LD_PRELOAD
export BOX64_NOBANNER=1
export BOX64_LOG=0
exec /data/data/com.termux/files/usr/glibc/bin/box64 "/data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/<TARGET>/linux-x64/gen_snapshot" "$@"
```

**نقاط مهمة في السكربت:**
- استخدام `#!/data/data/com.termux/files/usr/bin/sh` بالمسار المطلق لضمان العمل حتى لو لم يكن `termux-exec` مفعّلاً.
- إضافة `unset LD_PRELOAD` لمنع تعارض مكتبة Termux Bionic (`libtermux-exec-ld-preload.so`) مع `box64` المبني على `glibc`.
- ضبط `BOX64_NOBANNER=1` و `BOX64_LOG=0` لإخفاء رسائل box64 حتى لا تتداخل مع مخرجات أداة Flutter.

### الخطوة 4: اختبار الـ Wrappers

تم اختبار تشغيل `gen_snapshot --version` مع تفعيل `LD_PRELOAD` للتأكد من نجاح التشغيل ونظافة المخرجات لجميع المعماريات الثلاث:
- `android-arm-release`: `Dart SDK version: 3.5.1 (stable) ... on "linux_arm"`
- `android-arm64-release`: `Dart SDK version: 3.5.1 (stable) ... on "linux_simarm64"`
- `android-x64-release`: `Dart SDK version: 3.5.1 (stable) ... on "linux_x64"`

### الخطوة 5: إعادة تشغيل بناء Release APK

تم تشغيل `flutter build apk --release -v` بنجاح في مرحلة `:app:compileFlutterBuildRelease` (انتهت مرحلة `flutter assemble` وبناء ملفات `app.so` لجميع المعماريات بنجاح خلال ~14.7 ثانية).

---

## 3. جميع الأوامر المستخدمة

### أ) أوامر التشخيص والفحص

```bash
# فحص موقع flutter وإعدادات البيئة
which flutter
head -n 5 $(which flutter)
which env
ls -la /data/data/com.termux/files/usr/opt/flutter/bin/

# فحص مجلد محرك Flutter والبحث عن ملفات gen_snapshot
ls -la /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/
find /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/ -maxdepth 3 -name "gen_snapshot*" -ls
ls -la /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-*-release/

# فحص نوع الملفات ومعماريتها وإصدار Flutter والمحرك
file /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/linux-arm64/gen_snapshot \
     /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-arm64-release/linux-x64/gen_snapshot \
     /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-arm-release/linux-x64/gen_snapshot \
     /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-x64-release/linux-x64/gen_snapshot
cat /data/data/com.termux/files/usr/opt/flutter/version
cat /data/data/com.termux/files/usr/opt/flutter/bin/internal/engine.version

# فحص حزمة flutter المثبتة
dpkg -s flutter

# فحص المكتبات الديناميكية المطلوبة لملفات gen_snapshot (x86_64)
readelf -d /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-arm64-release/linux-x64/gen_snapshot | grep -E "NEEDED|RPATH|RUNPATH"
readelf -d /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-arm-release/linux-x64/gen_snapshot | grep NEEDED
readelf -d /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-x64-release/linux-x64/gen_snapshot | grep NEEDED

# التحقق من توفر حزمة box64-glibc في مستودعات Termux
apt-cache search "box64|qemu-user|flutter"
apt-cache show box64-glibc
```

### ب) أوامر تطبيق الحل

```bash
# 1. تثبيت box64-glibc
apt-get install -y box64-glibc

# 2. تجربة تشغيل gen_snapshot عبر box64
BOX64_NOBANNER=1 /data/data/com.termux/files/usr/glibc/bin/box64 \
  /data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine/android-arm64-release/linux-x64/gen_snapshot --version

# 3. إنشاء الـ wrappers لكل أهداف release و profile
ENGINE_DIR=/data/data/com.termux/files/usr/opt/flutter/bin/cache/artifacts/engine
for target in android-arm-release android-arm64-release android-x64-release android-arm-profile android-arm64-profile android-x64-profile; do
  if [ -x "$ENGINE_DIR/$target/linux-x64/gen_snapshot" ]; then
    mkdir -p "$ENGINE_DIR/$target/linux-arm64"
    cat > "$ENGINE_DIR/$target/linux-arm64/gen_snapshot" <<EOF
#!/data/data/com.termux/files/usr/bin/sh
unset LD_PRELOAD
export BOX64_NOBANNER=1
export BOX64_LOG=0
exec /data/data/com.termux/files/usr/glibc/bin/box64 "$ENGINE_DIR/$target/linux-x64/gen_snapshot" "\$@"
EOF
    chmod +x "$ENGINE_DIR/$target/linux-arm64/gen_snapshot"
  fi
done

# 4. التحقق من عمل الـ wrappers مع وجود LD_PRELOAD (كما في جلسة Termux العادية)
for target in android-arm-release android-arm64-release android-x64-release; do
  echo -n "$target: "
  LD_PRELOAD=/data/data/com.termux/files/usr/lib/libtermux-exec-ld-preload.so \
    "$ENGINE_DIR/$target/linux-arm64/gen_snapshot" --version
done
```

### ج) أمر البناء النهائي

```bash
flutter build apk --release -v
```

*(ملاحظة: عند تشغيل الأمر من بيئة لا يكون فيها `termux-exec` محمّلاً في `LD_PRELOAD`، يتم تشغيله بـ:*

```bash
LD_PRELOAD=/data/data/com.termux/files/usr/lib/libtermux-exec-ld-preload.so bash -c 'flutter build apk --release -v'
```
*أما في طرفية Termux العادية فالأمر `flutter build apk --release -v` يعمل مباشرةً.)*
