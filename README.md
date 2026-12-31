# Mouse Locate

A macOS menu bar app that helps you find the mouse pointer. Shake the mouse
and it shows an enlarged pointer at the mouse's position. On every other display
(if others are connected), a large arrow points toward it. Both disappear about
two seconds after you stop.

![Two displays: a yellow arrow on the left one points toward an enlarged mouse pointer on the right one](screenshots/find-pointer.png)

_Illustration of the effect across two displays. The enlarged mouse pointer is
on the right window, while the left window has a large pointer pointing at the
right window (and where in the right window)._

> [!TIP]
> **Just want to use it?** Go straight to the [install instructions](#install).
> You don't need to build anything.

## Why do this when OS X accessibility options have a mouse pointer location option

The built in OS X accessibility mouse locate didn't work great for me when I
have five monitors with high resolution in front of me. Even an enlarged mouse
could be hard to visually locate amongst a lot of cluttered windows. With this
application, monitors without the mouse pointer have huge yellow windows that
point at the screen with the enlarged mouse pointer, making it quite easy to
find the pointer.

## Using

### Find the pointer

Shake the mouse hard and fast. Short diagonal strokes work best, because they
count as both horizontal and vertical movement. You can keep using the mouse
normally while the large pointer and arrows are visible.

To stop the app, click the menu bar icon and choose **Quit Mouse Locate**.

### Requirements

If you are running Apple hardware made after 2020, you are almost
certainly already set!

- Apple Silicon hardware (M1 or newer CPU)
- macOS 13 or later
- To build it yourself: Xcode, or just its Command Line Tools
  (`xcode-select --install`)

Most people do not need to build it themselves, just to use this, so
most people can ignore that.

### Install

1. Download `MouseLocate-<version>.dmg` from the
   [releases page](https://github.com/jmaslak/mouse-locate/releases).
2. Open the downloaded file, then drag `MouseLocate` onto the `Applications`
   folder next to it.
3. Open `MouseLocate` from your Applications folder, not from the downloaded
   file.
4. It has no Dock icon or main window, only an icon in the menu bar: a
   pointer with rays around its tip.

5. To have it start whenever you log in, click the menu bar icon and choose
   **Start at Login**. A checkmark means it's on.

   <img src="screenshots/menu-bar-icon.png" width="480" alt="The top right corner of a display, with the Mouse Locate icon circled in the menu bar">

   _View of Mouse Locate in the status bar_

   <img src="screenshots/menu.png" width="256" alt="The Mouse Locate menu: About Mouse Locate, Check for Updates, Start at Login, and Quit Mouse Locate">

   _Drop-down menu when you click on the Mouse Locate icon_

### Update

Click the menu bar icon and choose **Check for Updates…**. If there's a newer
version, the app explains how to install it and can open the download page. It
contacts GitHub only when you choose this; it never checks by itself. Version
1.0 doesn't have this menu item, so check the
[releases page](https://github.com/jmaslak/mouse-locate/releases) instead.

To install an update:

1. Download the new `MouseLocate-<version>.dmg`.
2. Quit Mouse Locate from its menu bar icon.
3. Open the downloaded file, drag `MouseLocate` onto the `Applications` folder
   next to it, and choose **Replace**.
4. Open `MouseLocate` from your Applications folder.

## Bug Reports and Pull Requests

Issues can be reported using [the bug
tracker](https://github.com/jmaslak/mouse-locate/issues).

If you extend this tool and would like to share those changes with the
community, create a PR against the
[mouse-locate](https://github.com/jmaslak/mouse-locate) repo.

## Development

This section is only useful to developers who wish to extend or modify
the application.

### Build and install

```
git clone https://github.com/jmaslak/mouse-locate.git
cd mouse-locate
make install SIGN_ID=-
```

This builds the app, copies it to `/Applications`, and starts it. Look for the
pointer icon in the menu bar. To have it start automatically, choose
**Start at Login** from its menu.

`SIGN_ID=-` gives the app an ad-hoc signature, which needs no Apple developer
account. Without it, the build tries to use the maintainer's certificate and
fails if you don't have it. To use your own certificate, pass its name:

```
make install SIGN_ID="Developer ID Application: Your Name (TEAMID)"
```

`security find-identity -v -p codesigning` lists the certificates you have.

The app is built for the architecture of the Mac you build it on.

### Other commands

| Command              | What it does                                                   |
| -------------------- | -------------------------------------------------------------- |
| `make SIGN_ID=-`     | Build `build/MouseLocate.app` without installing it            |
| `make dmg SIGN_ID=-` | Build `build/MouseLocate-<version>.dmg`, without notarizing it |
| `make uninstall`     | Quit the app and remove it from `/Applications`                |
| `make clean`         | Delete the `build` directory                                   |

Turn off **Start at Login** before uninstalling.

To install somewhere other than `/Applications`, add `INSTALL_DIR`, and use the
same value when you uninstall:

```
make install SIGN_ID=- INSTALL_DIR="$HOME/Applications"
```

### Making a release

This needs an Apple Developer Program membership and a Developer ID Application
certificate.

1. Store your notarization credentials, once per Mac. This asks for your Apple
   ID and an app-specific password:

   ```
   xcrun notarytool store-credentials mouse-locate --team-id TEAMID
   ```

2. Choose the new version number. These steps use `1.1` as the example.

3. In `Info.plist`, change the string under each of these keys:
   - `CFBundleShortVersionString`: the version people see, such as `1.1`. The
     About window and the name of the disk image both use it.
   - `CFBundleVersion`: the build number. Add 1 to it for every release.

4. Build, sign, and notarize. Add `SIGN_ID="..."` if you aren't the maintainer:

   ```
   make notarize
   ```

   This writes `build/MouseLocate-1.1.dmg`.

5. Check the version by opening the new build and choosing **About Mouse
   Locate** from its menu. Quit any copy that's already running first:

   ```
   pkill -x MouseLocate
   open build/MouseLocate.app
   ```

6. Commit the version change, tag that commit, and push both. The tag is the
   version with a `v` in front. **Check for Updates…** reads the version from
   the tag, so a tag in any other form breaks it:

   ```
   git add Info.plist README.md
   git commit -m "Version 1.1"
   git tag -a v1.1 -m "Version 1.1"
   git push origin main v1.1
   ```

7. On GitHub, [draft a new release](https://github.com/jmaslak/mouse-locate/releases/new),
   choose the existing `v1.1` tag, and attach `build/MouseLocate-1.1.dmg`.
   Copy the steps for installing an update from [Update](#update) into the
   release notes, because **Check for Updates…** sends people to this page. Then
   publish it as the latest release, not a pre-release.

8. Click the download link in the README on GitHub to check that it works.

## AI Usage

Claude Code using Opus 5.6 was used in the creation of this tool. If
you wish to steer clear of LLM-generated code, I understand and applaud
your moral choice. Feel free to take inspiration from this to create your
own non-AI-assisted version.

The author recognizes that AI coding tools, and generative AI as a
whole, is destroying the software development industry, shifting power
from workers to the investor class, destroying the environment, and
builds upon work used for training without author permission. Any of
these is a valid reason NOT to use this!

I used AI to write this because it solve a problem for me, and causes
minimal environmental harm due to inference cost differential (while
recognizing the training and large scale inference use causes great
harm--I can't stop either of those). I think the solution is innovative
(the UI and mechanism of operation was _not_ generated by AI, just the
implementation) and I would like others to adopt this technique (not the AI,
but the functionality of the code), and I hope someone with the OS X
development skills (which I largely don't have) can craft something better.
I'll be your first user!

## License

Copyright (c) 2026 Joelle Maslak. Licensed under the
[Artistic License 2.0](LICENSE).
