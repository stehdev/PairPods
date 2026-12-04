# PairPods

PairPods plays your Mac’s audio through two or more Bluetooth headphones at once. Open the menu bar app to choose which headphones to include and adjust the volume for each listener.

Pawel Wozniak created PairPods and released it under the MIT License. Thank you, Pawel, for building the audio-sharing app that made this fork possible. [Original PairPods project](https://github.com/wozniakpawel/PairPods) · [License](LICENSE)

This fork, maintained at `stehdev/PairPods`, updates the menu for macOS 27 and reads Bluetooth battery levels in the background so a slow battery check won’t delay the headphone list. To use this version, build it from source on your Mac.

## Build and run

You’ll need a Mac with Xcode installed. The app targets macOS 13.5 or later. This fork has been built and tested with Xcode 27.2 on macOS 27.2.1. You can build it for your own Mac without a paid Apple Developer membership.

1. Clone the fork and enter its directory.

   ```sh
   git clone https://github.com/stehdev/PairPods.git
   cd PairPods
   ```

2. Build a Release copy. Xcode will download the project’s Swift packages on the first build. The signing option below signs the app locally.

   ```sh
   xcodebuild -project PairPods.xcodeproj -scheme PairPods \
     -configuration Release -destination 'platform=macOS' \
     -derivedDataPath DerivedData -onlyUsePackageVersionsFromResolvedFile \
     CODE_SIGN_IDENTITY=- build
   ```

3. Launch the app. Its headphone icon appears in the menu bar.

   ```sh
   open DerivedData/Build/Products/Release/PairPods.app
   ```

To keep the app in Applications, quit PairPods and copy the built `PairPods.app` there. To update later, run `git pull --ff-only` from the cloned repository, repeat the build, and replace your installed copy. The **About** window shows the version and whether you’re running a Release or Debug build.

## Share audio

Connect at least two Bluetooth headphones to your Mac, open PairPods from the menu bar, select the devices, and turn on **Share Audio**. Use the individual volume sliders to adjust each pair. If a listener disconnects, the **Reconnect** setting controls how long PairPods waits for them to return.

If audio sounds pitched up or down on one pair, check the sample rates shown in the menu. Devices with matching sample rates generally work best together. The crown icon lets you choose which device supplies the master clock.
