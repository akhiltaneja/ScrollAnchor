<p align="center">
  <img src="docs/screenshots/app-icon.png" width="104" height="104" alt="ScrollAnchor icon">
</p>

<h1 align="center">ScrollAnchor</h1>

<p align="center">Middle-click autoscroll for macOS</p>

<p align="center">
  <a href="https://github.com/akhiltaneja/ScrollAnchor/releases/latest/download/ScrollAnchor.zip"><img src="docs/download-macos.svg" width="276" alt="Download ScrollAnchor for macOS"></a>
  <br>
  Apple Silicon (M-series) · macOS 14 or later · <a href="https://github.com/akhiltaneja/ScrollAnchor/releases/latest">Release notes</a>
</p>

## Get started

[Test scrolling](#try-it) · [Fix a permission that still says Required](#troubleshoot-accessibility-access) · [Set up updates](#software-updates)

### 1. Download and install

1. Click **[Download ScrollAnchor.zip](https://github.com/akhiltaneja/ScrollAnchor/releases/latest/download/ScrollAnchor.zip)**. The ZIP contains the complete Mac app. GitHub’s green **Code → Download ZIP** menu gives you the source code.
2. Open **Finder → Downloads** or the folder where you saved the file. If you see a ZIP, double-click it once. If you see the purple ScrollAnchor app, it’s already unpacked.
3. If a previous copy is running, click its menu bar icon and choose **Quit ScrollAnchor**. Drag **ScrollAnchor** into **Applications**. Choose **Replace** if you’re updating an older copy.
4. Open **Applications** and double-click **ScrollAnchor**. Look for a circle with up and down arrows in the menu bar at the top of the screen. The app can run without a Dock icon or an open window.

### 2. If Apple can’t verify the app

**Already see the menu bar icon?** Continue to [step 3](#3-allow-mouse-control).

Apple hasn’t notarized this build. Only use **Open Anyway** if you trust the download and the warning says Apple can’t verify it. **Stop if macOS reports malware or damage.** [Apple’s safety guidance](https://support.apple.com/en-us/102445)

1. Click **Done** on the first warning.
2. Open **Apple menu → System Settings → Privacy & Security**. Scroll down to **Security** and click **Open Anyway** next to ScrollAnchor. If the button is missing, try opening ScrollAnchor from Applications again, then return here.

   <img src="docs/screenshots/privacy-security-open-anyway.png" width="731" alt="Open Anyway beside the blocked ScrollAnchor entry in the Security section">

3. Check the app name in the confirmation dialog. Click **Open Anyway** again and authenticate if macOS asks. You can leave the global **Allow applications from** setting unchanged.

   <img src="docs/screenshots/confirm-open-anyway.png" width="253" alt="Open ScrollAnchor confirmation dialog with Open Anyway below Move to Trash">

### 3. Allow mouse control

**Open Anyway** lets ScrollAnchor launch. It needs a separate permission to detect mouse clicks and send scroll events. Only grant [this access](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac) to apps you trust.

1. When ScrollAnchor asks to control your Mac, click **Open System Settings**.

   <img src="docs/screenshots/device-control-prompt.png" width="459" alt="ScrollAnchor permission request with the Open System Settings button beside Deny">

2. If the prompt doesn’t appear, open **System Settings → Privacy & Security**. Look for **Device Control and Data Access** or **Accessibility** inside that pane. The separate Accessibility item in the main sidebar is for other settings.
3. Turn on **ScrollAnchor**. If it’s missing, click **+** and select **Applications → ScrollAnchor**. If macOS shows a list of recent requests, choose ScrollAnchor there. Leave other apps unchanged.

   <img src="docs/screenshots/device-control-enabled.png" width="468" alt="ScrollAnchor with its permission switch turned on">

### 4. Check that it’s working

Click the ScrollAnchor icon in the menu bar and choose **More Settings… → Permissions**. Wait a few seconds. You should see **Accessibility access → Granted** and **Mouse listener → Active**.

If the switch is on but the app says **Required**, [refresh ScrollAnchor’s permission](#troubleshoot-accessibility-access).

## Try it

1. In the menu bar, choose **Scroll Mode → Vertical gesture**. Open a long webpage and point at the page.
2. Press the wheel and glide up or down while holding it. Release once scrolling begins. Moving only sideways won’t start it.
3. Move farther from the starting point to speed up or back to the starting point to pause. **Click left, right, or middle to stop.**

Try a quick middle-click on a link without moving the mouse. In browsers that support it, the link should open in a new tab.

To start ScrollAnchor when you sign in, turn on **More Settings… → General → Open at login**. You can also [enable automatic updates](#software-updates).

## Screenshots

<table>
  <tr>
    <td><strong>Scrolling settings in Light appearance</strong></td>
    <td><strong>General settings in Dark appearance</strong></td>
  </tr>
  <tr>
    <td valign="top"><img src="docs/screenshots/scrolling-light.png" width="420" alt="Scrolling settings with Vertical gesture, speed, direction, and indicator controls"></td>
    <td valign="top"><img src="docs/screenshots/general-dark.png" width="420" alt="General settings in Dark appearance with update, startup, and menu bar controls"></td>
  </tr>
</table>

## Controls

| Mode | How it works |
| --- | --- |
| **Vertical gesture** | Hold the middle button and move more than 12 points up or down. Vertical movement must exceed horizontal movement. Release to keep scrolling in any direction. A plain middle-click reaches the app normally. Left, right, or middle click stops scrolling, and left and right clicks still reach the app. |
| **Hold to scroll** | Hold the middle button to scroll. Release to stop. A short middle-click goes to the app under the pointer. |
| **Hold to start** | Hold the middle button for the configured delay, then release it and keep scrolling. A subsequent click stops scrolling. Left and right clicks also reach the app under the pointer. |

Move away from the starting point to scroll vertically, horizontally, or diagonally. Return to that point to pause. **Scrolling** lets you adjust speed and reverse each axis.

- **Indicator** offers four arrows, vertical arrows, crosshair, and dot icons. Show the icon at the starting point, replace the moving pointer, or keep the regular pointer with the indicator hidden. If macOS declines to hide the pointer, ScrollAnchor shows the indicator at the starting point.
- **Back & Forward** configures the mouse side buttons. Try Keyboard mode in apps that ignore swipe gestures.
- **General** offers System, Light, and Dark appearance, launch at login, and an option to hide the menu-bar icon. If you hide it, reopen the app to show it again.

## Software updates

If you have a version older than 0.4.0, [install the latest app once](#get-started) and replace the old copy. You may need to [refresh the permission](#troubleshoot-accessibility-access) after an update.

Use **Check for Updates…** in the menu bar or **More Settings… → General → Software Update**. Both background options start off.

- **Automatically check for updates** checks GitHub daily while the app runs. A manual check works even with this setting off.
- **Automatically install updates** also downloads and installs new signed releases after scheduled checks. ScrollAnchor waits if you’re scrolling or mapping a button and restarts after installation. Turning off checks disables automatic installation too.
- For manual installation, read the release notes and choose **Install and Restart**.

Updates come from [GitHub Releases](https://github.com/akhiltaneja/ScrollAnchor/releases). Only published releases trigger updates. See the [release guide](docs/RELEASING.md) for signing and publishing.

## Troubleshoot Accessibility access

### The switch is on but ScrollAnchor still says Required

macOS can retain a permission for an older build after an update. First quit ScrollAnchor from its menu bar icon and reopen it from **Applications**. If **More Settings… → Permissions** still looks like this, refresh the entry.

<img src="docs/screenshots/permissions-required.png" width="628" alt="ScrollAnchor’s Permissions pane showing Required in orange with an Open System Settings button">

1. Click **Open System Settings**. Under **Privacy & Security**, open **Device Control and Data Access** or **Accessibility**.
2. Select the **ScrollAnchor** row and click **−** to remove just that permission entry. This leaves the app installed.
3. Click **+**, select **Applications → ScrollAnchor**, and turn it on. If asked to choose a recent request, select ScrollAnchor. Authenticate if prompted.
4. Return to **More Settings… → Permissions**. Wait a few seconds for **Granted** and **Active**, then [try scrolling](#try-it). If needed, quit and reopen ScrollAnchor once more.

If access is **Granted** and the listener says **Retrying…**, leave the permission on. ScrollAnchor will try to reconnect. If it stays there, quit and reopen the app.

### I can’t find the icon or I see several copies

Open **Finder → Applications → ScrollAnchor** to restore a hidden menu bar icon. If search shows several copies, quit any running copy and open the one in Applications. Once you’ve verified that it works, move only the extra unpacked copies to Trash.

## Privacy and permissions

ScrollAnchor uses Accessibility to handle mouse buttons, send scroll and navigation events, and bring the window under the pointer forward. The mouse listener checks left and right presses to stop scrolling and passes them through. It holds a middle press in memory until it can distinguish a click from a scroll, then forwards ordinary clicks on release. Preferences are stored locally. ScrollAnchor has no telemetry. Manual or enabled automatic checks contact GitHub over HTTPS for signed release information. Installing an update downloads the release ZIP from GitHub. Neither request includes mouse events or settings.

## Build from source

This optional developer setup uses Swift 6 and Apple frameworks with no external packages. Install Xcode or the Xcode Command Line Tools, then run the following commands in Terminal.

```sh
git clone https://github.com/akhiltaneja/ScrollAnchor.git
cd ScrollAnchor
./scripts/build-app.sh
open dist/ScrollAnchor.app
```

The build script ad-hoc signs the app for local use. Grant Accessibility access to the copy you launch.

### Tests

```sh
./scripts/test.sh
```

Automated tests simulate button sequences without sending input to other apps. For a desktop smoke test, start and stop each scroll mode on a long page. In Vertical gesture mode, confirm a plain middle-click still opens a link in a new tab and a horizontal-only drag leaves autoscroll off. After starting with a vertical drag, test stopping with each of the three mouse buttons. Verify horizontal scrolling in a wide document. In pointer replacement mode, check that the normal pointer returns when scrolling stops.

## Source and license

ScrollAnchor is derived from [WinMice by Anibal Ribeiro][upstream] at commit `bf11e48e4853d7556995c81d663a664e8e1dce1c`. WinMice is based on VectorScroll by sowyu. ScrollAnchor retains the upstream scrolling engine and event handling, adds vertical gesture activation, indicator options, native light and dark settings, and menu-bar shortcuts, and replaces the upstream Sparkle updater with a native Swift updater using CryptoKit.

The [MIT license](LICENSE) and [third-party notices](NOTICES.md) are included in the repository and app bundle.

[upstream]: https://github.com/anibalribeiro/WinMice/tree/bf11e48e4853d7556995c81d663a664e8e1dce1c
