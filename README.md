<p align="center">
  <img src="docs/screenshots/app-icon.png" width="104" height="104" alt="ScrollAnchor icon">
</p>

<h1 align="center">ScrollAnchor</h1>

<p align="center">Middle-click autoscroll for macOS</p>

Hold your mouse wheel down and move the pointer up or down to start autoscrolling. Once scrolling starts, release the wheel and move the pointer in any direction. The farther you move from the starting point, the faster you scroll. Click the wheel again, or left- or right-click, to stop.

ScrollAnchor is a native Swift menu-bar app for Apple Silicon Macs running **macOS 14 or later**. It uses Apple frameworks and builds without external packages.

## Screenshots

<table>
  <tr>
    <td><strong>Scrolling settings in Light appearance</strong></td>
    <td><strong>General settings in Dark appearance</strong></td>
  </tr>
  <tr>
    <td valign="top"><img src="docs/screenshots/scrolling-light.png" width="420" alt="Scrolling settings with Vertical Gesture, speed, direction, and indicator controls"></td>
    <td valign="top"><img src="docs/screenshots/general-dark.png" width="420" alt="General settings in Dark appearance with update, startup, and menu bar controls"></td>
  </tr>
</table>

## Build and run

Install Xcode or the Xcode Command Line Tools with **Swift 6**, then run:

```sh
git clone https://github.com/akhiltaneja/ScrollAnchor.git
cd ScrollAnchor
./scripts/build-app.sh
open dist/ScrollAnchor.app
```

1. In **System Settings → Privacy & Security → Accessibility**, turn on **ScrollAnchor**. If it is missing, click **+** and select the app you just built.
2. Click the ScrollAnchor menu-bar icon for scroll mode, speed, and indicator placement. Choose **More Settings…** for the full settings window.
3. On a long page, hold the middle button and move the pointer up or down. Release the button to keep scrolling. Left, right, or middle click to stop.

The build script ad-hoc signs the app for local use. If autoscroll stops working after a rebuild, remove the old entry from Accessibility, add the current app, and enable it. In **More Settings → Permissions**, check that Accessibility is **Granted** and the mouse listener is **Active**. ScrollAnchor retries automatically. If it still shows **Required** or **Retrying…** after a few seconds, quit and reopen the app.

## Controls

| Mode | How it works |
| --- | --- |
| **Vertical Gesture** | Hold the middle button and move more than 12 points up or down. Vertical movement must exceed horizontal movement. Release to keep scrolling in any direction. A plain middle-click reaches the app normally. Left, right, or middle click stops scrolling, and left and right clicks still reach the app. |
| **Hold to Scroll** | Hold the middle button to scroll. Release to stop. A short middle-click goes to the app under the pointer. |
| **Hold to Start** | Hold the middle button for the configured delay, then release it and keep scrolling. A subsequent click stops scrolling. Left and right clicks also reach the app under the pointer. |

Move away from the starting point to scroll vertically, horizontally, or diagonally. Return to that point to pause. **Scrolling** lets you adjust speed and reverse each axis.

- **Indicator** offers four arrows, vertical arrows, crosshair, and dot icons. Show the icon at the starting point, replace the moving pointer, or keep the regular pointer with the indicator hidden. If macOS declines to hide the pointer, ScrollAnchor shows the indicator at the starting point.
- **Back & Forward** configures the mouse side buttons. Try Keyboard mode in apps that ignore swipe gestures.
- **General** offers System, Light, and Dark appearance, launch at login, and an option to hide the menu-bar icon. If you hide it, reopen the app to show it again.

## Software updates

Versions before 0.4.0 need a one-time manual upgrade. Quit the old copy, put the new app in a writable folder such as `~/Applications`, and open it. Review Accessibility access if macOS asks.

Use **Check for Updates…** in the menu bar or **More Settings… → General → Software Update**. Both background options start off.

- **Automatically check for updates** checks GitHub daily while the app runs. A manual check works even with this setting off.
- **Automatically install updates** also downloads and installs new signed releases after scheduled checks. ScrollAnchor waits if you’re scrolling or mapping a button and restarts after installation. Turning off checks disables automatic installation too.
- For manual installation, read the release notes and choose **Install and Restart**.

Updates come from [GitHub Releases](https://github.com/akhiltaneja/ScrollAnchor/releases). A commit alone won’t trigger an update. Until the first signed release is published, the app shows “No published update feed yet.” See the [release guide](docs/RELEASING.md) for signing and publishing.

## Troubleshoot Accessibility access

If scrolling does not start, open **More Settings… → Permissions** and check whether **Accessibility access** shows **Granted**. If it shows **Required**, use **Reveal in Finder** to find the running copy of ScrollAnchor, then add that copy in **System Settings → Privacy & Security → Accessibility**. Quit and reopen the app after granting access if the status still shows **Required**.

## Privacy and permissions

ScrollAnchor uses Accessibility to handle mouse buttons, send scroll and navigation events, and bring the window under the pointer forward. The mouse listener checks left and right presses to stop scrolling and passes them through. It holds a middle press in memory until it can distinguish a click from a scroll, then forwards ordinary clicks on release. Preferences are stored locally. ScrollAnchor has no telemetry. Manual or enabled automatic checks contact GitHub over HTTPS for signed release information. Installing an update downloads the release ZIP from GitHub. Neither request includes mouse events or settings.

## Tests

```sh
./scripts/test.sh
```

Automated tests simulate button sequences without sending input to other apps. For a desktop smoke test, start and stop each scroll mode on a long page. In Vertical Gesture mode, confirm a plain middle-click still opens a link in a new tab and a horizontal-only drag leaves autoscroll off. After starting with a vertical drag, test stopping with each of the three mouse buttons. Verify horizontal scrolling in a wide document. In pointer replacement mode, check that the normal pointer returns when scrolling stops.

## Source and license

ScrollAnchor is derived from [WinMice by Anibal Ribeiro][upstream] at commit `bf11e48e4853d7556995c81d663a664e8e1dce1c`. WinMice is based on VectorScroll by sowyu. ScrollAnchor retains the upstream scrolling engine and event handling, adds vertical gesture activation, indicator options, native light and dark settings, and menu-bar shortcuts, and replaces the upstream Sparkle updater with a native Swift updater using CryptoKit.

The [MIT license](LICENSE) and [third-party notices](NOTICES.md) are included in the repository and app bundle.

[upstream]: https://github.com/anibalribeiro/WinMice/tree/bf11e48e4853d7556995c81d663a664e8e1dce1c
