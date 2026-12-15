---
title: Settings
description: A reference for all seeleseek settings and configuration options.
order: 6
section: guide
---

## Open the Settings

Press **⌘9**, or use the sidebar. The settings show in tabs on the left sidebar.

## Profile

Configure the profile that other users see:

- The profile description text
- The profile picture
- The app shows your buddy count and your shared file count automatically

## General

### Downloads
- **Download Location** — The folder for completed files.
- **Incomplete Files** — The folder for partial downloads.
- **Folder Structure** — The structure for downloaded files. See [Downloads and Transfers](/docs/guide/transfers).

### Search
- **Max Results** — The app stops the collection of results at this limit. 0 is no limit. The default is 500.

### Startup
- **Launch at login** — Starts seeleseek when you log in to macOS.
- **Show in menu bar** — Adds an icon to the menu bar. The default is on.

## Network

### Connection
- **Listen Port** — The port for incoming peer connections. The range is 1024 to 65535. The default is 2234.
- **Enable UPnP** — Configures the router port forwarding automatically. The default is on.

Change **Listen Port** and click **Apply** to reconnect. If the change fails, seeleseek displays the error and attempts to restore the previous port.

For a VPN with port forwarding, use the active port assigned by the VPN and disable **Enable UPnP**. Update the listen port whenever the VPN assigns a different port.

### Transfer Slots
- **Max Upload Slots** — The number of parallel uploads. 1 to 20. The default is 5.

### Speed Limits
- **Upload Limit** — The maximum speed of all uploads together, in KB/s. 0 is no limit. The default is 0.
- **Download Limit** — The maximum speed of all downloads together, in KB/s. 0 is no limit. The default is 0.

## Shares

See [Share Files](/docs/guide/sharing) for the configuration of shared folders.

## Metadata

### Downloads
- **Set album art as folder icon** — Uses the album art of a download as the macOS folder icon. The default is on.

## Chat

- **Show join/leave messages** — Shows a message when a user comes into a room or goes out of a room. The default is on.

## Notifications

### General
- **Enable notifications** — Shows macOS notifications. The default is on.
- **Play notification sound** — Plays a sound with each notification. The default is on.
- **Only when app is in background** — Stops notifications when seeleseek is the active app. The default is off.
- **Notification sound** — A selection of 15 macOS sounds (Default, Basso, Blow, Bottle, Frog, Funk, Glass, Hero, Morse, Ping, Pop, Purr, Sosumi, Submarine, Tink).

### Notification Events
- **Download completed** — The default is on.
- **Upload completed** — The default is off.
- **Private messages** — The default is on.

## Privacy

### Visibility
- **Allow users to browse my files** — Other users can see your share tree. When this setting is off, other users get an empty list. Search results and downloads are not affected. The default is on.

### Search Responses
- **Respond to search requests** — Your files show in the searches of other users. The default is on.
- **Min query length** — 1 to 20 characters. The default is 3.
- **Max results per response** — 0 to 500. The default is 50.

### Blocklist
Block users by username. A reason is optional. A blocked user cannot interact with you. The list below the controls shows the blocked users. You can manage the list there.

### Leech Detection
This function finds users who download files from you but do not share a sufficient number of files. seeleseek checks the share counts of a user when the user requests a file from you. Buddies are not checked. If the server reports zero shares, seeleseek browses the user to confirm before it flags the user.

- **Enable Leech Detection** — The default is off.
- **Minimum shared files** — The default is 10.
- **Minimum shared folders** — The default is 1.
- **Action** — Ignore (track only), Warn (show in UI), Send message, Deny downloads, or Block user. Warn shows a warning icon on the uploads of the user and adds an event to the Activity tab. Send message sends the custom message one time, after the first upload to the user is complete. Deny downloads refuses the file requests of the user.
- **Custom message** — The message that the app sends. Use `%files%` and `%folders%` to insert the thresholds.
- **Detected Leechers** — The list of the users that the app flagged. The list persists between sessions. Use **Forget** to remove a user from the list, **Block** to add the user to the blocklist, or **Clear** to empty the list.

## Diagnostics

This tab has diagnostic tools and logs. Use them to find the causes of connection and transfer problems.

## Update

Find and install seeleseek updates.

## About

This tab shows the version, the credits, and links.
