# Better inline clock

A KDE Plasma applet that shows a clock on a single line, with enhanced calendar
features and optional Google Calendar integration.

> **This is a fork** of *Better inline clock* by [Marian Arlt](mailto:marianarlt@icloud.com),
> which itself is based on the original work of [Martin Klapetek](mailto:mklapetek@kde.org).
> This fork adds **Google Calendar integration via a secret iCal URL**, contributed by
> **Kárel García Medina**.

![Screenshot](screenshots/better-inline-clock-v3.2.png)

## Features

- Inline clock display on a single line
- Configurable date and time format
- Multiple timezone support with mouse-wheel switching
- **Google Calendar integration** via the "Secret address in iCal format"
- Per-event colors parsed from the iCal feed
- Plugin system for additional calendar data
- Week number display
- Custom font, spacing and offset options

## Requirements

- KDE Plasma 5
- Qt 5 / QtQuick
- Plasma calendar components (`org.kde.plasma.calendar`)

## Installation

### From a `.plasmoid` package (recommended)

Download `better-inline-clock-<version>.plasmoid` from the
[releases page](https://github.com/karel950505/better-inline-clock/releases), then either:

- Right-click your panel/desktop → **Add Widgets** → **Install from file...** and
  select the downloaded `.plasmoid` file, **or**
- Install it from a terminal:

```bash
kpackagetool5 -t Plasma/Applet -i better-inline-clock-<version>.plasmoid
```

### From source

```bash
git clone https://github.com/karel950505/better-inline-clock.git
kpackagetool5 -t Plasma/Applet -i better-inline-clock
```

To update an existing installation from source:

```bash
kpackagetool5 -t Plasma/Applet -u better-inline-clock
```

After installing, add the widget from **Add Widgets** → **Date and Time** →
**Better inline clock**.

## Google Calendar integration

You can display events from a Google Calendar directly in the widget's agenda:

1. Open [Google Calendar](https://calendar.google.com) and go to
   **Settings** → **Integrate calendar**.
2. Copy the URL shown under **"Secret address in iCal format"**.
3. Right-click the **Better inline clock** widget and choose **Configure**.
4. Open the **Calendar** tab, paste the URL into the **Google Calendar iCal URL**
   field, and click **OK**.
5. Your events now appear in the agenda view, refreshed automatically every
   15 minutes.

### Security note

The "Secret address in iCal format" grants **read access to your calendar to
anyone who has the URL**. It is stored in **plaintext** in your local Plasma
configuration (`~/.config/plasma-org.kde.plasma.desktop-appletsrc`). Treat it
like a password:

- Do not share your Plasma config file or screenshots that show the URL.
- To revoke access, use **Reset** next to the secret address in Google Calendar.

## Configuration

Right-click the widget and choose **Configure**:

- **Appearance** — font family, size, weight, style, date format, timezone display
- **Calendar** — week numbers, borders, enabled calendar plugins, Google Calendar iCal URL
- **Time Zones** — multiple time zones and mouse-wheel navigation
- **Advanced** — custom spacing/offset, 12/24-hour format, separator visibility

## Uninstall

```bash
kpackagetool5 -t Plasma/Applet -r org.kde.plasma.betterinlineclock
```

## License

Licensed under the **GNU General Public License v3.0 or later**
(GPL-3.0-or-later). See [LICENSE.md](LICENSE.md).

## Credits

- Original author: Martin Klapetek &lt;mklapetek@kde.org&gt;
- Changes: Marian Arlt &lt;marianarlt@icloud.com&gt;
- Google Calendar iCal integration (this fork): Kárel García Medina
  &lt;karelporquenohaymasnada@gmail.com&gt;

See [AUTHORS](AUTHORS) and [CREDITS](CREDITS) for details.
