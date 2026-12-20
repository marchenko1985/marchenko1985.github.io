# Converting UTC meeting times to Kyiv time

For an invitation, GMT and UTC both mean a zero offset. UTC stays fixed. Kyiv's offset depends on the date.

In 2012, Kyiv used Eastern European Time (EET, UTC+2) in winter and Eastern European Summer Time (EEST, UTC+3) in summer. On March 25 the clock jumped from 03:00 to 04:00. On October 28 it went back from 04:00 to 03:00, so a local time like 03:30 occurred twice.

| Original invitation | UTC | Kyiv |
|---|---|---|
| June 29, 2012, 12:00 Moscow time (GMT+4) | 08:00 | 11:00 EEST |
| May 31, 2012, 18:00–19:00 EEST | 15:00–16:00 | 18:00–19:00 EEST |
| May 31, 2012, 08:00–09:00 UTC | 08:00–09:00 | 11:00–12:00 EEST |

The last meeting **started at 11:00** in Kyiv. The original note gave 12:00, which was the end of the meeting. For an 08:00 UTC start in winter at UTC+2, the local start would be 10:00.

For recurring meetings, use a named time zone such as `Europe/Kyiv`. The GMT+4 offset in the Moscow example was specific to that period.
