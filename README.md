# bubblebubble

A small native iPhone app for saving thoughts as bubbles. Type a thought or record a voice clip. Tap a bubble to read or play it, and drag it onto another bubble to swap their places.

## Run on your iPhone

1. On a Mac with Xcode 16 or later, open `BubbleBubble.xcodeproj` and select the `BubbleBubble` target.
2. Under **Signing & Capabilities**, select your team. Add your Apple Account in **Xcode → Settings → Apple Accounts** if you need to. If Xcode reports that the bundle identifier is unavailable, choose a unique one.
3. Connect an iPhone running iOS 17 or later, select it as the run destination, and press **Run**. You can also choose an iPhone simulator to try the board and typed capture. Use an iPhone to check the microphone and speaker.

## Try the capture flow

- Tap **Type a thought**, write a line, and tap **Save**.
- Tap **Record**, allow microphone access, and say a thought. Tap **Stop recording** to preview or save it.
- Swap two bubbles, relaunch the app, and check that both bubbles and their order are still there. Tap a bubble and use **Delete bubble** to remove it.

Thoughts and audio clips are stored on the device using SwiftData. The app has no account, sync service, or external dependencies.
