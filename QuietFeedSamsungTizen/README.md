# QuietFeed for Samsung TV (Tizen)

Two parts, because Samsung doesn't let one app change what another shows:

| Part | What it is |
|---|---|
| **The app** (this folder) | The Sapphire home screen: Home, Blocking, Stats, Library and Settings. Opens each platform's own TV app |
| **`youtube-module/`** | Shorts and ad filters, Continue and Watch Later inside YouTube's TV interface. Runs in TizenBrew, a third-party app |

Needs a 2018 or newer Samsung TV (Tizen 4).

## Using the remote

- **OK** opens or selects. **Hold OK** on an app for its options: open, star, remove.
- **Channel up / down** move a screenful at a time (so do rewind and fast forward).
- **Play** on Home opens the last app you used.
- **Back** goes to the tabs, then Home, then asks to exit.

## Differences from Fire TV

- No Filters tab: this app can't filter what it opens. The switches are in the YouTube module's menu.
- Stats counts opens, not minutes. Samsung doesn't tell an app how long another one was used.
- Library shows favorites and recently used platforms. YouTube videos are in the module's menu; the two can't share data.
- Social sites without a TV app open in the TV's web browser, unfiltered.

## Install the app

You need a computer on the same network as the TV, a free Samsung account, and Tizen Studio with the **TV Extensions** and **Samsung Certificate Extension** (Package Manager).

1. On the TV open **Apps**, press **1 2 3 4 5**, turn **Developer mode** on, enter the computer's IP address, and restart the TV.
2. In Tizen Studio open **Device Manager**, scan, and connect the TV.
3. In **Certificate Manager** create a **Samsung** certificate (type TV). It reads the connected TV's ID.
4. **File → Import → Tizen → Tizen Project**, choose this folder, then **Run As → Tizen Web Application**.

A certificate only works for the TVs it was made for. `releases/QuietFeed-SamsungTV.wgt` is therefore unsigned: Apps2Samsung (https://github.com/Apps2Samsung/Apps2Samsung/releases) can sign and install it for your TV without Tizen Studio.

## Install the YouTube module

1. Install TizenBrew on the TV: https://github.com/reisxd/TizenBrew/blob/main/docs/README.md
2. TizenBrew loads modules from npm (or a public GitHub repository), so publish `youtube-module/` first: `npm publish` in that folder, under a name you own.
3. Add that name in TizenBrew's module manager and open **QuietFeed YouTube**.

**Channel up** opens QuietFeed's menu, and closes it again. Green works too on remotes that have it.

After changing `src/`, the shared filter engine or `History.js`, run `node build.js`.

After changing the app, rebuild the package from this folder: `zip -rX releases/QuietFeed-SamsungTV.wgt config.xml index.html icon.png css js images`.

## How it finds apps

By name among the installed apps, then by the ids in `js/platforms.js`. If one doesn't open, add its on-screen name to that platform's `names`.
