# LibreraReader Build Report

## Окружење

| Компонента | Верзија / Путања |
|---|---|
| Java | OpenJDK 21.0.11 (`/opt/homebrew/Cellar/openjdk@21/21.0.11/libexec/openjdk.jdk/Contents/Home`) |
| Gradle | 8.14.5 (wrapper) |
| Android SDK | `/Users/mprinc/Library/Android/sdk` |
| NDK | 30.0.14904198 (`$ANDROID_SDK/ndk/30.0.14904198`) |
| Платформа | macOS Darwin 25.0.0 (Apple Silicon) |
| AGP | 8.13.2 |
| Kotlin | 2.3.0 |

## Креирани фајлови за development build

### `local.properties`
```properties
sdk.dir=/Users/mprinc/Library/Android/sdk
```

### `gradle.properties` — додати properties
Signing конфигурација са debug keystore-ом и празни API кључеви за све flavour-е:
- `RELEASE_STORE_FILE=debug-keystore.jks` + password/alias
- `librera_*`, `pro_*`, `pdf_classic_*`, `ebooka_*`, `pdf_v2_*`, `tts_reader_*`, `epub_reader_*` — празни admob/gdrive кључеви

### `debug-keystore.jks`
Debug keystore генерисан са `keytool` (alias: `debug`, password: `debugpass`, RSA 2048, validity 10000 дана).

### `app/google-services.json`
Dummy Google Services конфигурација са placeholder вриједностима. Потребна јер `com.google.gms.google-services` plugin захтијева овај фајл.

> Сви ови фајлови су у `.gitignore` (`local.properties`, `google-services.*`, `debug-keystore.jks` треба додати).

## Native библиотеке (MuPDF)

Апликација зависи од `libMuPDF.so` — native C библиотеке за рендеровање PDF/EPUB/DJVU. Без ње апликација одмах crash-ује:
```
java.lang.UnsatisfiedLinkError: dlopen failed: library "libMuPDF.so" not found
```

### Кораци за build native библиотека

#### 1. Clone mupdf 1.23.7
```bash
cd Builder/
git clone --recursive git://git.ghostscript.com/mupdf.git --branch 1.23.7 mupdf-1.23.7
```

#### 2. Build host tools
```bash
cd mupdf-1.23.7/
make generate
make release
```

**macOS fix**: Потребно је патчовати `thirdparty/zlib/zutil.h` — уклонити `#define fdopen(fd,mode) NULL` блок (линије 146-148) који конфликтује са macOS SDK хедерима.

Патч (уклонити ове линије):
```c
// УКЛОНИТИ:
#      ifndef fdopen
#        define fdopen(fd,mode) NULL /* No fdopen() */
#      endif
```

#### 3. Поставити JNI структуру
```bash
cd Builder/
MUPDF_JAVA=mupdf-1.23.7/platform/librera
mkdir -p $MUPDF_JAVA/jni
cp -Rp jni $MUPDF_JAVA/jni
mv $MUPDF_JAVA/jni/Android-1.23.7.mk $MUPDF_JAVA/jni/Android.mk
```

#### 4. Примијенити Librera патчеве на mupdf source
Копирати модификоване фајлове из `jni/~mupdf-1.23.7/` у mupdf source:
```bash
SRC=jni/~mupdf-1.23.7
DEST=mupdf-1.23.7/source

cp $SRC/css-apply.c      $DEST/html/
cp $SRC/epub-doc.c       $DEST/html/
cp $SRC/html-layout.c    $DEST/html/
cp $SRC/html-parse.c     $DEST/html/
cp $SRC/mucbz.c          $DEST/cbz/
cp $SRC/muimg.c          $DEST/cbz/
cp $SRC/load-webp.c      $DEST/fitz/
cp $SRC/image.c          $DEST/fitz/
cp $SRC/unzip.c          $DEST/fitz/
cp $SRC/directory.c      $DEST/fitz/
cp $SRC/xml.c            $DEST/fitz/
cp $SRC/list-device.c    $DEST/fitz/
cp $SRC/pdf-xref.c       $DEST/pdf/
cp $SRC/image-imp.h      $DEST/fitz/
cp $SRC/compressed-buffer.h  mupdf-1.23.7/include/mupdf/fitz/
cp $SRC/context.h            mupdf-1.23.7/include/mupdf/fitz/
cp $SRC/j2k.c  mupdf-1.23.7/thirdparty/openjpeg/src/lib/openjp2/
cp $SRC/pi.c   mupdf-1.23.7/thirdparty/openjpeg/src/lib/openjp2/
```

#### 5. ndk-build за све ABI-је
```bash
cd mupdf-1.23.7/platform/librera/
NDK=$ANDROID_HOME/ndk/30.0.14904198/ndk-build

$NDK NDK_APPLICATION_MK=jni/Application.mk APP_ABI=armeabi-v7a APP_PLATFORM=android-24
$NDK NDK_APPLICATION_MK=jni/Application.mk APP_ABI=arm64-v8a   APP_PLATFORM=android-24
$NDK NDK_APPLICATION_MK=jni/Application.mk APP_ABI=x86         APP_PLATFORM=android-24
$NDK NDK_APPLICATION_MK=jni/Application.mk APP_ABI=x86_64      APP_PLATFORM=android-24
```

Излаз: `libs/{armeabi-v7a,arm64-v8a,x86,x86_64}/{libMuPDF.so,liblame.so}`

#### 6. Symlink у app
```bash
cd LibreraReader/
LIBS=app/src/main/jniLibs
rm -rf $LIBS && mkdir -p $LIBS

ln -s $(pwd)/Builder/mupdf-1.23.7/platform/librera/libs/armeabi-v7a $LIBS/
ln -s $(pwd)/Builder/mupdf-1.23.7/platform/librera/libs/arm64-v8a   $LIBS/
ln -s $(pwd)/Builder/mupdf-1.23.7/platform/librera/libs/x86         $LIBS/
ln -s $(pwd)/Builder/mupdf-1.23.7/platform/librera/libs/x86_64      $LIBS/
```

## Build команда

```bash
./gradlew assembleFdroidDebug
```

### Product flavours
| Flavour | Application ID | Опис |
|---|---|---|
| **fdroid** | `com.foobnix.pro.pdf.reader` | F-Droid варијанта, без API кључева |
| librera | `com.foobnix.pdf.reader` | Главна верзија са рекламама |
| pro | `com.foobnix.pro.pdf.reader` | Pro верзија без реклама |
| pdf_classic | `classic.pdf.reader.viewer...` | PDF Reader бренд |
| ebooka | `droid.reader.book.epub...` | Book Reader бренд |
| pdf_v2 | `pdf.pdf.reader` | PDF Reader v2 бренд |
| tts_reader | `tts.reader` | TTS Reader бренд |
| epub_reader | `epub.reader` | Epub Reader бренд |

**За development**: користити `fdroid` flavour — не захтијева Google API кључеве.

## Излазни APK-ови

```
app/build/outputs/apk/fdroid/debug/
├── Librera Fdroid-9.4.8-arm.apk      (~14 MB)
├── Librera Fdroid-9.4.8-arm64.apk    (~14 MB)
├── Librera Fdroid-9.4.8-uni.apk      (~14 MB)
├── Librera Fdroid-9.4.8-x86.apk      (~14 MB)
└── Librera Fdroid-9.4.8-x86_64.apk   (~14 MB)
```

## Deploy на уређај

### Емулатор
```bash
adb -s emulator-5554 install "app/build/outputs/apk/fdroid/debug/Librera Fdroid-9.4.8-arm64.apk"
adb -s emulator-5554 shell am start -n com.foobnix.pro.pdf.reader/com.foobnix.ui2.MainTabs2
```

### Физички телефон
1. Укључити **Developer Options** → **USB Debugging**
2. Повезати USB кабл, прихватити "Allow USB debugging?" на телефону
3. ```bash
   adb devices -l                  # наћи serial уређаја
   adb -s <serial> install "app/build/outputs/apk/fdroid/debug/Librera Fdroid-9.4.8-arm64.apk"
   ```

За Wireless Debugging (Android 11+):
```bash
adb pair <ip>:<pairing-port>       # унијети pairing code
adb connect <ip>:<connection-port>
```

## Верификација

- Апликација успјешно покренута на емулатору `Pixel_3a_API_34` (arm64-v8a)
- PID активан, нема crash-ева у logcat
- UI приказује библиотеку књига са cover-има (Count of Monte Cristo, Moby Dick, Alice in Wonderland)
- Launcher activity: `com.foobnix.pro.pdf.reader/com.foobnix.ui2.MainTabs2`
