# Sentri (Dasaka) localization string table (draft)

**Status:** draft, 2026-12-13. Covers UI labels in **English (`en`)**, **Filipino (`fil`)**, and
**Bisaya / Cebuano (`ceb`)** required by `Analysis/business-logic-v1.1.md` (Layer 6, `BR24`) and
`Development/handoff/android-acceptance.md` (`AC-52`).

**Scope:** Labels only (not user-generated text; there is no free text in MVP reports).
Maps directly to Android resource files in `silver-sentinel-android`:
- `app/src/main/res/values/strings.xml` (`en`, default)
- `app/src/main/res/values-fil/strings.xml` (`fil`)
- `app/src/main/res/values-ceb/strings.xml` (`ceb`)

> **Review note:** Native Filipino and Bisaya speakers on the team should verify regional phrasing
> for Ormoc–Baybay commuters before M5 sign-off.

---

## Navigation & screen titles

| Resource key | English (`en`) | Filipino (`fil`) | Bisaya (`ceb`) | Screen |
|---|---|---|---|---|
| `app_name` | Sentri | Sentri | Sentri | Global |
| `nav_routes` | Routes | Mga Ruta | Mga Ruta | Bottom nav |
| `nav_saved` | Saved | Naka-save | Gi-save | Bottom nav |
| `nav_account` | Account | Account | Account | Bottom nav |
| `title_submit_report` | Submit report | Magpadala ng ulat | Ipadala ang report | S3 |
| `title_sign_in` | Sign in & privacy | Mag-sign in at privacy | Pag-sign in ug privacy | S5 |
| `tab_live` | Live | Live | Live | S2 |
| `tab_schedules` | Schedules | Iskedyul | Eskedyul | S2 |
| `tab_fares` | Fares | Pamasahe | Plete | S2 |

## Browsing, search & offline states

| Resource key | English (`en`) | Filipino (`fil`) | Bisaya (`ceb`) | Screen |
|---|---|---|---|---|
| `search_routes_hint` | Search route or stop... | Maghanap ng ruta o hintuan... | Pangita og ruta o hunonganan... | S1 |
| `section_pilot_routes` | Pilot corridor routes | Mga ruta sa corridor | Mga ruta sa corridor | S1 |
| `label_stops_count` | %1$d stops | %1$d na hintuan | %1$d ka hunonganan | S1, S2 |
| `offline_banner_cached` | Offline — last updated %1$s | Offline — huling update %1$s | Offline — kataposang update %1$s | S1, S2 |
| `label_auto_updates` | Auto-updates every 45 s | Kusang nag-a-update kada 45 s | Awtomatikong mo-update kada 45 s | S2 |
| `state_loading` | Loading... | Naglo-load... | Nag-load... | Shared |
| `state_empty_routes` | No matching routes found | Walang nahanap na ruta | Walang nakit-an nga ruta | S1 |
| `state_error_generic` | Could not load data | Hindi ma-load ang data | Dili ma-load ang data | Shared |
| `action_retry` | Retry | Subukan muli | Sulayi pag-usab | Shared |

## Status, confidence & live fallback labels

| Resource key | English (`en`) | Filipino (`fil`) | Bisaya (`ceb`) | Screen |
|---|---|---|---|---|
| `status_verified` | Verified | Beripikado | Napamatud-an | S1, S2 |
| `status_unconfirmed` | Unconfirmed | Hindi pa kumpirmado | Wala pa makumpirma | S1, S2 |
| `status_stale` | Stale | Luma na | Karaan na | S2 |
| `status_location_unverified` | Location not verified | Hindi beripikado ang lokasyon | Wala mapamatud-i ang lokasyon | S2, S3 |
| `confidence_low` | Low | Mababa | Ubos | S2 |
| `confidence_medium` | Medium | Katamtaman | Tunga-tunga | S2 |
| `confidence_high` | High | Mataas | Taas | S2 |
| `label_reported_ago` | Reported %1$s ago | Iniulat %1$s ang nakalipas | Gi-report %1$s ang milabay | S2 |
| `label_stale_fallback_schedule` | No fresh report. Showing baseline schedule | Walang bagong ulat. Ipinapakita ang karaniwang iskedyul | Walay bag-ong report. Gipakita ang naandang eskedyul | S2 |
| `label_stale_fallback_fare` | No fresh fare report. Showing last known fare | Walang bagong ulat ng pamasahe. Ipinapakita ang huling alam na pamasahe | Walay bag-ong report sa plete. Gipakita ang kataposang nahibaloan nga plete | S2 |

## Report form & fixed button options

| Resource key | English (`en`) | Filipino (`fil`) | Bisaya (`ceb`) | Screen |
|---|---|---|---|---|
| `action_report` | Report | Mag-ulat | I-report | S2 |
| `label_route` | Route | Ruta | Ruta | S3 |
| `label_bus_type_required` | Bus type (required) | Uri ng bus (kailangan) | Klase sa bus (kinahanglan) | S3 |
| `label_report_type` | Report type | Uri ng ulat | Klase sa report | S3 |
| `label_stop` | Stop | Hintuan | Hunonganan | S3 |
| `report_type_arrival` | Arrival | Pagdating | Pag-abot | S3 |
| `report_type_occupancy` | Occupancy | Laman ng bus | Puno ba ang bus | S3 |
| `report_type_fare` | Fare | Pamasahe | Plete | S3 |
| `arrival_arrived_now` | Arrived now | Dumating na ngayon | Niabot na karon | S2, S3 |
| `arrival_delayed` | Delayed | Naantala | Nalangan | S2, S3 |
| `arrival_not_coming` | Not coming | Hindi darating | Dili moabot | S2, S3 |
| `occupancy_seats_available` | Seats available | May bakanteng upuan | Naa pay lingkoranan | S2, S3 |
| `occupancy_standing_only` | Standing room only | Tayuan na lang | Tindog na lang | S2, S3 |
| `occupancy_full` | Full | Puno na | Puno na | S2, S3 |
| `fare_class_regular` | Regular | Regular | Regular | S2, S3 |
| `fare_class_discounted` | Discounted (Student/Senior/PWD) | May diskwento (Estudyante/Senior/PWD) | May diskwento (Estudyante/Senior/PWD) | S2, S3 |
| `action_send_report` | Send report | Ipadala ang ulat | Ipadala ang report | S3 |
| `action_submit_stop_list` | Submit using stop list | Ipadala gamit ang listahan ng hintuan | Ipadala gamit ang lista sa hunonganan | S3 |

## Responses & send states

| Resource key | English (`en`) | Filipino (`fil`) | Bisaya (`ceb`) | Screen |
|---|---|---|---|---|
| `prompt_still_true` | Still true? | Totoo pa ba ito? | Tinuod pa ba ni? | S2 |
| `action_still_true` | Still true | Totoo pa | Tinuod pa | S2 |
| `action_wrong` | Wrong | Mali | Sayop | S2 |
| `action_flag` | Flag | I-flag | I-flag | S2 |
| `send_state_sending` | Sending... | Ipinapadala... | Gipadala... | S3 |
| `send_state_sent` | Sent | Naipadala na | Napadala na | S3 |
| `send_state_not_sent` | Not sent | Hindi naipadala | Wala mapadala | S3 |
| `send_state_waiting_signal` | Waiting for signal | Naghihintay ng signal | Naghulat og signal | S3 |
| `send_state_discarded` | Queued report expired after 5 minutes | Nag-expire ang nakapilang ulat pagkatapos ng 5 minuto | Na-expire ang gipaabot nga report human sa 5 ka minuto | S3 |

## Sign-in, consent & account

| Resource key | English (`en`) | Filipino (`fil`) | Bisaya (`ceb`) | Screen |
|---|---|---|---|---|
| `action_google_sign_in` | Continue with Google | Magpatuloy gamit ang Google | Padayon gamit ang Google | S4, S5, S6 |
| `action_accept_consent` | Accept & Continue | Tanggapin at Magpatuloy | Dawata ug Padayon | S5 |
| `label_language` | Language (UI labels) | Wika (Mga label ng UI) | Pinulongan (Mga label sa UI) | S6 |
| `status_account_suspended` | Account suspended | Suspendido ang account | Gisuspenso ang account | S6 |
| `status_account_deletion` | Account deletion pending | Nakatakda nang burahin ang account | Naka-iskedyul nga papason ang account | S6 |
| `action_sign_out` | Sign out | Mag-sign out | Mag-sign out | S6 |
| `action_delete_account` | Delete my account | Burahin ang aking account | Papasa ang akong account | S6 |

## API error messages (`AC-46`, `AC-51`)

| Resource key | `opCode` | English (`en`) | Filipino (`fil`) | Bisaya (`ceb`) |
|---|---|---|---|---|
| `err_too_far` | `TOO_FAR` | You appear more than 300 m from this route. Retry closer or pick your stop. | Higit 300 m ka mula sa ruta. Subukan ulit o piliin ang iyong hintuan. | Labaw ka sa 300 m gikan sa ruta. Sulayi pag-usab o pilia ang imong hunonganan. |
| `err_location_inaccurate` | `LOCATION_INACCURATE` | GPS signal is weak. Retry location or pick your stop from the list. | Mahina ang GPS signal. Subukan ulit o piliin ang hintuan sa listahan. | Hinay ang GPS signal. Sulayi pag-usab o pilia ang hunonganan sa lista. |
| `err_rate_limited` | `RATE_LIMITED` | You already sent this report type for this route in the last 5 minutes. | Nakapagpadala ka na ng ganitong ulat para sa rutang ito sa nakaraang 5 minuto. | Nakapadala na ka ani nga klase sa report para ani nga ruta sa miaging 5 ka minuto. |
| `err_daily_limit` | `DAILY_LIMIT` | You reached today's 30-report limit. Try again tomorrow. | Naabot mo na ang 30 ulat na limitasyon ngayong araw. Subukan muli bukas. | Naabot na nimo ang 30 ka report nga limit karong adlawa. Sulayi ugma. |
| `err_report_stale` | `REPORT_STALE` | This report is too old to send or confirm. Submit a fresh report instead. | Masyado nang luma ang ulat na ito. Magpadala na lang ng bagong ulat. | Karaan na kaayo ni nga report. Pagpadala na lang og bag-ong report. |
| `err_consent_required` | `CONSENT_REQUIRED` | Accept the updated privacy notice to continue contributing. | Tanggapin ang bagong abiso sa privacy upang makapag-ambag. | Dawata ang bag-ong pahibalo sa privacy aron makapadayon sa pag-report. |
| `err_own_report` | `OWN_REPORT` | You cannot confirm or dispute your own report. | Hindi mo maaaring kumpirmahin o tutulan ang sarili mong ulat. | Dili nimo makumpirma o masupak ang imong kaugalingong report. |
| `err_conflict` | `CONFLICT` | You already responded to this report. Refresh to see the latest status. | Nakatugon ka na sa ulat na ito. I-refresh upang makita ang pinakabagong estado. | Nakatubag na ka ani nga report. I-refresh aron makita ang pinakabag-ong kahimtang. |

## Verification rule (`AC-52`)

Every key in `values/strings.xml` must have a non-empty entry in `values-fil/strings.xml` and
`values-ceb/strings.xml`, verified by Android Lint (`MissingTranslation`) and a Compose UI test
that switches locales across `en`, `fil`, and `ceb`.
