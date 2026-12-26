# Content gaps

Written by `scripts/build_content.py`.

191 feats: animals 8, history 50, jobs 8, myths 3, nature 20, places 63, races 22, space 6, sport 11.

## Store regions with fewer than three home feats

These people still get every feat; none of them is extra local. Each addition needs two sources.

| Region | Home feats |
|---|---|
| Algeria | none |
| Bahrain | none |
| Iraq | none |
| United Arab Emirates | burj_khalifa |
| Singapore | none |
| Bosnia and Herzegovina | none |
| Croatia | dubrovnik_walls |
| Montenegro | none |
| Serbia | none |
| Czechia | charles_bridge |
| Cyprus | none |
| Israel | via_dolorosa |
| Hungary | none |
| Indonesia | borobudur_path |
| Malaysia | none |
| Poland | none |
| Romania | none |
| Russia | none |
| Ukraine | none |
| Slovakia | none |
| Thailand | none |
| Türkiye | hellespont_swim, galata_tower |
| Vietnam | none |
| Slovenia | none |
| Pakistan | none |

## Covered

| Region | Home feats |
|---|---|
| United States | 19 |
| United Kingdom | 15 |
| Canada | 5 |
| Australia | 5 |
| India | 5 |
| South Africa | 4 |
| Norway | 3 |
| Denmark | 4 |
| Finland | 3 |
| Belgium | 4 |
| Japan | 14 |
| South Korea | 6 |
| Germany | 6 |
| Austria | 3 |
| Switzerland | 3 |
| France | 9 |
| Italy | 6 |
| Spain | 4 |
| Mexico | 3 |
| Brazil | 7 |
| Portugal | 4 |
| Netherlands | 3 |
| Sweden | 3 |
| Taiwan | 4 |
| Hong Kong | 3 |
| Egypt | 3 |
| Saudi Arabia | 3 |
| China mainland | 3 |
| Greece | 14 |

## Added research

Feats whose source is not a row of `brief/data` have two sources in `source/sources-added.json`.
They were found by web search and have not been checked with the same rigour as `checked-facts.csv`.
A person should open both links before release.

## Held back

- Living athletes: see `needs-legal-review.json`. Some races are included without any names.
- Salt March, Montgomery and Selma are not feats: civil rights marches should not become trophies.
  Their comparison rows keep `share_ok` = no, so they never reach a share card.
- No Uluru feat or comparison of height: climbing it is closed and must not look like a goal.

## Numbers to revisit before release

- Rows with an `as_of` date (Mars rovers, Dead Sea) and the Comrades course, which changes each year.
- Apollo 17 rover distance: `checked-facts.csv` says 35.9 km and `comparisons.csv` says 35.7 km.
  The comparison uses 35.7; no feat uses it.
