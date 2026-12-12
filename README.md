# Κειμενογράφος

Native κειμενογράφος για **Android, iOS, macOS, Windows και Linux**.
Η φωτογραφία στο `assets/background.png` περιλαμβάνεται μέσα σε κάθε εφαρμογή
και εμφανίζεται αυτόματα ως προεπιλεγμένο φόντο, χωρίς σύνδεση στο internet.

Η διεπαφή είναι Flutter/Dart, με κοινό **πυρήνα C11** για έλεγχο UTF-8 και
μέτρηση χαρακτήρων, λέξεων και γραμμών. Δεν χρησιμοποιείται WebView ή PWA.
Ο αρχικός, εξ ολοκλήρου C/GTK κειμενογράφος διατηρείται στο `desktop-gtk/`.

## Δυνατότητες

- Άνοιγμα και αποθήκευση απλού κειμένου UTF-8 από τα native παράθυρα αρχείων.
- Ελληνικά, emoji, αναίρεση/επανάληψη, αναζήτηση και μέγεθος γραμματοσειράς.
- Αυτόματη τοπική αποθήκευση και επαναφορά ενός προχείρου.
- Επιβεβαίωση πριν από αντικατάσταση μη αποθηκευμένων αλλαγών.
- Αλλαγή φωτογραφίας για την τρέχουσα συνεδρία και επαναφορά της προεπιλεγμένης.
- Προσαρμογή σε κινητά και υπολογιστές. Συντομεύσεις Ctrl/Cmd+S, O, F.

Το πρόχειρο δεν αντικαθιστά την αποθήκευση σε αρχείο και δεν συγχρονίζεται
με άλλες συσκευές. Η εφαρμογή δεν στέλνει κείμενο σε διακομιστή.
Οι χαρακτήρες μετρώνται ως Unicode scalar values (ένα σύνθετο emoji μπορεί να
αποτελείται από περισσότερους χαρακτήρες). Όριο ανοίγματος αρχείου: 20 MB.

## Λήψεις

Τα builds παρέχονται στα [Releases](https://github.com/lazaros-xantaki-outis/keimenografos/releases).
Το workflow **Native builds** δημιουργεί ξεχωριστά native artifacts:

| Πλατφόρμα | Artifact | Σημειώσεις |
| --- | --- | --- |
| Android | APK | Υπογραφή με σταθερό release key από GitHub Secrets. |
| macOS | ZIP με `.app` | Χωρίς Apple notarization. |
| Windows | ZIP με `.exe` και runtime DLLs | Διατήρησε όλον τον φάκελο μαζί. |
| Linux | `.tar.gz` με executable και libraries | Build Ubuntu 24.04, απαιτεί GTK3. |
| iOS | ZIP με unsigned `.app` | Χρειάζεται Apple signing/provisioning πριν από εγκατάσταση σε iPhone. |

Το unsigned iOS artifact είναι build για πραγματική συσκευή, όχι εγκαταστάσιμο
IPA και όχι εφαρμογή App Store. Για διανομή μέσω TestFlight/App Store απαιτούνται
Apple Developer account, signing και ξεχωριστή διαδικασία υποβολής.

## Ανάπτυξη

Απαιτείται Flutter **3.50.3** / Dart 3.14 ή νεότερο συμβατό SDK και τα native
εργαλεία κάθε πλατφόρμας. Ο C κώδικας μεταγλωττίζεται αυτόματα από το build hook
του `packages/editor_core/` και ενσωματώνεται στην εφαρμογή.

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d macos # ή windows / linux / συνδεδεμένη Android ή iOS συσκευή
```

```sh
flutter build apk --release
flutter build macos --release
flutter build windows --release
flutter build linux --release
flutter build ios --release --no-codesign
```

macOS/iOS builds απαιτούν macOS με Xcode. Windows builds απαιτούν Windows με
Visual Studio C++ tools. Linux builds απαιτούν CMake, Ninja, clang και GTK3 dev.
Android builds απαιτούν Android SDK/NDK και JDK17+.

Για Android release signing δίνονται αποκλειστικά ως environment variables:
`ANDROID_KEYSTORE_PATH`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD`.
Το alias είναι `keimenografos`. Χωρίς αυτά, τα τοπικά APK χρησιμοποιούν development
signature. Κλειδιά και passwords δεν περιλαμβάνονται στον πηγαίο κώδικα.

### Έλεγχοι C

```sh
cc -std=c11 -Wall -Wextra -Werror \
  packages/editor_core/src/editor_core.c packages/editor_core/src/test_core.c \
  -o /tmp/keimenografos-core-test
/tmp/keimenografos-core-test
```

Τα Flutter tests ελέγχουν επίσης την πραγματική σύνδεση με τον C κώδικα,
επαναφορά προχείρου, παράλληλες εγγραφές και μικρό/μεγάλο πλάτος οθόνης.

## Δομή

- `lib/`: native UI, αρχεία και τοπικό πρόχειρο.
- `packages/editor_core/`: φορητός C11 κώδικας και Dart FFI build hook.
- `android/`, `ios/`, `macos/`, `windows/`, `linux/`: native εφαρμογές.
- `assets/background.png`: ενσωματωμένη προεπιλεγμένη φωτογραφία.
- `desktop-gtk/`: η αρχική C/GTK έκδοση.

Η φωτογραφία προστέθηκε από τον χρήστη. Δεν αποδίδεται ανεπιβεβαίωτη άδεια χρήσης
ή ταυτότητα δημιουργού στη φωτογραφία.
