# Kindle Train Departure Board

Turn an old jailbroken Kindle Paperwhite into an always-on e-ink train departure board.
The Kindle does everything itself over Wi-Fi: it fetches live departures, traffic-aware
driving times to each station and the current weather, then draws the board with FBInk.
No server and no PC are needed once it is set up.

```text
TRAIN DEPARTURES
Wednesday 7 October
16:32
12 C   Cloudy

READING
Driving: 9 min
TIME        DESTINATION          STATUS
17:36       London Paddington    On time
18:09       London Paddington    On time
...
```

- Two pages, each showing up to 4 departures per station to one destination.
- Tap the bottom of the screen to switch pages.
- Refreshes every 5 minutes, and straight away after a tap.
- Front light off, screensaver off, Kindle UI stopped so taps only reach the board.
- Starts by itself on boot.

## Hardware and software

Tested on a Kindle Paperwhite 3 (7th gen, firmware 5.16.2.1.1). Other jailbroken Kindles
should work with small changes (touchscreen device, screen size, backlight path).

On the Kindle you need:

- A jailbreak (this one used [LanguageBreak](https://www.mobileread.com/forums/showthread.php?t=356872)) plus the hotfix
- KUAL and MRPI
- [FBInk](https://github.com/NiLuJe/FBInk) at `/mnt/us/libkh/bin/fbink`
- USBNetwork (for SSH while setting up)
- Lua 5.1 with `cjson`, and `curl` (both were already present on this firmware)

You also need two free API keys:

| Service | Used for | Where to get it |
|---|---|---|
| National Rail Darwin (LDBWS) | Live departures | [Rail Data Marketplace](https://raildata.org.uk), "Live Departure Board" product |
| Mapbox | Driving time to each station | [Mapbox account, Tokens](https://account.mapbox.com/access-tokens/) |

Weather comes from [Open-Meteo](https://open-meteo.com), which needs no key.

## Files

| Repo file | Goes on the Kindle at | What it does |
|---|---|---|
| `display.lua` | `/mnt/us/display.lua` | Fetches trains, driving times and weather, draws the board |
| `touch.lua` | `/mnt/us/touch.lua` | Watches the touchscreen and switches page on a tap at the bottom |
| `start_train_display.sh` | `/mnt/us/start_train_display.sh` | Loads `.env`, waits for Wi-Fi, turns off light/screensaver/UI, keeps both scripts running |
| `upstart/train-display.conf` | `/etc/upstart/train-display.conf` | Starts the launcher on boot |
| `.env.example` | copy to `/mnt/us/.env` | Your API keys, home location, pages and stations |

## Install

1. **Copy the files to the Kindle.** Over SSH from the repo folder on your PC:

   ```sh
   scp display.lua touch.lua start_train_display.sh root@192.168.15.244:/mnt/us/
   scp .env.example root@192.168.15.244:/mnt/us/.env
   scp upstart/train-display.conf root@192.168.15.244:/tmp/
   ```

   (Or plug the Kindle in as a USB drive and copy the first four into its root folder.)

2. **Fill in your settings.** SSH in and edit `/mnt/us/.env` (`vi /mnt/us/.env`):
   your two API keys, your home coordinates, and the stations and destinations you want.
   See [Configuration](#configuration).

3. **Install the startup job.**

   ```sh
   chmod +x /mnt/us/start_train_display.sh
   mntroot rw
   cp /tmp/train-display.conf /etc/upstart/train-display.conf
   mntroot ro
   ```

4. **Test it by hand** with a clean environment, the way it runs on boot:

   ```sh
   env -i PATH=/usr/bin:/bin /bin/sh /mnt/us/start_train_display.sh
   ```

   The board should appear within a minute. Press Ctrl+C to stop.

5. **Make sure Wi-Fi is saved on the Kindle**, unplug USB and run `reboot`.
   About a minute after boot the board appears by itself.

## Configuration

Everything you might want to change lives in `/mnt/us/.env`:

```sh
DARWIN_API=your_darwin_api_key_here
MAPBOX_API=your_mapbox_token_here

HOME_LAT=51.0000
HOME_LON=-0.0000

PAGE1_DESTINATION="London Paddington"
PAGE1_STATIONS="RDG,SLO"
PAGE2_DESTINATION="Oxford"
PAGE2_STATIONS="RDG,DID"

RDG_NAME="READING"
RDG_LAT=51.4589
RDG_LON=-0.9718
```

- Stations use their 3-letter National Rail **CRS code**. Look one up on
  [National Rail](https://www.nationalrail.co.uk/stations/).
- Every code used in a page needs `<CODE>_NAME`, `<CODE>_LAT` and `<CODE>_LON`.
- The destination must match the name National Rail uses exactly (e.g. `London Paddington`, not `Paddington`).
- Keep the file simple: `KEY=value`, no spaces around `=`, quotes around values with spaces.

After editing, restart the board with `initctl restart train-display` (or reboot).

## Useful commands

```sh
initctl status train-display      # is it running?
initctl restart train-display     # restart after changing .env or scripts
cat /mnt/us/train_debug.txt       # launcher and Lua output / errors
ps | grep lua | grep -v grep      # should show display.lua and touch.lua
```

To get the normal Kindle back: `initctl stop train-display`, then `start lab126_gui`
(or `start framework`), or remove `/etc/upstart/train-display.conf` and reboot.

## Known limitations

- The Kindle clock is UTC and has no timezone data, so times show in UTC during BST.
- Tapping only switches pages when the tap is in the bottom area (y >= 1250).
- Touch handling and the backlight path are specific to the Paperwhite 3.

## Security

Never commit `.env`. It is listed in `.gitignore`. If a key is ever posted anywhere
public, regenerate it in the Rail Data Marketplace or Mapbox dashboard.

## Credits

- [FBInk](https://github.com/NiLuJe/FBInk) by NiLuJe for drawing to the e-ink screen
- The MobileRead community for LanguageBreak, KUAL, MRPI and USBNetwork
- Data: National Rail Enquiries (Darwin), Mapbox, Open-Meteo
