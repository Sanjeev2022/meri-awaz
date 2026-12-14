# Meri Awaz (Flutter app)

Write with your finger (or type) → translate → hear it in a native voice.

- Handwriting: Google ML Kit Digital Ink (reads strokes on the phone, works offline after a one-time model download)
- Translation: Google ML Kit On-Device Translation (offline after download)
- Audio: phone's own text-to-speech (hi-IN voice for Hindi), slow speed by default

## Get the APK without installing anything (easiest)
1. Create a free GitHub account and a new repository called `meri-awaz`.
2. Upload this folder's contents (Add file → Upload files) — keep the `.github` folder.
3. Open the **Actions** tab → "Build Meri Awaz APK" runs automatically (about 10 minutes).
4. Open the finished run → download **meri-awaz-apk** → unzip → copy `app-release.apk` to your Android phone and install it
   (allow "Install unknown apps" when asked).

## Or build on your computer
1. Install Flutter (https://docs.flutter.dev/get-started/install) and Android Studio.
2. In this folder run:
   flutter create --project-name meri_awaz --org com.meriawaz --platforms android,ios .
   flutter pub get
   flutter run
3. For release builds add `<uses-permission android:name="android.permission.INTERNET"/>`
   to android/app/src/main/AndroidManifest.xml (needed to download language models).

## First use
- Needs internet once per language to download the handwriting and translation models.
- For a Hindi accent: Settings → Text-to-speech → Google Speech Services → Install voice data → Hindi (India).

## How to write
Write one word or short phrase, pause — it is read and added to the text box, and the pad clears.
If it misread, tap the right word under "Did you mean". Tap **Space** between words if needed.
