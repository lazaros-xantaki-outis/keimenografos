# Original C / GTK editor

The original desktop implementation remains available here. The photograph is
embedded into the executable through GResource; no manual image selection is
needed. GTK 4.8+ is required on macOS, Windows and Linux.

- macOS: `brew install gtk4 pkgconf`
- Ubuntu/Debian: `sudo apt install build-essential pkg-config libgtk-4-dev libglib2.0-bin`
- Windows (MSYS2 UCRT64): `pacman -S make mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-pkgconf mingw-w64-ucrt-x86_64-gtk4`

Run `make` (Windows: `make CC=gcc`) and start `./keimenografos`.
The main app in the repository root is the native Flutter/C application for all
five platforms, including Android and iOS.
