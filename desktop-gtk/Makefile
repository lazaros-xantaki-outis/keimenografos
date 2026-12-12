CC          ?= cc
PKG_CONFIG  ?= pkg-config
CFLAGS      ?= -O2

ifeq ($(OS),Windows_NT)
PROGRAM = keimenografos.exe
else
PROGRAM = keimenografos
endif

.PHONY: all clean
all: $(PROGRAM)

$(PROGRAM): keimenografos.c keimenografos-resources.c
	$(PKG_CONFIG) --atleast-version=4.8 gtk4
	$(CC) $(CPPFLAGS) $(CFLAGS) -std=c11 -Wall -Wextra -Wno-deprecated-declarations $(shell $(PKG_CONFIG) --cflags gtk4) $^ $(LDFLAGS) $(shell $(PKG_CONFIG) --libs gtk4) -o $@

keimenografos-resources.c: keimenografos.gresource.xml background.png
	glib-compile-resources --sourcedir=. --generate-source --target=$@ $<

background.png:
	@echo "Missing background.png. See README.md."
	@false

clean:
	$(RM) $(PROGRAM) keimenografos-resources.c
