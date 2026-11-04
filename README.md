# teslausb

## This fork

A personal fork of [marcone/teslausb](https://github.com/marcone/teslausb) with a redesigned web UI. Setup installs this fork by default (`REPO` defaults to `dansantee`), turns off Wi-Fi power saving and disables ModemManager. It also loads only `dwc2` at boot, without upstream's temporary `g_ether` network device, because a 2021 Model 3 wouldn't pick up the drive after that swap, and it stops sshd marking its traffic as background priority, which some Wi-Fi access points starve. To install it:

1. Flash Raspberry Pi OS Lite (32-bit, Bookworm) with Raspberry Pi Imager, setting the hostname, Wi-Fi (tick "hidden" for a hidden network), user and SSH in its OS customization.
2. Copy your filled-in [teslausb_setup_variables.conf](pi-gen-sources/00-teslausb-tweaks/files/teslausb_setup_variables.conf.sample) to the card's boot partition.
3. Boot the Pi, log in, and run `curl -fsSL https://raw.githubusercontent.com/dansantee/teslausb/main-dev/setup/generic/install.sh | sudo bash`. It shrinks the root partition and reboots by itself, and finishes its prep once the Pi is back up.
4. Reboot (`sudo reboot`). Setup then runs on its own, about 10 minutes on a Pi Zero 2 W, and reboots when finished.

There's no `no-snapshots` branch in this fork, so keep `SNAPSHOTS_ENABLED` at its default.

## Intro

Raspberry Pi and other [SBCs](## "Single Board Computers") can emulate a USB drive, so can act as a drive for your Tesla to write dashcam footage to. Because the SBC has full access to the emulated drive, it can:

- automatically copy the recordings to an archive server when you get home
- hold both dashcam recordings and music files
- automatically repair filesystem corruption produced by the Tesla's current failure to properly dismount the USB drives before cutting power to the USB ports
- serve up a web UI to view or download the recordings
- retain more than one hour of RecentClips (assuming large enough storage)

This video (not mine) has a nice overview of teslausb and how to install it:

[![teslausb intro and installation](http://img.youtube.com/vi/ETs6r1vKTO8/0.jpg)](http://www.youtube.com/watch?v=ETs6r1vKTO8 "teslausb intro and installation")

If you are interested in having more detailed information about how TeslaUsb works, have a look into the [wiki](https://github.com/marcone/teslausb/wiki).

## Prerequisites

### Assumptions

- You park in range of your wireless network.
- Your wireless network is configured with WPA2 PSK access.

### Hardware

Required:

- [A Raspberry Pi or other SBC that supports USB OTG](https://github.com/marcone/teslausb/wiki/Hardware).
- A Micro SD card, at least 64 GB in size, and an adapter (if necessary) to connect the card to your computer.
- Cable(s) to connect the SBC to the Tesla (USB A/Micro B cable for the Pi Zero, USB A/C cable for the Pi 4 and 5, other SBCs vary)

Optional:

- A case and/or cooler for the SBC. For the Raspberry Pi 4 I like the ["armor case"](https://www.amazon.com/s?k=Raspberry+Pi+4+Armor+Case) (available with or without fans), which appears to do a good job of protecting the Pi while keeping it cool.
- USB Splitter if you don't want to lose a front USB port. [The Onvian Splitter](https://www.amazon.com/gp/product/B01KX4TKH6) has been reported working by multiple people on reddit. Some SBCs require separate power and data connection, so may require a splitter or a USB hub to connect to the car.

## Installing

To install teslausb on a Raspberry Pi, it is recommended to use the [prebuilt image](https://github.com/marcone/teslausb/releases) and [one step setup instructions](doc/OneStepSetup.md). For other SBCs, start [here](https://github.com/marcone/teslausb/wiki/Installation)

## Contributing

You're welcome to contribute to this repo by submitting pull requests and creating issues.
For pull requests, please split complex changes into multiple pull requests when feasible, and follow the existing code style.

## Meta

This repo contains steps and scripts originally from [this thread on Reddit](https://www.reddit.com/r/teslamotors/comments/9m9gyk/build_a_smart_usb_drive_for_your_tesla_dash_cam/)

Many people in that thread suggested that the scripts be hosted on GitHub but the author didn't seem interested in making that happen, so GitHub user "cimryan" hosted the scripts on GitHub with the Reddit user's permission.
