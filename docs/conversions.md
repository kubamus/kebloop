# Calculator conversions and date calculations

The launcher evaluates conversions and date calculations inline. Select the result and press Return to copy it. Conversion and date results include their unit or date in the copied text. Type a conversion directly in search or open **Convert Currency and Units** for a dedicated input.

## Unit conversions

Write a number, a unit, and `to`, `in`, or `as` followed by the destination unit:

```text
12 km to mi
5 kilograms in pounds
32 °F to °C
1 MB as MiB
1/2 cup to tbsp
60 mph to km/h
100 psi to bar
100 ft² to m²
8 L/100km to mpg
```

Leave out the number to convert one unit: `kg to lbs` shows `1 kg = 2.20462262185 lb`.

Leave out the target to use the unit's usual counterpart: `100kg` shows pounds, `10 lbs` shows kilograms, and `20 °C` shows Fahrenheit. Less common units need an explicit target, as do the short names `d`, `k`, `s`, `t`, `w`, `n`, and `j`, so that searches such as `3d` or `4k` are left alone.

Unit names are case-insensitive except for data-unit symbols. You can use singular or plural names for the listed units.

| Dimension | Supported units and common aliases |
| --- | --- |
| Length | `m`, meter/metre; `km`, kilometer/kilometre; `cm`, centimeter/centimetre; `mm`, millimeter/millimetre; `µm`/`um`, micrometer/micrometre/micron; `nm`, nanometer/nanometre; `mi`, mile; `yd`, yard; `ft`, foot/feet; `in`, inch/inches (`inchs` is also accepted); `dm`; `nmi`, nautical mile; `au`; `ly`, light year |
| Mass | `g`, gram; `kg`, kilogram; `mg`, milligram; `µg`/`ug`/`mcg`, microgram; `lb`/`lbs`, pound; `oz`, ounce; `st`, stone; `dag`/`dkg`, decagram; `t`, tonne/metric ton; `ton` (US short ton), `imp ton` (long ton); `ct`, carat; `gr`, grain |
| Temperature | `°C`/`C`, Celsius/centigrade; `°F`/`F`, Fahrenheit; `K`, kelvin |
| Data | Bits and bytes from base through peta: `b`/`B`, `kb`/`kB`, `Mb`/`MB`, `Gb`/`GB`, `Tb`/`TB`, plus binary `Kib`/`KiB`, `Mib`/`MiB`, `Gib`/`GiB`, `Tib`/`TiB`, and `Pib`/`PiB`. Full names such as `byte`, `megabyte`, and `mebibit` are also accepted. |
| Data rate | `bps`, `kbps`, `Mbps`, `Gbps`, `Tbps` in any case, plus any data symbol followed by `/s`, such as `MB/s` or `Mb/s` |
| Volume | `mL`, `cL`, `dL`, `L`, `cm³`/`cc`, `m³`, `in³`, `ft³`, `yd³`, `tsp`, `tbsp`, `fl oz`, `cup`, `pt`, `qt`, `gal`; unqualified cooking measures use US customary units. |
| Speed | `m/s`, `km/h`/`kph`, `mph`, knots, `ft/s`, `km/s` |
| Pressure | `Pa`, `hPa`, `kPa`, `MPa`, `bar`, `mbar`, `atm`, `psi`, `mmHg`, `Torr`, `inHg` |
| Energy | `J`, `kJ`, `MJ`, `cal`, `kcal`, `Wh`, `kWh`, `MWh`, `BTU`, `eV`. A food “Calorie” is a `kcal`. |
| Power | `W`, `kW`, `MW`, `GW`, `hp` (mechanical), `PS`/metric hp, `BTU/h` |
| Force | `N`, `kgf`, `lbf`, kilonewton (`kN` means knots) |
| Torque | `N·m`/`N m`, `kgf·m`, `lb ft`/`ft lb`. `Nm` without a space means nanometers. |
| Frequency | `Hz`, `kHz`, `MHz`, `GHz`, `rpm` |
| Angle | `°`/`deg`, `rad`, `gon`, turn, `arcmin`, `arcsec` |
| Fuel economy | `L/100 km`, `km/L`, `mpg` (US), `imp mpg` |
| Area | `m²`, `mm²`, `cm²`, `km²`, `in²`, `ft²`, `yd²`, square units, hectares, acres |
| Duration | `ms`, `s`/`sec`, `min`, `h`/`hr`, `d`, and `wk`, with singular and plural names. A day is 24 hours and a week is 7 days. Also `ns`, `µs`, `mo`, and `yr`; a year averages 365.2425 days and a month is one twelfth of that. |

Data symbols are case-sensitive: `b` means bit and `B` means byte; `MB` is a decimal megabyte, while `MiB` is a binary mebibyte. Temperature conversions include the Fahrenheit and Celsius offsets and reject values below absolute zero. Units from different dimensions cannot be converted to each other.

Durations can be converted with the same syntax, for example `90 minutes to hours` or `2 weeks in seconds`. You can add or subtract quantities that use different units from the same dimension; the result uses the first unit:

```text
2 km + 300 m
1 hour + 30 minutes
3 ft - 4 in
```

Mixed-unit arithmetic supports addition and subtraction. It does not combine absolute temperatures or fuel economy values.

A comma or a period can be used as the decimal mark in conversion input. A comma is always decimal input (`1,5 km` means one and a half kilometers); grouping separators are not accepted. The displayed decimal mark follows the current locale. Existing arithmetic expressions keep their current parsing and output behavior.

## Date calculations

Use ISO dates when you want an unambiguous date. The calculator supports date differences, date addition, and the relative values `now`, `today`, `tomorrow`, and `yesterday`. Typing `today` alone shows the local date; `now` shows the local date and time to the second. Times use a 24-hour clock:

```text
today
now
now + 1 day
3days from now
3day from today
in 90min
today + 45s
days between 2026-10-12 and 2026-10-20
date difference between 2026-10-12 and 2026-10-20
2026-10-12 to 2026-10-20
today + 10 days
2026-01-31 + 1 month
2026-03-07 12:00 + 1 day
in 3 weeks
3 days from now
3 days from today
```

Date offsets accept compact or spaced amounts and these units: seconds (`second(s)`, `sec(s)`, `s`), minutes (`minute(s)`, `min(s)`, `m`), hours (`hour(s)`, `hr(s)`, `h`), days (`day(s)`, `d`), weeks (`week(s)`, `w`, `wk`), months (`month(s)`, `mo`, `mth`), and years (`year(s)`, `y`, `yr`). Here `m` means minutes; use `mo` or `mth` for months. Offsets work with `now` and `today`, with `x units from now/today`, and with `in xunits`. For example, `now + 2h`, `1day from now`, and `today - 30min` are valid. `today` is local midnight, and sub-day offsets from it show a clock time. `from now` starts at the current instant. `in` keeps calendar-day/week/month/year calculations anchored to today's local midnight and starts second/minute/hour durations at the current instant.

Second, minute, and hour offsets use elapsed time. Day, week, month, and year offsets use Gregorian calendar arithmetic, retaining the local clock time when the starting value is `now` or already includes a time. Month addition follows Foundation calendar rules for dates near the end of a month. Calendar offsets accept whole numbers; fractional amounts are rejected. Results must fall within Gregorian years 1–9999; overflowing numbers and offsets outside that range report an error instead of returning today.

The calculator accepts `YYYY-MM-DD`, local ISO date-times such as `YYYY-MM-DD HH:mm[:ss]`, ISO-8601 timestamps with `Z` or a numeric offset, and the current locale's numeric short-date order with a four-digit year. For example, `01/02/2026` means January 2 in an `en_US` locale and February 1 in an `en_GB` locale. Use `2026-02-01` when the locale interpretation is uncertain.

Dates without an offset use the current time zone. Offset timestamps are instants; the calculator converts them to the current time zone before date arithmetic. Differences count calendar-day boundaries and can be negative. A spring daylight-saving day still counts as one calendar day even when it is 23 hours long. The current system locale and time zone control date input and displayed date format.

## Time zones

Show the current time in a named zone, or convert a clock time between named zones:

```text
time in Tokyo
9:30 AM in New York to London
17:00 Warsaw to Tokyo
9 AM PST to CET
```

Time-only conversions use the current date in the source zone so daylight-saving rules are applied for that date. The result includes the destination date, local time, zone name, and GMT offset. Common city names and abbreviations are recognized, including New York, Los Angeles, London, Warsaw, Tokyo, and Sydney; an IANA identifier such as `America/New_York` also works.

## Currency conversions

Currency queries use the same `to`, `in`, or `as` syntax:

```text
100 USD to EUR
$50 in PLN
€20 to dollars
100 yen to USD
```

ISO currency codes are supported for USD, EUR, GBP, JPY, CNY, CAD, AUD, NZD, CHF, PLN, SEK, NOK, DKK, CZK, HUF, RON, BGN, TRY, INR, SGD, HKD, KRW, MXN, BRL, ZAR, RUB, THB, IDR, MYR, PHP, ILS, AED, SAR, TWD, ISK, UAH, and VND. Common currency names and symbols are accepted; `$` means USD, `€` means EUR, and `£` means GBP. Use an ISO code when a symbol could refer to more than one currency.

Rates come from [Frankfurter](https://frankfurter.dev/), which publishes daily mid-market reference rates. Kebloop requests only the currency pair in the query, caches at most 64 pairs, refreshes a cached pair after 24 hours, and retains observations for up to 30 days for offline use. Every conversion shows the provider's rate date; a stale saved rate is marked `cached`. The displayed note is not included when you copy the converted amount. If no saved rate exists and the request cannot complete, the calculator reports that a connection is needed. Rate lookup runs asynchronously and does not wait in the typing path.
