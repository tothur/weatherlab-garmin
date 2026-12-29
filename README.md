# WeatherLab for Garmin epix (Gen 2)

An English and Hungarian Connect IQ watch app for the 416 × 416 epix (Gen 2). Five screens cover the forecast overview, temperature and precipitation, wind, hourly UV with sunrise and sunset, and 15 days in five-day groups.

**Experimental forecast. Never use it for safety decisions.** This is model output, not an observation or warning service.

## Install

Download [WeatherLab.prg](https://github.com/tothur/weatherlab-garmin/releases/latest/download/WeatherLab.prg) and copy it over USB to `GARMIN/APPS` on the watch. Disconnect and open WeatherLab from the apps list. On macOS use an MTP-capable file transfer client if the watch does not appear in Finder. Use current watch firmware with Connect IQ 4.2.1 or later and a connected phone running Garmin Connect for downloads.

## Glance

Open WeatherLab once to select a place or acquire GPS. Add WeatherLab to the watch’s glance loop. The glance shows the last selected place, forecast time in that place, temperature, condition, wind speed and six-hour precipitation. Select it to open the full app and update your GPS location.

The glance uses cached data first. When shown, it checks for a new forecast if the last successful download is at least three hours old. Failed attempts are limited to once every 15 minutes per point. It never starts GPS. **Old data / Régi adat** marks a run older than 36 hours. If there is no usable forecast, press START to open WeatherLab.

[Beta package](https://github.com/tothur/weatherlab-garmin/releases/latest/download/WeatherLabBeta.iq) · [iPad upload kit](https://github.com/tothur/weatherlab-garmin/releases/latest/download/WeatherLab-iPad.zip)

## Language

WeatherLab uses Hungarian on Hungarian watches and English on all other watches by default. From the overview press **START → Language / Nyelv** to select **English**, **Magyar**, or **Watch setting / Óra nyelve**. The saved choice applies to the app and glance. Metric units and 24-hour times stay the same.

## Controls

- **UP / DOWN** or vertical swipe switches screens.
- Tap the city heading on any screen to open **Location / Helyszín** directly. While waiting for the first forecast, **START** also opens Location. Choose **Search / Keresés** and type a city or part of its name. Short queries show a limited list, so add letters as needed. A manual selection persists. Choose **Current location / Jelenlegi hely** to resume GPS on launch.
- Tap the large temperature to toggle the estimated feels-like temperature in shade. Tap again to restore the normal reading.
- Press **START** on the overview or hold **UP/MENU** on any screen for **Settings / Beállítások**. Choose **Location / Helyszín**, **Information / Információ** or **Language / Nyelv**.
- In Location, choose **Save favourite / Mentés** to save the displayed location. Saved places replace the starter list. Select a saved place and choose **Remove favourite / Kedvenc törlése** to remove it. **Information / Információ** shows model initialization and the most recent successful forecast download in UTC.
- **START** on any detail screen toggles browsing with UP / DOWN. Press **START** again to stop browsing and keep the selected time. Press **BACK** or tap or hold **NOW / MOST** at the bottom to return to the current forecast on the same screen. BACK exits normally when already current and outside browsing mode. The watch follows the clock at six-hour boundaries unless a different time is selected. Horizontal swipes step by six hours on the overview, trend and wind pages, one day on UV, or five days on the outlook. A raised +1 indicates the next local date.
- The first launch waits up to 30 seconds for GPS. You can pick a city while waiting. The last matching download is cached. **No GPS / Nincs GPS** means no fix, **Offline** means a refresh failed, and **Old data / Régi adat** means the model initialization is over 36 hours old. Reopen to refresh.

GPS matching happens on the watch. Within 44–54° N and 8–26° E the nearest model point supplies the weather and the closest catalog place supplies the name and time zone. Elsewhere the nearest supported city supplies both, which may be far away. The request to GitHub Pages identifies a model grid point, which reveals the approximate area. Raw GPS coordinates stay on the watch.

## Wind, feels-like temperature and UV

Wind is the 10 m forecast in km/h. Bearings and names give the source direction and arrows show downwind flow. The [shade apparent temperature](https://etrp.wmo.int/pluginfile.php/14647/mod_resource/content/1/heat%20stress%20activity.pdf#page=39) combines temperature, vapour pressure from dew point and wind speed. It excludes direct sun.

Opening UV requests a single local day of hourly UV index and sunrise/sunset from [Open-Meteo](https://open-meteo.com/) ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)). The request uses catalog coordinates for cities or model coordinates for regional GPS points. The graph shows the peak hourly forecast and its first occurrence. Bar heights scale to the day. Incomplete days show **UV unavailable / Nincs UV-adat**. The most recent complete day has a separate three-hour cache. A failed refresh can show a matching saved day for up to 24 hours, labelled **cached / mentett**. This feed is independent of WeatherLab downloads.

## Forecast conventions

The overview opens at the next available six-hour endpoint. Temperatures are in °C and precipitation in mm of water equivalent accumulated over the preceding six hours. Times are local to the selected place. The chart and daily outlook group samples by WeatherLab's UTC forecast day (06, 12, 18 and 00 UTC the following day). The outlook day label uses the local date at 12 UTC. Daily ranges use the lowest and highest of these four samples, so extremes between samples can be missed. Daily precipitation sums all four intervals.

Data from [WeatherLab](https://tothur.github.io/Weather-Lab/), using locally run ECMWF AIFS Single 2.0 and [ECMWF Open Data](https://www.ecmwf.int/en/forecasts/datasets/open-data) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The exporter decodes, rounds and groups forecasts and derives condition labels. The logo and place catalog come from WeatherLab.

## Build and update

The checked-in catalog is sufficient for a normal build. Set CIQ_HOME to the SDK root and CIQ_KEY to your own signing key, or use the macOS defaults in build.sh. Install the epix2 device in SDK Manager.

```sh
./build.sh --unit-test
connectiq
monkeydo bin/WeatherLab.prg epix2 -t
./build.sh -r
./build-beta.sh
```

The [forecast workflow](https://github.com/tothur/weatherlab-garmin/actions/workflows/forecast.yml) checks the public core.gz several times daily. A successful export replaces the Pages site. Scheduled checks skip unchanged cycles. Check [cycle.json](https://tothur.github.io/weatherlab-garmin/cycle.json) for the initialization in YYYYMMDDHH UTC and point count. Manually dispatch the workflow to republish a corrected cycle.

Regenerate the embedded catalog when supported places or grid geometry change, then rebuild the app. Use Python 3.9+ with IANA time zone data.

```sh
curl -fsSL https://tothur.github.io/Weather-Lab/core.gz -o core.gz
python3 tools/feed.py core.gz --catalog
```
