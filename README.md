# Desktop Earth View for macOS

Change your desktop wallpaper from the menu bar. Desktop Earth View picks from 2,604 satellite views, shows the image credit and lets you open the location in Google Earth.

**macOS 13+** · Apple silicon and Intel · Swift and AppKit · No Dock icon

## Try it on your Mac

Quit any earlier copy of Desktop Earth View first. With Apple's Command Line Tools installed, paste this into Terminal.

```sh
mkdir -p ~/Sites &&
git clone https://github.com/joshmoto/desktop-earth-view.git ~/Sites/desktop-earth-view &&
cd ~/Sites/desktop-earth-view &&
bash install.sh
```

If you need the tools, run `xcode-select --install` and finish the Apple installer first. Full Xcode is optional.

The installer builds for your Mac, copies **Desktop Earth View.app** into your home Applications folder and opens it. You can close Terminal. To update, quit the app and run `cd ~/Sites/desktop-earth-view && git pull --ff-only && bash install.sh`. The installer backs up a previous installation in that folder.

## First run

1. Click the wave icon in the menu bar and choose **Next Wallpaper**. The first run starts in Manual mode.
2. Choose **Every 15 Minutes**, **Hourly** or **Every 24 Hours**. The interval starts again when the app opens.
3. Select **Launch at Login** to reopen Desktop Earth View when you sign in. If macOS requests approval, use **Login Items Settings**. You can also add the installed app manually under System Settings → General → Login Items & Extensions → Open at Login.
4. Turn off **Apply to All Displays** to update only your primary display on the next change.

**Save to Favourites** keeps a copy outside the rotating cache. **Save Original As** exports the supplied JPEG. **View in Google Earth** opens the coordinates in your browser.

## Build and test

Run `bash build.sh` for the current architecture or `bash build.sh --universal` for both architectures. Find the app and packaged ZIP in `dist/`.

[GitHub Actions](https://github.com/joshmoto/desktop-earth-view/actions) builds a universal test archive on main. Download the artifact from a successful run and extract the inner ZIP to preserve the app bundle. These test builds are locally signed and lack Apple notarisation. macOS may block downloaded builds. Building locally is recommended during testing.

Before sharing a release, test wallpaper changes, favourites, multiple displays and a logout/login cycle. For general distribution, sign with Developer ID and notarise with Apple.

## Storage and privacy

The app requests a random photo by ID from Google's gstatic.com service. It requires an internet connection for new images and works independently of Chrome. There is no app analytics service. Preferences stay on your Mac. Recent images and Favourites live in `~/Library/Application Support/com.joshmoto.earthview/`.

To uninstall, disable Launch at Login, quit, choose another wallpaper and remove the app. Back up Favourites before removing its data folder.

## Credits

Independent project by [joshmoto](https://github.com/joshmoto). The photo IDs come from Earth View from Google Earth 3.1.1. Google and the credited imagery providers retain their respective rights. No satellite photos are bundled. The service may change or become unavailable. This project is unaffiliated with Google.
