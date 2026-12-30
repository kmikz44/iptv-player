# IPTV Player (personal)

A simple personal iOS IPTV player. Load your own M3U/M3U8 playlist URL, browse channels by group, search, favourite, and play HLS streams with AVPlayer.

This app contains no channels or content. Use a playlist you have the rights to watch.

## Build the IPA
Push this repo to GitHub. The GitHub Actions workflow (`.github/workflows/build-ipa.yml`) builds an unsigned `IPTVPlayer.ipa` on a macOS runner and uploads it as a build artifact.

## Install
Download the IPA artifact, then sign/install it with AltStore or SideStore using your Apple ID (free account: re-sign every 7 days, max 3 sideloaded apps), or with a paid Apple Developer certificate.
